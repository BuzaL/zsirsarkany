// Robotpilota a HARD-mereshez. Minden 4. foghurok-fordulonal dont, a dontes D kepkockaval kesobb hat (reakcioido).
// Vizszintes egyseg: 2 keppont, fuggoleges: 1 sor. Csak olvas; a kimenete egy botkormany-allas (fel 1, le 2, bal 4, jobb 8, tuz 16).
use std::collections::VecDeque;
const T: usize = 100; const RN: usize = 30; const NB: usize = RN + 13;
const KL: [f32; 13] = [0., 3., 2., 2., 4., 0., 4., 0., 0., 0., 2., 2., 2.];
const KW: [f32; 13] = [0., 6., 8., 8., 8., 8., 8., 8., 0., 0., 9., 9., 9.];
const KT: [f32; 13] = [0., 1., 2., 2., 5., 5., 0., 0., 0., 0., 0., 0., 0.];
const KH: [f32; 13] = [0., 10., 15., 15., 16., 16., 16., 16., 0., 0., 14., 13., 14.];
const HEAT: [f32; 12] = [8., 9., 7., 6., 5., 11., 18., 17., 10., 8., 8., 22.];
const VXP: [f32; 12] = [148., 128., 108., 90., 76., 64., 54., 46., 40., 34., 30., 26.];
const KX: [u8; 8] = [1, 0, 1, 1, 1, 1, 1, 1]; const PX: [u8; 8] = [0, 0, 0, 0, 8, 8, 0, 0]; const KY: [u8; 8] = [0, 2, 1, 1, 1, 1, 2, 4]; const PY: [u8; 8] = [0, 0, 0, 16, 0, 16, 0, 0];
fn sor(i: usize, a: i32) -> i32 { let i = i as i32; if i < 16 { a + (a * i * (16 - i) + 32) / 64 } else { a - (a * (i - 16) * (32 - i) + 32) / 64 } }
const VXB: [f32; 16] = [8., 8., 8., 7., 7., 7., 7., 6., 6., 6., 6., 5., 5., 5., 5., 5.];
#[repr(C)] pub struct Be { zp: [u8; 256], rk: [u8; 600], pb: [u8; 91], fd: [u8; 96], egyeb: [u8; 16], wob: [u8; 64], pull: [u8; 14], pad: [u8; 2] }   // egyeb: 0 bolygo sora, 1 bomba, 2-4 sebzes, 5 music_scale, 6 kor(round), 7 m_front, 8 flick_way, 9 old_input
#[derive(Clone, Copy, Default)] struct S { x: f32, y: f32, vx: f32, vy: f32 }
#[derive(Clone, Copy, Default)] struct Ko { kind: usize, on: bool, dmg: f32, l: f32, w: f32, t: f32, h: f32 }
pub struct P { d: usize, q: VecDeque<u8>, n: u32, dont: u8, tuz: bool, seed: u32, huz: f32, ford: i32, utolso_ford: i32, x: Vec<[f32; T]>, y: Vec<[f32; T]>, k: [Ko; NB], hx: [f32; T], hy: [f32; T], old: u8, tiszta: i32, cel: u8 , bomba: u8, elore: i32, okos: bool, vort: bool}
fn sg(b: u8) -> f32 { b as i8 as f32 }
struct Vil { stage: usize, bar: i32, fall: u8, shown: u8, wait: bool, lvl: f32, planet: Option<(f32, f32)>, front: Option<f32>, fv: f32, fstop: f32, reach: f32, huz: f32, pull: [f32; 14], near: bool, ford_t: i32 }
impl Vil {
    fn huzas(&self, t: usize, x: f32, y: f32, hx: f32, hy: f32) -> (f32, f32) {
        if self.stage == 4 {
            if self.shown > 127 { return (0., 0.) }
            let ds = x + 12. - hx; let du = y - hy; let i = ((ds.abs().max(du.abs() / 2.)) / 16.) as usize; let p = (self.lvl * 5. + VXP[i.min(11)]).min(255.) * self.huz / 256.;
            return (if ds.abs() < 2. { 0. } else { -p * ds.signum() }, if du.abs() < 2. { 0. } else { -2. * p * du.signum() })
        }
        if self.stage == 3 && self.wait {
            let ds = x + 12. - hx; let a = (127. - ds.abs()).max(0.); let p = (a + 176.).min(255.) * 1.5 / 256. * self.huz; let du = y - 141.;
            return (if ds >= 0. { -p } else { p }, if ds.abs() < 44. && du.abs() > 0.5 { -du.signum() * 0.94 * self.huz } else { 0. })
        }
        if self.stage != 3 && self.bar >= 40 {
            let b = (self.bar - 40 + if t > 34 { 1 } else { 0 }).min(13) as usize; let mut p = self.pull[b]; if self.stage == 0 { p = p.min(104.) }
            return (p / 128., 0.)
        }
        if let Some((px, py)) = self.planet {
            let ds = x + 12. - px; let du = y + 10. - py; if ds.abs() < 40. && du.abs() < 60. { let f = if ds.abs() < 20. { 2. } else { 1. }; return (-ds.signum() * 0.156 * f, if du.abs() < 3. { 0. } else { -du.signum() * 0.28 * f }) }
        }
        (0., 0.)
    }
    fn lep(&self, s: &mut S, d: u8, face: bool, t: usize, hx: f32, hy: f32) {
        let r = d & 8 != 0; let l = d & 4 != 0;
        let wx = if self.near { if l || r { let e = if l == face { 1.5625 } else { 0.625 }; if l { -e } else { e } } else { 0. } } else if l { -1.25 } else if r { 1.25 } else { 0. };
        let wy = if d & 1 != 0 { -2.25 } else if d & 2 != 0 { 2.25 } else { 0. };
        s.vx += (wx - s.vx) / 4.; s.vy += (wy - s.vy) / 4.; s.x += s.vx; let p = self.huzas(t, s.x, s.y, hx, hy); s.x += p.0; s.y += p.1; s.x = s.x.max(20.).min(146.); s.y = (s.y + s.vy).max(50.).min(230.);
    }
    fn elnyel(&self, s: &S, hx: f32, hy: f32, t: usize) -> bool {
        if let Some(f) = self.front { if s.x >= (f - self.fv * t as f32).max(self.fstop) { return true } }
        if self.shown > 127 { return false }
        match self.stage { 4 => (s.x + 12. - hx).abs() < 10. && (s.y - hy).abs() < 15., 3 => self.wait && (s.x + 12. - hx).abs() < 18. && s.y >= 115. && s.y < 167., _ => s.x + 24. + self.reach >= hx && s.y >= 115. && s.y < 167. }
    }
}
impl P {
    fn jovo(&mut self, b: &Be, v: &Vil) {          // a lyuk es a kovek utja elore
        let z = &b.zp; let shown = v.shown < 128;
        let (mut hx, mut hy) = (z[0x8e] as f32, b.fd[9] as f32); let lv = (v.lvl as usize).min(15); let beat = VXB[lv]; let (mut hvx, mut hvy) = (0., 0.);
        if v.stage == 4 && shown { hvx = sg(b.fd[0x48]) * 4. / beat; hvy = sg(b.fd[0x49]) * 8. / beat }
        if v.stage == 3 && v.wait { hvx = -4. / 15. }
        if v.stage < 3 && v.bar >= 40 { hvx = -4. / 68. }
        let p_okos = self.okos; let (mut ph, mv, mut col, mut row) = (b.fd[0x41], (b.fd[if v.bar < 13 { 0x42 } else if v.bar < 26 { 0x43 } else { 0x44 }] & 7) as usize, b.fd[0x3f] as i32, b.fd[0x40] as i32); let mut kov = beat / 2.;
        let hx0 = 12. + 16.; let mut dr = [(0f32, 0f32); T];
        for t in 0..T { self.hx[t] = hx; self.hy[t] = hy; dr[t] = if v.stage == 4 { (hvx, hvy) } else { (0., 0.) }; hx += hvx; hy += hvy;
            if v.stage == 4 && p_okos { if shown && t as f32 >= kov { kov += beat; ph = ph.wrapping_add(3); let lp = |k: u8, p0: u8| -> usize { if k == 0 { 0 } else { ((p0 as usize) + (ph >> 3) as usize * k as usize) & 31 } }; let (a, c) = (sor(lp(KX[mv], PX[mv]), 16), sor(lp(KY[mv], PY[mv]), 8)); let (c0, r0) = (col, row); col += (a - col).signum(); row += (c - row).signum(); hvx = (col - c0) as f32 * 4. / beat; hvy = (row - r0) as f32 * 8. / beat; hx = c0 as f32 * 4. + 28. + hvx; hy = r0 as f32 * 8. + 75. + hvy } }
            else if v.stage == 4 { let c = b.fd[9] as f32 - b.fd[8] as f32; if hx < hx0 || hx > hx0 + 128. { hvx = -hvx } if hy - c < 32. || hy - c > 32. + 128. { hvy = -hvy } } }
        for i in 0..RN {
            let g = |f: usize| b.rk[f * 30 + i]; let k = g(0) as usize; let ko = &mut self.k[i]; *ko = Ko::default(); if k == 0 || k > 12 || k == 8 || k == 9 { continue }
            *ko = Ko { kind: k, on: true, dmg: match k { 1 => 8., 2 | 3 => 12., 4..=7 => 18., _ => 0. }, l: KL[k], w: KW[k], t: KT[k], h: KH[k] };
            let mut x = g(2) as f32 + g(1) as f32 / 256.; if x > 200. { x -= 256. } let mut vx = -(sg(g(4)) + g(3) as f32 / 256.); let mut y = g(6) as f32; let dir = sg(g(18)); let wv = g(8) as f32; let mut w = g(7) as f32; let amp = g(9); let mut vy = 0.;
            let vort = v.stage == 4 && (k < 4 || k >= 10); if vort { vy = sg(amp) / 64. } else if dir != 0. { vy = dir * wv / 512. }
            let y0 = g(5) as f32;
            for t in 0..T {
                self.x[i][t] = x; self.y[i][t] = y; x += vx;
                if vort {
                    x += dr[t].0; y += vy + dr[t].1; if shown { let e = if k >= 10 { 0.5 } else { 1. }; vx -= vx / 64. * e; vy -= vy / 64. * e; let dx = self.hx[t] - 6. - x; let dy = self.hy[t] - y; vx += dx.signum() * 14. / 1024. * e; vy += dy.signum() * 7. / 256. * e; if dx.abs() < 8. && dy.abs() < 15. { x = -900. } }
                } else {
                    if dir == 0. { if wv > 0. { w = (w + wv / 2.) % 256.; y = y0 + b.wob[(((w as usize) >> 3) | amp as usize) & 63] as f32 } } else { y += vy; if y < 56. || y > 229. { vy = -vy } }
                    if v.fall > 0 && (k < 4 || k >= 10) && dir == 0. { if v.stage == 3 { vx += if x < self.hx[t] { 5. } else { -5. } / 1024. } else { vx += 5. / 1024. } }
                    if v.fall > 0 && shown && (x - self.hx[t]).abs() < 8. && (y - 141.).abs() < 45. { x = -900. }
                }
            }
        }
        for i in 0..13 { let j = RN + i; let on = b.pb[i]; self.k[j] = Ko::default(); if on == 0 || b.egyeb[6] == 0 { continue }
            self.k[j] = Ko { kind: 0, on: true, dmg: 1., l: 0., w: 1., t: 0., h: 1. }; let vx = b.pb[39 + i] as f32 / 64. * if on & 128 != 0 { 1. } else { -1. }; let x = b.pb[13 + i] as f32 * 4. + 14.; let y = b.pb[52 + i] as f32 + 3.; for t in 0..T { self.x[j][t] = x + vx * t as f32; self.y[j][t] = y } }
    }
    fn celban(&self, w: usize, i: usize, t0: usize, s: &S, face: bool, nagy: bool) -> Option<usize> {      // t0-kor lone: eltalalja az i. kovet? -> mikor
        let v4 = self.vort; let k = &self.k[i]; if !k.on || k.kind == 0 || k.kind > 8 { return None }
        let (seb, tav) = match w { 1 => (3., 34.), 4 => (32., 170.), 6 | 9 => (4., 170.), 7 => (2., 76.), 8 => (4., 76.), 10 => (4., if nagy { 88. } else { 120. }), 11 => (4., 56.), _ => (8., 170.) };
        let dir = if face { -1. } else { 1. }; let mx = s.x + if face { -8. } else { 24. }; let my = s.y + 13.; let ol = (((s.y - 37.) / 8.).floor()) * 8.;
        let mut t = t0; while t < T { let e = seb * (t - t0) as f32; let akna = w == 11 && e > 56.; if !akna && e > tav { return None } if w == 11 && t > t0 + 70 { return None }
            let px = mx + dir * e.min(tav); let (rx, ry) = (self.x[i][t], self.y[i][t]); if rx < -20. || rx > 172. { return None }
            let cx = rx + k.l + k.w / 2.; let d = (cx - px) * dir; let d0 = (cx - mx) * dir; if d0 < -4. && w != 11 { return None }
            if d <= seb.max(6.) && d > -seb.max(6.) - 6. {
                let cy = ry + k.t + k.h / 2. - my; let o = (ry - 44. - ol).abs(); let j = match w { 1 => cy.abs() < 10. + d0 * 0.8, 5 => cy.abs() < k.h / 2. + 7., 6 => o < 26., 7 => o < 14., 8 => o < 11. || (o - d0 * 0.69).abs() < 10., 9 => cy.abs() < 8. + d0 * 1.6, 10 => o < 12., 11 => o < 15., _ => cy.abs() < k.h / 2. + if v4 { 4. } else { 1. } };
                if j { return Some(t) } if w != 11 && w != 1 { return None } }
            t += 2; }
        None
    }
}
#[no_mangle] pub extern "C" fn uj(d: i32, seed: u32, huz: i32) -> *mut P {
    Box::into_raw(Box::new(P { d: d as usize, q: (0..d).map(|_| 0u8).collect(), n: 0, dont: 0, tuz: false, seed, huz: huz as f32 / 100., ford: 0, utolso_ford: -100, x: vec![[0.; T]; NB], y: vec![[0.; T]; NB], k: [Ko::default(); NB], hx: [0.; T], hy: [0.; T], old: 0, tiszta: 0, cel: 0, bomba: 0, elore: 0, okos: seed & 0x10000 == 0, vort: false }))
}
#[no_mangle] pub extern "C" fn vege(p: *mut P) { unsafe { drop(Box::from_raw(p)) } }
#[no_mangle] pub extern "C" fn josol(p: *mut P, i: i32, t: i32, ki: *mut f32) { let p = unsafe { &*p }; let ki = unsafe { std::slice::from_raw_parts_mut(ki, 4) }; let t = t as usize; if i < 0 { ki[0] = p.hx[t]; ki[1] = p.hy[t] } else { ki[0] = p.x[i as usize][t]; ki[1] = p.y[i as usize][t]; ki[2] = if p.k[i as usize].on { 1. } else { 0. } } }
const DIR: [u8; 9] = [0, 1, 2, 4, 8, 5, 6, 9, 10];
#[no_mangle] pub extern "C" fn lep(p: *mut P, b: *const Be, ki: *mut f32) -> u8 {
    let p = unsafe { &mut *p }; let b = unsafe { &*b }; let ki = unsafe { std::slice::from_raw_parts_mut(ki, 8) }; let z = &b.zp;
    p.n += 1; let face = z[0x5c] != 0; let fall = z[0xe0]; ki[1] = 0.;
    if z[0x56] != 0 { for q in p.q.iter_mut() { *q = 0 } p.old = 0; p.ford = 0; return 0 }
    if p.q.len() <= p.d && p.n % 4 == 0 { dontes(p, b, ki) }
    while p.q.len() <= p.d { let c = p.dont | if p.tuz { 16 } else { 0 }; p.q.push_back(c) }
    let q = p.q.pop_front().unwrap(); if p.ford > 0 { p.ford -= 1 }
    // a kez: veletlen fordulas ellen (elore-hatra koppintas es tuz) a visszahuzas elso ket kepkockaja ferde; 32-es bit = szandekos
    let mut o = q & 31; if q & 32 == 0 { let nyom = o & !p.old & 12; if nyom != 0 && o & 3 == 0 && (fall == 0 || z[0xdf] == 4) { p.tiszta = 2 } if p.tiszta > 0 && o & 12 != 0 { if o & 3 == 0 { o |= if z[0x4c] > 140 { 1 } else { 2 } } p.tiszta -= 1 } else { p.tiszta = 0 } }
    p.old = o; o
}
fn dontes(p: &mut P, b: &Be, ki: &mut [f32]) {
    let z = &b.zp; let d = p.d; let stage = z[0xdf] as usize; let bar = z[0x86] as i32; let fall = z[0xe0]; let shown = z[0x8f]; let wait = z[0x97] != 0; let part = z[0x85]; let mut face = z[0x5c] != 0; let w = z[0x6c] as usize;
    let pa = z[0x92]; let planet = if pa < 128 || pa >= 0xf9 { Some((sg(pa) * 4. + 30., b.egyeb[0] as f32 * 8. + 70.)) } else { None };
    let mut pull = [0f32; 14]; for i in 0..14 { pull[i] = b.pull[i] as f32 }
    let v = Vil { stage, bar, fall, shown, wait, lvl: b.fd[0x46] as f32, planet, front: if z[0xac] != 0 { Some(z[0xaa] as f32) } else { None }, fv: (88. + b.egyeb[5] as f32 / 2.) / 256., fstop: 40., reach: [2., 4., 7., 9.][(shown & 3) as usize], huz: p.huz, pull, near: stage != 4 && part >= 4 && (stage != 3 || wait), ford_t: 0 };
    p.vort = stage == 4; p.jovo(b, &v);
    // hova nezzen
    let mut s = S { x: z[0x48] as f32 + z[0x46] as f32 / 256., y: z[0x4c] as f32 + z[0x4a] as f32 / 256., vx: sg(z[0x52]) + z[0x4e] as f32 / 256., vy: sg(z[0x54]) + z[0x50] as f32 / 256. };
    let hol = s.x + 12. - p.hx[0];
    let want = if stage == 4 { if shown > 127 { face } else if hol < -14. { true } else if hol > 14. { false } else { face } } else if fall == 1 { true } else if fall == 2 { false } else { false };
    let varat = if stage == 4 { 45 } else { 24 };
    let fordul = want != face && z[0x5e] == 0 && p.ford == 0 && (p.n as i32 - p.utolso_ford) > varat;
    // a sarkany a dontes hatasaig (a mar uton levo mozdulatokkal)
    let mut safe = z[0x5a] as i32; let shield = z[0x78] as i32 * 2; let mut t = 0; for &q in p.q.iter() { if q & 32 != 0 && q & 16 != 0 { face = want } v.lep(&mut s, q, face, t, p.hx[t], p.hy[t]); t += 1 } safe -= t as i32;
    if fordul { // elore, hatra + tuz: ahogy joystickkal kell
        let (e, h) = if face { (4u8, 8u8) } else { (8, 4) }; let f = p.dont & 3; let _ = f; for c in [32u8, 32, e | 32, e | 32, e | 32, h | 48, h | 48, h | 48, h | 48] { p.q.push_back(c) } p.utolso_ford = p.n as i32; p.ford = d as i32 + 12; p.dont = 0; return }
    let hp = z[0x64] as f32; let heat = z[0x66] as f32; let hot = z[0x68] != 0; let kesz = !hot && heat + HEAT[w] < 40.;
    let hor = 72usize; let vege = (t + hor).min(T - 1); let t0 = t;
    let van_zsir = (0..RN).any(|i| p.k[i].on && p.k[i].kind == 10); let ehes = if hp <= 14. && !van_zsir { 2.2 } else if hp <= 28. && !van_zsir { 1.4 } else { 1. };
    let (mrx, mry) = if stage == 4 { (28., 34.) } else { (38., 46.) };
    let akt: Vec<usize> = (0..NB).filter(|&i| p.k[i].on).collect();
    // hova szeretne: otthon. A 2-3. palya vegen: minel jobbra (a kovek balrol jonnek), de ahonnan meg visszaer a voros vonal ele
    let hlim = 40f32;
    let (homex, homey, whx, why) = if stage == 4 { if shown > 127 { (30., 90., 0.15, 0.05) } else { (83., 140., 0.02, 0.01) } } else if stage == 3 && fall == 2 && wait { (125., 141., 0.12, 0.) } else if stage == 3 && fall == 1 { (30., if s.y < 141. { 78. } else { 202. }, 0.12, 0.05) } else if fall == 1 { (20., 141., 0.5, 0.) } else { (38., 140., 0.1, 0.02) };
    // csak lofegyver: kik vannak celban a kozeljovoben
    let mut best = (1e9f32, 0u8, 0f32);
    let mut terv = |d1: u8, n1: usize, d2: u8, hatar: f32| -> (f32, f32) {
        let mut q = s; let mut c = 0f32; let mut hit = 0u64; let mut near = 0u64; let mut sf = safe; let mut h = hp; let mut ys = [(0f32, 0f32); T]; let mut kar = 0f32;
        for t in t0..vege {
            let dd = if t - t0 < n1 { d1 } else { d2 }; v.lep(&mut q, dd, face, t, p.hx[t], p.hy[t]); ys[t] = (q.x, q.y); sf -= 1; let r = (t - t0) as f32 / hor as f32; let wt = 1. - 0.45 * r;
            if v.elnyel(&q, p.hx[t], p.hy[t], t) { c += 160. * (1. - 0.3 * r); return (c, kar) }
            if (t & 1) == 1 { continue }
            if v.stage == 4 && v.shown < 128 { let m = (q.x + 12. - p.hx[t]).abs().max((q.y - p.hy[t]).abs() / 2.); if m < 24. { c += (24. - m) * 0.12 * wt } }
            if v.stage == 3 && v.wait { let g = 40. - (q.y - 141.).abs(); if g > 0. && (q.x + 12. - p.hx[t]).abs() < 34. { c += g * 0.08 * wt } }
            if v.stage == 4 { let e = (74. - q.y).max(q.y - 206.).max(0.) * 0.012 + (32. - q.x).max(q.x - 132.).max(0.) * 0.02; c += e * wt }
            let (sl, sr, st, sb) = (q.x + 4., q.x + 23., q.y + 6., q.y + 17.);
            for &i in &akt { let k = &p.k[i]; let bit = 1u64 << i; if hit & bit != 0 { continue } let rx = p.x[i][t] + k.l; let ry = p.y[i][t] + k.t;
                if k.kind >= 10 { let dx = q.x + 6. - p.x[i][t]; let dy = q.y + 4. - p.y[i][t]; if dx.abs() < mrx * 0.75 && dy.abs() < mry * 0.75 { hit |= bit; let e = match k.kind { 10 => 5. + (40. - hp) * 0.25, 11 => 9., _ => 3. }; c -= e * (1. - 0.4 * r) } continue }
                if k.kind == 0 { if rx < q.x + 22. && rx >= q.x + 2. && ry >= q.y && ry <= q.y + 14. && sf <= 0 && t as i32 > shield { hit |= bit; c += 1.2 * wt } continue }
                if rx < sr + 3. && rx + k.w >= sl - 3. && ry < sb + 4. && ry + k.h >= st - 4. {
                    if rx < sr && rx + k.w >= sl && ry < sb && ry + k.h >= st {
                        if sf > 0 || (t as i32) < shield { continue }
                        let mut m = 1f32; if kesz && k.kind < 8 && t >= t0 + 14 { let (px, py) = ys[t - 14]; let elo = if face { p.x[i][t - 14] < px } else { p.x[i][t - 14] > px + 12. }; let dy = (p.y[i][t - 14] + k.t + k.h / 2. - py - 13.).abs(); if elo && dy < k.h / 2. + 2. { m = match k.kind { 1 => 0.4, 2 | 3 => 0.6, _ => 0.9 } } }
                        hit |= bit; sf = 50; h -= k.dmg * m; c += k.dmg * m * wt + if h <= 0. { 30. * wt * m } else { 0. }; kar += k.dmg * m;
                    } else if near & bit == 0 && sf <= 0 { near |= bit; c += k.dmg * 0.22 * wt }
                } }
            if c > hatar + 25. { return (c, kar) }
        }
        // a vege
        c += (q.x - homex).abs() * whx + (q.y - homey).abs() * why;
        if v.shown < 128 || (stage == 3 && fall > 0) { let e = vege - 1; let dx = (q.x + 12. - p.hx[e]).abs(); let dy = (q.y - p.hy[e]).abs();
            if stage == 4 { let m = dx.max(dy / 2.); let kell = 34. + v.lvl; if m < kell { c += (kell - m) * 1.1 } }
            else if stage == 3 { if dx < 70. { let g = 48. - (q.y - 141.).abs(); if g > 0. { c += g * 0.9 } } }
            else { if q.x > hlim { c += (q.x - hlim) * 0.5 } } }
        for &i in &akt { let k = &p.k[i]; if k.kind < 10 || hit & (1 << i) != 0 { continue } let x = p.x[i][vege - 1]; if x < 8. || x > 165. { continue } let f = ((q.x + 6. - x).abs() / 1.25).max((q.y + 4. - p.y[i][vege - 1]).abs() / 2.25); c -= (5. + (40. - hp) * 0.2) * 0.45 * (1. - f / 110.).max(0.) }
        if kesz { for &dt in &[8usize, 20, 32] { let (px, py) = ys[(t0 + dt).min(vege - 1)]; let sh = S { x: px, y: py, vx: 0., vy: 0. }; let mut n = 0.; for &i in &akt { if p.k[i].kind > 0 && p.k[i].kind < 8 && p.celban(w, i, t0 + dt, &sh, face, true).is_some() { n += 1.; if n >= 2. { break } } } c -= n * (if stage == 4 { 1.3 } else { 0.8 }) * ehes } }
        (c, kar)
    };
    for (a, &d1) in DIR.iter().enumerate() { for &n1 in &[5usize, 12, 24, 40] { for (e, &d2) in DIR.iter().enumerate() {
        if a == e && n1 != 5 { continue } let (mut c, kar) = terv(d1, n1, d2, best.0); if d1 != p.dont { c += 0.35 } if c < best.0 { best = (c, d1, kar) } } } }
    p.dont = best.1; ki[0] = best.0; ki[1] = best.2; ki[2] = s.x; ki[3] = s.y;
    // loves a hatas idejen
    let kozel = |i: usize| -> bool { let (x, y) = (p.x[i][t0], p.y[i][t0]); (0..3).any(|j| { let e = (t0 + j * 15).min(T - 1); (p.x[i][e] - s.x - 10.).abs() < 24. && (y - s.y - 4.).abs() < 30. }) || (x - s.x).abs() < 30. && (y - s.y).abs() < 30. };
    let mut cel = 0; let mut veszely = false; for &i in &akt { if p.k[i].kind > 0 && p.k[i].kind < 8 && p.celban(w, i, t0 + 1, &s, face, z[0x6a] >= 30).is_some() { cel += 1; if kozel(i) { veszely = true } } }
    p.tuz = if w == 10 { let ch = z[0x6a] as usize + if p.tuz { d } else { 0 }; if hot { true } else if ch >= 38 { cel == 0 } else if veszely && ch < 8 { p.n % 8 < 4 } else { true } }
        else { cel > 0 && !hot && (heat + HEAT[w] < 40. && (veszely || cel > 1 || heat + HEAT[w] < 32.) || veszely && hp < 13.) };
    p.bomba = 0; if b.egyeb[1] > 0 && (best.2 >= 16. || best.2 >= 8. && hp <= 12.) { p.bomba = 1 } ki[4] = p.bomba as f32; ki[5] = cel as f32;
}
