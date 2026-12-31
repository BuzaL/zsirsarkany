/* Renders the artwork of the game in 3D and writes raw light values (32-bit floats).
 * reduce.py turns them into C64 pictures.   Build and run: see make_sheets.sh
 *
 *   render rock NAME SEED RX RY RZ W H CX CY FRAMES TURN OUT
 *   render boom FRAMES OUT
 *   render planet W H OUT
 *   render hole N FRAMES OUT      N = size in characters; 8.5: a little smaller in a picture of 9
 *
 * Rock and boom output, per double-wide pixel: brightness, coverage.
 * Hole output, per pixel: red, green, blue (linear light, 1 = white). Planet: light of the ball, light of the ring, ring in front of the ball.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

typedef struct { double x, y, z; } V;
static V v(double x, double y, double z) { V a = {x, y, z}; return a; }
static V add(V a, V b) { return v(a.x + b.x, a.y + b.y, a.z + b.z); }
static V sub(V a, V b) { return v(a.x - b.x, a.y - b.y, a.z - b.z); }
static V mul(V a, double s) { return v(a.x * s, a.y * s, a.z * s); }
static double dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V cross(V a, V b) { return v(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
static double len(V a) { return sqrt(dot(a, a)); }
static V norm(V a) { return mul(a, 1 / len(a)); }
static double clamp(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
static double smooth(double a, double b, double x) { x = clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
static double mix(double a, double b, double t) { return a + (b - a) * t; }
static V rotate(V p, V axis, double a) {      /* Rodrigues */
    double c = cos(a), s = sin(a);
    return add(add(mul(p, c), mul(cross(axis, p), s)), mul(axis, dot(axis, p) * (1 - c)));
}

/* ---- noise: gradient noise on a hashed lattice ------------------------------ */
static unsigned hash3(int x, int y, int z) {
    unsigned h = (unsigned)x * 73856093u ^ (unsigned)y * 19349663u ^ (unsigned)z * 83492791u;
    h ^= h >> 13; h *= 0x5bd1e995u; h ^= h >> 15; h *= 0x27d4eb2du; return h ^ (h >> 16);
}
static double grad(int ix, int iy, int iz, double x, double y, double z) {
    unsigned h = hash3(ix, iy, iz);
    double a = (h & 1023) * (2 * M_PI / 1024), w = ((h >> 10) & 1023) / 511.5 - 1, r = sqrt(1 - w * w);
    return x * cos(a) * r + y * sin(a) * r + z * w;
}
static double noise(V p) {
    int i = (int)floor(p.x), j = (int)floor(p.y), k = (int)floor(p.z);
    double x = p.x - i, y = p.y - j, z = p.z - k, r = 0;
    double u = x*x*x*(x*(x*6-15)+10), w = y*y*y*(y*(y*6-15)+10), t = z*z*z*(z*(z*6-15)+10);
    for (int c = 0; c < 8; c++) {
        int a = c & 1, b = (c >> 1) & 1, d = c >> 2;
        r += (a ? u : 1 - u) * (b ? w : 1 - w) * (d ? t : 1 - t) * grad(i + a, j + b, k + d, x - a, y - b, z - d);
    }
    return r * 1.5;
}
static double fbm(V p, int oct) { double s = 0, a = 0.5; for (; oct--; a *= 0.5, p = mul(p, 2.03)) s += a * noise(p); return s; }

static double seed_state;
static double rnd(void) { seed_state = fmod(seed_state * 16807.0, 2147483647.0); return seed_state / 2147483647.0; }

