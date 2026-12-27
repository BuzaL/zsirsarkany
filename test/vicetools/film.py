#!/usr/bin/env python3
"""MP4 with SID sound of a scripted C64 run, rendered frame by frame.

film.py PRG SCRIPT.json OUT.mp4 SECONDS START
    START    seconds after frame 0, or a frame number written as f1234
    SCRIPT   as for play.py ("-" for no input); its frame numbers count from
             the start of the program, not from START

Picture and sound come from the same emulator run. The picture is read from
the VIC-II buffer at every frame, so no frame can be lost. The sound is
reSID's own output, one value per CPU cycle, which VICE writes to a file in
warp mode too; a frame is always 19656 values. A C64 runs at 50.125 frames/s;
by default the film is exactly 50, picture and sound both 0.25 % slower (the
pitch drops 4 cents). --exact-rate keeps the original speed.
"""
import argparse
import os
import re
import signal
import subprocess
import sys
import tempfile

from play import CPU_HZ, CYCLES_PER_FRAME, Script, Vice


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError("ffmpeg failed:\n" + r.stderr[-2000:])
    return r.stderr


def film(prg, script, out, seconds, start=0, fps50=True, scale=3, gain=None,
         crf=16, preset="medium", keep_wav=None, **kw):
    """Returns a dict with the measured numbers of the film. start: seconds
    or "f<frame>". gain: dB, None = normalize the peak to -1.5 dBFS."""
    s = script if isinstance(script, Script) else Script(script or [])
    rate = "50" if fps50 else "%d/%d" % (CPU_HZ, CYCLES_PER_FRAME)
    fps = 50.0 if fps50 else CPU_HZ / CYCLES_PER_FRAME
    first = int(start[1:]) if str(start).startswith("f") else round(float(start) * fps)
    count = round(seconds * fps)
    if count < 1 or first < 0:
        raise ValueError("nothing to film")
    clk_hz = CYCLES_PER_FRAME * 50 if fps50 else CPU_HZ
    kw.setdefault("labels", s.labels)

    with tempfile.TemporaryDirectory(prefix="film-", dir=os.path.dirname(os.path.abspath(out))) as tmp:
        raw, vid = os.path.join(tmp, "sid.raw"), os.path.join(tmp, "video.mp4")
        vc = Vice(prg, joyport=s.port, raw_audio=raw, **kw)
        enc = None
        try:
            raw0 = vc._raw_clk                          # clock of the first sound value
            for _ in range(first):
                s.apply(vc)
                vc.run_frames(1)
            clk_first = vc.clock()
            with open(os.path.join(tmp, "enc.log"), "wb") as elog:
                for _ in range(count):
                    s.apply(vc)
                    vc.run_frames(1)
                    w, h, rgb = vc.rgb()
                    if enc is None:
                        enc = subprocess.Popen(
                            ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
                             "-s", "%dx%d" % (w, h), "-r", rate, "-i", "-",
                             "-vf", "scale=%d:%d:flags=neighbor,scale=out_color_matrix=bt709:"
                                    "out_range=tv,format=yuv420p" % (w * scale, h * scale),
                             "-c:v", "libx264", "-profile:v", "high", "-preset", preset,
                             "-crf", str(crf), "-g", "100", "-colorspace", "bt709",
                             "-color_primaries", "bt709", "-color_trc", "bt709",
                             "-color_range", "tv", "-r", rate, vid],
                            stdin=subprocess.PIPE, stdout=elog, stderr=elog)
                    enc.stdin.write(rgb)
                enc.stdin.close()
                if enc.wait():
                    with open(elog.name) as f:
                        raise RuntimeError("ffmpeg failed:\n" + f.read()[-2000:])
            clk_last = vc.clock()
            vc.run_frames(2)                            # tail for the filters
            clk_end = vc.clock()
        finally:
            if enc and enc.poll() is None:
                enc.kill()
            vc.close()

        # Sound: file value k belongs to CPU clock raw0 + k. The file holds the
        # SID chip output; add the C64 board filter as in reSID (16 Hz high
        # pass, 15.9 kHz low pass), from up to 1 s before START so that the
        # high pass has settled.
        # One value per cycle, or picture and sound would drift apart.
        values = os.path.getsize(raw) // 2
        if abs(values - (clk_end - raw0)) > 64:
            raise RuntimeError("sound file has %d values for %d cycles" % (values, clk_end - raw0))
        begin = clk_first - raw0
        lead = min(begin, clk_hz)
        src = ["ffmpeg", "-y", "-hide_banner", "-skip_initial_bytes", str((begin - lead) * 2),
               "-f", "s16le", "-ar", str(clk_hz), "-ac", "1", "-i", raw]
        dur = count / fps
        chain = ("highpass=f=15.92:p=1,lowpass=f=15915:p=1,"
                 "aresample=48000:filter_size=64:cutoff=0.95,"
                 "atrim=start=%.9f:duration=%.9f,asetpts=N/SR/TB" % (lead / clk_hz, dur))
        wav = os.path.join(tmp, "sound.wav")
        run(src + ["-af", chain, "-c:a", "pcm_f32le", wav])
        log = run(["ffmpeg", "-hide_banner", "-i", wav, "-af", "astats=measure_perchannel=none",
                   "-f", "null", "-"])
        peak = re.findall(r"Peak level dB: (\S+)", log)[-1]
        peak = float(peak) if peak not in ("-inf", "nan") else None
        if gain is None:
            gain = min(24.0, -1.5 - peak) if peak is not None else 0.0
        run(["ffmpeg", "-y", "-hide_banner", "-i", vid, "-i", wav, "-map", "0:v", "-map", "1:a",
             "-c:v", "copy", "-af", "volume=%.2fdB,aformat=channel_layouts=stereo" % gain,
             "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out])
        if keep_wav:
            run(["ffmpeg", "-y", "-i", wav, "-af", "volume=%.2fdB" % gain, "-c:a", "pcm_s16le", keep_wav])
    return {"frames": count, "first_frame": first, "fps": fps, "seconds": dur,
            "size": "%dx%d" % (w * scale, h * scale), "peak_db": peak, "gain_db": round(gain, 2),
            "cycles_off": clk_last - clk_first - count * CYCLES_PER_FRAME,
            "sound_values_off": values - (clk_end - raw0)}


def main():
    signal.signal(signal.SIGTERM, lambda *a: sys.exit(1))
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("prg")
    ap.add_argument("script")
    ap.add_argument("out")
    ap.add_argument("seconds", type=float)
    ap.add_argument("start")
    ap.add_argument("--exact-rate", action="store_true", help="50.125 fps, original pitch")
    ap.add_argument("--scale", type=int, default=3, help="3 gives 1152x816")
    ap.add_argument("--gain", type=float, help="dB (default: normalize the peak to -1.5 dBFS)")
    ap.add_argument("--crf", type=int, default=16)
    ap.add_argument("--preset", default="medium", help="x264 preset")
    ap.add_argument("--labels")
    ap.add_argument("--wav", help="also save the sound as WAV")
    ap.add_argument("--palette", help="colodore, pepto-pal, ... (default: VICE's own)")
    a = ap.parse_args()
    kw = {"labels": a.labels} if a.labels else {}
    kw["palette"] = a.palette
    print(film(a.prg, None if a.script == "-" else a.script, a.out, a.seconds, a.start,
               not a.exact_rate, a.scale, a.gain, a.crf, a.preset, a.wav, **kw))


if __name__ == "__main__":
    main()
