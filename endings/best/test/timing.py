"""Is every sprite changed between the end of its old picture and the first line of the new one? timing.py PRG FROM FRAMES
Also finds fine scrolls that come too late for their line of the table."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shots import Core, labels
prg, first, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); c = Core(prg); L = labels(prg); c.run_frames(first); lib = c.L; ram = c.ram
at, nxt, do = L['m_at'], L['irq_next'], L['irq_sprite']; my = L['m_y']; shake = L['shake']; s_at = L['s_at']; sp = L['sp_line']
end = lib.clock_() + n * 19656; count = 0; tight = 99; early = 99; bad = []; worst_scroll = 0; k = None
while lib.clock_() < end:
    pc = lib.cpu_pc()
    if pc == do: k = int(ram[at]); early = min(early, lib.line() - int(ram[my + k - 8]))
    elif pc == nxt and k is not None:
        room = int(ram[my + k]) - lib.line(); count += 1; tight = min(tight, room); k = None
        if room < 0: bad.append((lib.clock_() // 19656, room))
    elif pc == shake: worst_scroll = max(worst_scroll, lib.line() - int(ram[sp + int(ram[s_at])]))
    lib.step()
print(os.path.basename(prg), count, 'changes; lines to spare: at least', tight, '; begun', early, 'lines after the old picture\'s first (22 is right)', '; too late:', len(bad), bad[:5], '; scroll at most', worst_scroll, 'lines after its time (4 are allowed)')