/* ---- rocks ------------------------------------------------------------------ */
static struct { V d; double size, depth; } crater[80]; static int craters;
static V rock_r, seed_off; static double rough, lumpy;
static void dig(int n, double size, double spread, double depth) {
    for (int tries = 0; n > 0 && tries < 4000; tries++) {
        double z = rnd() * 2 - 1, a = rnd() * 2 * M_PI, r = sqrt(1 - z * z), s = size * (1 + spread * (rnd() * 2 - 1));
        V d = v(r * cos(a), r * sin(a), z); int ok = 1;
        for (int i = 0; i < craters; i++) if (acos(clamp(dot(d, crater[i].d), -1, 1)) < (s + crater[i].size) * (s > 0.7 * crater[i].size ? 1.25 : 0.55)) ok = 0;
        if (!ok) continue;
        crater[craters].d = d; crater[craters].size = s; crater[craters].depth = depth * s; craters++; n--;
    }
}
/* distance of the surface from the centre in direction d */
static double surface(V d) {
    double e = 1 / sqrt(d.x*d.x/(rock_r.x*rock_r.x) + d.y*d.y/(rock_r.y*rock_r.y) + d.z*d.z/(rock_r.z*rock_r.z));
    V q = add(d, seed_off);
    double h = lumpy * fbm(mul(q, 1.15), 2) + rough * fbm(mul(q, 4.2), 3);
    for (int i = 0; i < craters; i++) {
        double c = dot(d, crater[i].d); if (c < 0.3) continue;
        double t = acos(clamp(c, -1, 1)) / crater[i].size; if (t > 1.6) continue;
        double bowl = t < 1 ? (t * t - 1) : 0;               /* paraboloid floor, raised rim, ejecta */
        double rim = 0.34 * exp(-pow((t - 1.02) / 0.2, 2));
        h += crater[i].depth * (bowl + rim);
    }
    return e * (1 + h);
}
/* the same, looked up in a height map (cube map with interpolation), which is a hundred times faster */
enum { CUBE = 384 };
static float (*cube)[CUBE + 1][CUBE + 1]; static double top;
static V cube_dir(int face, double s, double t) {
    switch (face) { case 0: return v(1, s, t); case 1: return v(-1, s, t); case 2: return v(s, 1, t); case 3: return v(s, -1, t); case 4: return v(s, t, 1); default: return v(s, t, -1); }
}
static void bake(void) {
    if (!cube) cube = malloc(6 * sizeof *cube);
    top = 0;
    for (int f = 0; f < 6; f++) for (int j = 0; j <= CUBE; j++) for (int i = 0; i <= CUBE; i++) {
        double h = surface(norm(cube_dir(f, 2.0 * i / CUBE - 1, 2.0 * j / CUBE - 1))); cube[f][j][i] = h; if (h > top) top = h; }
}
static double height(V d) {
    double ax = fabs(d.x), ay = fabs(d.y), az = fabs(d.z), s, t; int f;
    if (ax >= ay && ax >= az) { f = d.x < 0; s = d.y / ax; t = d.z / ax; } else if (ay >= az) { f = 2 + (d.y < 0); s = d.x / ay; t = d.z / ay; } else { f = 4 + (d.z < 0); s = d.x / az; t = d.y / az; }
    s = (s + 1) * CUBE / 2; t = (t + 1) * CUBE / 2; int i = s, j = t; if (i >= CUBE) i = CUBE - 1; if (j >= CUBE) j = CUBE - 1; s -= i; t -= j;
    return (cube[f][j][i] * (1 - s) + cube[f][j][i + 1] * s) * (1 - t) + (cube[f][j + 1][i] * (1 - s) + cube[f][j + 1][i + 1] * s) * t;
}
static double field(V p) { double r = len(p); if (r > top * 1.02) return r - top; if (r < 1e-9) return -1; return r - height(mul(p, 1 / r)); }
static int hit(V o, V dir, double tmax, double step, V *at) {
    double t = 0, last = 0;
    while (t < tmax) {
        V p = add(o, mul(dir, t)); double f = field(p);
        if (f < 0) { double a = last, b = t; for (int i = 0; i < 14; i++) { double m = (a + b) / 2; if (field(add(o, mul(dir, m))) < 0) b = m; else a = m; }
            *at = add(o, mul(dir, a)); return 1; }
        if (dot(p, dir) > 0 && len(p) > top) return 0;
        last = t; t += f * 0.45 > step ? f * 0.45 : step;
    }
    return 0;
}
static void rock(int argc, char **a) {
    if (argc < 14) exit(2);
    seed_state = atoi(a[3]) * 7919 + 13; for (int i = 0; i < 9; i++) rnd();
    rock_r = v(atof(a[4]), atof(a[5]), atof(a[6]));
    int W = atoi(a[7]), H = atoi(a[8]); double cx = atof(a[9]), cy = atof(a[10]); int F = atoi(a[11]); double turn = atof(a[12]);
    double R = cbrt(rock_r.x * rock_r.y * rock_r.z), zoom = getenv("ZOOM") ? atof(getenv("ZOOM")) : 1;     /* ZOOM=6: a big picture for a closer look */
    W *= zoom; H *= zoom;
    seed_off = v(rnd() * 90, rnd() * 90, rnd() * 90);
    if (R > 16) { lumpy = 0.46; rough = 0.024; dig(1, 0.60, 0, 0.30); dig(4, 0.40, 0.08, 0.42); dig(8, 0.25, 0.10, 0.52); }
    else if (R > 8) { lumpy = 0.55; rough = 0.015; dig(1, 0.62, 0, 0.30); dig(4, 0.46, 0.08, 0.44); }
    else { lumpy = 0.62; rough = 0.0; dig(3, 0.70, 0.1, 0.32); }
    V axis = norm(v(0.42, 0.62, 0.66)), light = norm(v(-0.68, 0.64, 0.38)), back = norm(v(0.72, -0.55, -0.42));
    if (R < 8) axis = norm(v(0.35, 0.75, 0.56));
    bake(); { double most = 0;                              /* as big as the box allows in the frame that needs most room */
        for (int fr = 0; fr < F; fr++) for (int i = 0; i < 4000; i++) { double z = 1 - (i + 0.5) / 2000, q = i * 2.399963, r = sqrt(1 - z * z);
            V d = v(r * cos(q), r * sin(q), z), p = rotate(mul(d, height(d)), axis, turn * 2 * M_PI * fr / F); most = fmax(most, fmax(fabs(p.x) / cx, fabs(p.y) / cy)); }
        double k = 1.02 / most; rock_r = mul(rock_r, k); R *= k; bake(); }
    float *out = malloc(sizeof(float) * W * H * 2); FILE *f = fopen(a[13], "wb");
    int SX = 12, SY = 6; if (zoom > 1) SX = 4, SY = 2;
    for (int fr = 0; fr < F; fr++) {
        double ang = -turn * 2 * M_PI * fr / F;
        /* the rock stays put, camera and light go round it */
        V X = rotate(v(1,0,0), axis, ang), Y = rotate(v(0,1,0), axis, ang), Z = rotate(v(0,0,1), axis, ang);
        #define TURN(q) add(add(mul(X, (q).x), mul(Y, (q).y)), mul(Z, (q).z))
        V L = TURN(light), B = TURN(back);
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            double sum = 0, cov = 0;
            for (int j = 0; j < SY; j++) for (int i = 0; i < SX; i++) {
                double px = (x + (i + 0.5) / SX) * 2 / zoom - cx, py = cy - (y + (j + 0.5) / SY) / zoom; V p;
                V o = add(add(mul(X, px), mul(Y, py)), mul(Z, R * 2)), dir = mul(Z, -1);
                if (!hit(o, dir, R * 4, R * 0.02, &p)) continue;
                double e = R * 0.022; V n = norm(v(field(add(p, v(e,0,0))) - field(sub(p, v(e,0,0))),
                    field(add(p, v(0,e,0))) - field(sub(p, v(0,e,0))), field(add(p, v(0,0,e))) - field(sub(p, v(0,0,e)))));
                double nl = dot(n, L), nv = clamp(dot(n, Z), 0.02, 1), s = 0; V dummy;
                if (nl > 0 && !hit(add(p, mul(n, R * 0.03)), L, R * 2.5, R * 0.03, &dummy)) {
                    double lunar = 2 * nl / (nl + nv);       /* Lommel-Seeliger: dust, no plastic falloff */
                    s = 0.84 * nl + 0.14 * nl * lunar + 0.34 * pow(clamp(dot(n, norm(add(L, Z))), 0, 1), 26);
                }
                V u = mul(p, 1 / len(p)); double albedo = 1 + 0.35 * fbm(add(mul(u, 2.3), v(7, 3, 1)), 3);
                double cavity = clamp(1 + (len(p) / height(u) - 1) , 0, 1);
                double rim = pow(clamp(dot(n, B), 0, 1), 1.2) * pow(1 - nv, 1.1);            /* faint light from behind */
                double dusk = 0.042 * (0.85 + 0.15 * n.y) * pow(cavity, 7);                    /* what the shadow side gets */
                sum += (s * 0.94 + dusk + 0.16 * rim) * albedo; cov++;
            }
            out[(y * W + x) * 2] = cov ? sum / cov : 0; out[(y * W + x) * 2 + 1] = cov / (SX * SY);
        }
        fwrite(out, 4, W * H * 2, f);
    }
    fclose(f);
}

/* ---- explosion: a cloud of fire, marched front to back ------------------------ */
static void boom(int argc, char **a) {
    int F = atoi(a[2]); FILE *f = fopen(a[3], "wb"); float out[21 * 12 * 2]; (void)argc;
    for (int fr = 0; fr < F; fr++) {
        double t = (fr + 0.6) / F, R = 11.6 * (1 - pow(1 - t, 2.6)) + 0.6, hollow = smooth(0.25, 1, t), heat = pow(1 - t, 1.25);
        for (int y = 0; y < 21; y++) for (int x = 0; x < 12; x++) {
            double sum = 0, cov = 0;
            for (int j = 0; j < 4; j++) for (int i = 0; i < 8; i++) {
                double px = (x + (i + 0.5) / 8) * 2 - 12, py = 9.5 - (y + (j + 0.5) / 4), trans = 1, c = 0;
                for (double pz = 12; pz > -12; pz -= 0.5) {
                    V p = v(px, py, pz); double r = len(p) / R; if (r > 1.35) continue;
                    V d = mul(p, 1 / (len(p) + 1e-6));
                    double n = fbm(add(mul(d, 1.7), v(r * 1.1 - t * 1.6, 3.7, fr * 0.13)), 4), fine = fbm(add(mul(p, 0.33), v(9, fr * 0.4, 2)), 3);
                    double edge = 0.78 + 1.15 * n, dens = smooth(edge + 0.05, edge - 0.12, r) * smooth(hollow * 0.70 - 0.12, hollow * 0.78 + 0.10, r + fine * 0.6);
                    dens *= clamp(1.15 - 1.5 * pow(t, 1.8) + 2.6 * fine, 0, 1);
                    if (dens <= 0) continue;
                    double temp = clamp(heat * (1.62 - 1.0 * r) + (0.35 + 1.1 * t) * fine - 0.02, 0, 1), k = 1 - exp(-dens * 0.55);
                    double lit = 0.045 * (1 - 0.6 * (d.x - d.y));
                    c += trans * k * (lit + 1.9 * pow(temp, 2.1)); trans *= 1 - k;
                }
                sum += c; cov += 1 - trans;
            }
            out[(y * 12 + x) * 2] = cov > 0 ? sum / cov : 0; out[(y * 12 + x) * 2 + 1] = cov / 32;
        }
        fwrite(out, 4, 21 * 12 * 2, f);
    }
    fclose(f);
}

/* ---- ringed planet ----------------------------------------------------------------- */
static double ring_density(double r) {         /* r in planet radii: C ring, B ring, gap, A ring */
    double g = 0.9 + 0.35 * noise(v(r * 13, 0.5, 0.5));
    if (r < 1.24 || r > 2.00) return 0;
    if (r < 1.38) return 0.34 * g * smooth(1.24, 1.32, r);
    if (r < 1.70) return g * smooth(1.36, 1.42, r);
    if (r < 1.80) return 0;
    return 0.8 * g;
}
static void planet(int argc, char **a) {
    int W = atoi(a[2]), H = atoi(a[3]); FILE *f = fopen(a[4], "wb"); (void)argc;
    double PR = 17.2, roll = 0.22, open = 0.315;                       /* radius in pixels, tilt, opening angle */
    V L = norm(v(-0.66, 0.34, 0.62));
    V up = v(sin(roll) * cos(open), cos(roll) * cos(open), sin(open));     /* axis, leaning to the viewer */
    V e1 = norm(cross(v(0, 1, 0), up)), e2 = cross(up, e1);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        double c[3] = {0, 0, 0}; enum { S = 6 };
        for (int j = 0; j < S; j++) for (int i = 0; i < S; i++) {
            double px = (x + (i + 0.5) / S - W / 2.0) * 0.95 / PR, py = (H / 2.0 - (y + (j + 0.5) / S)) / PR, col[3] = {0, 0, 0};
            double r2 = px * px + py * py, ball = -9;
            if (r2 < 1) {
                double z = sqrt(1 - r2); V n = v(px, py, z); ball = z; double lat = dot(n, up), lon = atan2(dot(n, e2), dot(n, e1));
                double turb = fbm(v(cos(lon) * 2.2 + 5, lat * 9, sin(lon) * 2.2), 4);
                double band = sin(lat * 15 + 1.6 * turb) * 0.5 + 0.5, wide = sin(lat * 6.3 + 0.9 + turb) * 0.5 + 0.5, storm = 0;
                { double dx = (lon - 1.9) * 2.0, dy = (lat + 0.42) * 6.5; storm = exp(-(dx * dx + dy * dy) * 1.6); }
                double nl = dot(n, L), s = smooth(-0.06, 0.9, nl) * (0.45 + 0.55 * pow(z, 0.5));
                double t = dot(n, up) / dot(L, up); if (t < 0) {          /* shadow of the ring on the clouds */
                    V q = sub(n, mul(L, t)); s *= 1 - 0.7 * clamp(ring_density(len(q)), 0, 1); }
                double tone = clamp(0.36 + 0.42 * band * wide + 0.34 * wide, 0, 1.1); tone = mix(tone, 0.22, storm * 0.9);
                double air = pow(1 - z, 3) * clamp(nl + 0.15, 0, 1); col[0] = s * tone + 0.18 * air;
            }
            double z = -(px * up.x + py * up.y) / up.z; V q = v(px, py, z); double r = len(q), d = ring_density(r);
            if (d > 0 && z > ball) {
                double s = 0.80; V sun = norm(v(-0.30, 0.42, 0.86));       /* a little more from the front, so that the shadow does not hide the whole far side */
                double b = dot(q, sun), h = r * r - b * b; if (b < 0) s *= smooth(0.94, 1.02, sqrt(h > 0 ? h : 0));
                double al = clamp(d * 1.05, 0, 1); col[0] *= 1 - al; col[1] = al * s * (0.55 + 0.55 * d);
            }
            if (r > 1.24 && r < 2.00 && z > ball && ball > -1) { col[2] = 1; col[0] = 0;      /* where the ring passes in front of the ball */
            }
            for (int k = 0; k < 3; k++) c[k] += col[k];
        }
        float o[3] = { c[0] / 36, c[1] / 36, c[2] / 36 }; fwrite(o, 4, 3, f);
    }
    fclose(f);
}

/* ---- black hole: light bent by a Schwarzschild metric --------------------------------- */
static void blackbody(double t, double *c) {   /* t = 0.1 (dull red) .. 1 (white) : artistic ramp, linear light */
    static const double T[7][4] = { {0.00, 0.03, 0.01, 0.10}, {0.12, 0.10, 0.012, 0.09}, {0.25, 0.26, 0.035, 0.025}, {0.42, 0.42, 0.10, 0.008}, {0.62, 0.85, 0.42, 0.05}, {0.80, 0.95, 0.86, 0.12}, {1.0, 1.0, 1.0, 0.95} };
    int i = 0; t = clamp(t, 0, 0.9999); while (t > T[i + 1][0]) i++; double u = (t - T[i][0]) / (T[i + 1][0] - T[i][0]);
    for (int k = 0; k < 3; k++) c[k] = mix(T[i][k + 1], T[i + 1][k + 1], u);
}
/* rings of streaks; ring k repeats m times per turn and moves on by one repeat in F frames */
static double streaks(double r, double phi, int fr, int F) {
    double k = (r - 5.0) * 0.72, s = 0, w = 0;
    for (int i = (int)floor(k); i <= (int)floor(k) + 1; i++) {
        double t = 1 - fabs(k - i); t = t * t * (3 - 2 * t); int m = 3 + (i > 0 ? (int)(i * 0.7) : 0);
        double ph = m * phi - 2 * M_PI * fr / F + 2.4 * i + 1.1 * (r - 6), c = 0.5 + 0.5 * cos(ph);
        double lane = 0.5 + 0.5 * cos(ph * 2 + 1.3 + i); s += t * (0.75 * c * c + 0.25 * lane * c); w += t;
    }
    return s / w;
}
static void hole(int argc, char **a) {
    double Z = atof(a[2]); int N = (int)ceil(Z), F = atoi(a[3]), W = N * 8; FILE *f = fopen(a[4], "wb"); (void)argc;
    double shadow = Z * 4 / 2.55, M = shadow / sqrt(27.0);              /* pixels per unit of mass */
    double inc = 13 * M_PI / 180, roll = (argc > 5 ? atof(a[5]) : -11) * M_PI / 180, rin = 5.6, rout = Z * 4 / M * 0.985;
    enum { S = 5 };
    V nrm = v(sin(-roll) * cos(inc), cos(roll) * cos(inc), sin(inc)), e1 = norm(cross(nrm, v(0, 0, 1))), e2 = cross(nrm, e1);
    float *out = calloc(W * W * 3 * F, 4);
    for (int y = 0; y < W; y++) for (int x = 0; x < W; x++) for (int j = 0; j < S; j++) for (int i = 0; i < S; i++) {
        double px = (x + (i + 0.5) / S - W / 2.0) / M, py = (W / 2.0 - (y + (j + 0.5) / S)) * 1.06 / M;
        V p = v(px, py, 60), d = v(0, 0, -1); double h2 = dot(cross(p, d), cross(p, d)), trans[16]; for (int k = 0; k < F; k++) trans[k] = 1;
        double edge = clamp((1 - hypot(px, py) / (Z * 4 / M)) * 9, 0, 1);       /* nothing is cut off at the frame */
        for (int n = 0; n < 4000; n++) {
            double r = len(p); if (r < 2.02 || (r > 62 && n > 5)) break;
            double dt = clamp(r * r * 0.006, 0.02, 0.6); if (r > 25) dt = 1;
            #define ACC(q) mul((q), -3 * h2 / pow(len(q), 5))
            V k1 = ACC(p), p2 = add(p, mul(d, dt / 2)), d2 = add(d, mul(k1, dt / 2)), k2 = ACC(p2), pn = add(p, mul(d2, dt)), dn = add(d, mul(k2, dt));
            double s0 = dot(p, nrm), s1 = dot(pn, nrm); 
            if (s0 * s1 < 0) {
                V q = add(p, mul(sub(pn, p), s0 / (s0 - s1))); double rr = len(q);
                if (rr > rin && rr < rout + 2) {
                    double phi = atan2(dot(q, e2), dot(q, e1)), beta = sqrt(1 / (rr - 2)); V vel = norm(cross(nrm, q));
                    double g = sqrt(1 - 3 / rr) / (1 + 0.95 * beta * dot(vel, norm(dn))) ;       /* Doppler and gravity */
                    double prof = pow(rin / rr, 1.25) * smooth(rin, rin + 0.8, rr) * smooth(rout + 1.0, rout - 4.5, rr);
                    for (int k = 0; k < F; k++) {
                        double st = streaks(rr, phi, k, F), I = 1.65 * prof * pow(g, 2.6) * (0.30 + 1.15 * st), c[3];
                        double t = clamp(pow(I, 0.55) * 0.86, 0, 1), al = clamp(1.8 * prof * (0.5 + st), 0, 0.93); blackbody(t, c);
                        double lum = clamp(I * 1.25, 0, 1.15); lum = pow(lum, 0.82) * edge;
                        double mx = fmax(c[0], fmax(c[1], c[2])); for (int q3 = 0; q3 < 3; q3++) out[((k * W + y) * W + x) * 3 + q3] += trans[k] * c[q3] / mx * pow(mx, 0.35) * lum / (S * S);
                        trans[k] *= 1 - al;
                    }
                }
            }
            p = pn; d = dn;
        }
        /* The photon ring (light that went round the hole) is thinner than a pixel here, so it is drawn as a line of its own. */
        double b = hypot(px, py), line = N < 8 ? 0 : exp(-pow((b - 5.25) * M / 0.48, 2)), side = 0.5 - 0.5 * px / b, c[3]; blackbody(0.34 + 0.40 * side, c);
        for (int k = 0; k < F; k++) for (int q = 0; q < 3; q++) out[((k * W + y) * W + x) * 3 + q] += trans[k] * line * c[q] * (0.9 + 0.9 * side) / (S * S);
    }
    fwrite(out, 4, W * W * 3 * F, f); fclose(f);
}

int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "see the top of render.c\n"); return 2; }
    if (!strcmp(argv[1], "rock")) rock(argc, argv); else if (!strcmp(argv[1], "boom")) boom(argc, argv);
    else if (!strcmp(argv[1], "planet")) planet(argc, argv);
    else if (!strcmp(argv[1], "hole")) hole(argc, argv); else return 2;
    return 0;
}
