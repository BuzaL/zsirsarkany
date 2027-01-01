/* konyv3d.c - the pictures of the booklet: the dragon in twelve colours, greasy letters, tub, drop, shield, bomb, planet, rocks, hole.
 *
 * Made from gfx/title/title3d.c, the program of the opening picture: everything is rendered from formulas, without pictures, fonts
 * or meshes. New here: a free window and a transparent background, the dragon's face of the final opening picture, letters from a
 * file of round strokes (betu.py), and the small things (item). All options are key=value, see main; kepek.py calls it.
 *
 *   gcc -O3 -march=native -ffast-math -fopenmp konyv3d.c -o konyv3d -lm          cl /O2 /fp:fast /arch:AVX2 /openmp konyv3d.c
 * Writes raw RGBA, 4 bytes a dot.
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, z; } V;
static inline V v(float x, float y, float z) { V r = {x, y, z}; return r; }
static inline V add(V a, V b) { return v(a.x+b.x, a.y+b.y, a.z+b.z); }
static inline V sub(V a, V b) { return v(a.x-b.x, a.y-b.y, a.z-b.z); }
static inline V mul(V a, float s) { return v(a.x*s, a.y*s, a.z*s); }
static inline V mulv(V a, V b) { return v(a.x*b.x, a.y*b.y, a.z*b.z); }
static inline float dot(V a, V b) { return a.x*b.x + a.y*b.y + a.z*b.z; }
static inline float len(V a) { return sqrtf(dot(a, a)); }
static inline V norm(V a) { return mul(a, 1.f/(len(a)+1e-12f)); }
static inline V cross(V a, V b) { return v(a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x); }
static inline float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static inline float sat(float x) { return clampf(x, 0, 1); }
static inline float mixf(float a, float b, float t) { return a + (b-a)*t; }
static inline V mixv(V a, V b, float t) { return add(mul(a, 1-t), mul(b, t)); }
static inline float smooth(float a, float b, float x) { float t = sat((x-a)/(b-a)); return t*t*(3-2*t); }
static inline float smin(float a, float b, float k) {
    float h = fmaxf(k - fabsf(a-b), 0)/k; return fminf(a, b) - h*h*k*0.25f; }
static inline float smax(float a, float b, float k) { return -smin(-a, -b, k); }

/* ---- noise ------------------------------------------------------------------------------ */
static inline float hash3(int x, int y, int z) {
    unsigned h = (unsigned)x*374761393u + (unsigned)y*668265263u + (unsigned)z*2147483647u*3u + 0x9e3779b9u;
    h = (h ^ (h >> 13))*1274126177u; h ^= h >> 16; h *= 2246822519u; h ^= h >> 13;
    return (h & 0xffffff)/16777216.f; }
static float noise(V p) {
    float fx = floorf(p.x), fy = floorf(p.y), fz = floorf(p.z);
    int X = (int)fx, Y = (int)fy, Z = (int)fz;
    float u = p.x-fx, w = p.y-fy, t = p.z-fz;
    u = u*u*u*(u*(u*6-15)+10); w = w*w*w*(w*(w*6-15)+10); t = t*t*t*(t*(t*6-15)+10);
    float r = 0;
    for (int k = 0; k < 2; k++) for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++)
        r += (i ? u : 1-u)*(j ? w : 1-w)*(k ? t : 1-t)*hash3(X+i, Y+j, Z+k);
    return r*2 - 1; }
static float fbm(V p, int n) {
    float a = 0.5f, r = 0;
    for (int i = 0; i < n; i++) { r += a*noise(p); p = add(mul(p, 2.03f), v(17.1f, 3.7f, 9.2f)); a *= 0.5f; }
    return r; }

/* ---- the black hole --------------------------------------------------------------------- */
/* Units: Schwarzschild radius = 1.  A photon with specific angular momentum h obeys
 * x'' = -3/2 h^2 x / r^5 in flat coordinates, which is the exact Binet equation of the metric. */
static float BH_X = 226, BH_Y = 108, BH_SCALE = 11.2f; static int STARS2 = 0;
//     /* pixels per Schwarzschild radius; the shadow is 2.6 of them */
#define BH_ROLL (-0.20f)
#define BH_TILT 0.155f       /* height of the eye above the disk plane, radians */
#define DISK_IN 2.6f
#define DISK_OUT 13.5f

static V ramp(float t) {     /* brightness -> colour of hot gas, chosen to run through the C64's
                                brown, orange, light red, yellow and white */
    static const float k[][4] = {{0,0,0,0},{.10f,.045f,.012f,.001f},{.26f,.17f,.055f,.004f},{.45f,.44f,.12f,.012f},
        {.62f,.74f,.27f,.045f},{.80f,.95f,.72f,.10f},{.93f,1.0f,.93f,.36f},{1.15f,1.1f,1.1f,1.0f},{9,1.2f,1.2f,1.2f}};
    for (int i = 1; i < 9; i++) if (t < k[i][0]) {
        float f = (t-k[i-1][0])/(k[i][0]-k[i-1][0]);
        return v(mixf(k[i-1][1],k[i][1],f), mixf(k[i-1][2],k[i][2],f), mixf(k[i-1][3],k[i][3],f)); }
    return v(1.2f,1.2f,1.2f); }

static V stars(V d) {        /* distant sky by direction; stays sparse on purpose */
    V c = v(0,0,0);
    const float G = 13;
    V p = mul(d, G); int X = floorf(p.x), Y = floorf(p.y), Z = floorf(p.z);
    for (int k = -1; k <= 1; k++) for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        float h = hash3(X+i, Y+j, Z+k+77);
        if (h > 0.05f) continue;
        V q = norm(v(X+i+hash3(X+i,Y+j,Z+k+5), Y+j+hash3(X+i,Y+j,Z+k+9), Z+k+hash3(X+i,Y+j,Z+k+13)));
        float a = len(sub(q, d));
        float m = hash3(X+i, Y+j, Z+k+31);
        c = add(c, mul(m > .75f ? v(1,.85f,.7f) : v(.8f,.9f,1), (0.35f + 2.6f*m*m)*expf(-a*a/(2*2.5e-6f)))); }
    return c; }

/* Bright near stars, placed by hand on the centres of the C64's double pixels: x, y, brightness, warmth */
static const float STAR[][4] = {{7,30,.9f,.2f},{313,20,.7f,0},{5,122,.5f,0},{35,57,.45f,0},{77,57,1.6f,0},{119,61,.5f,1},{9,160,1.2f,1},{27,146,.4f,0},{313,120,.9f,0},{297,133,.4f,0},{239,170,1.4f,0},{181,163,.5f,0},
    {219,190,.4f,1},{165,193,.9f,0},{151,170,.35f,0},{247,186,.6f,0},{13,196,.6f,0},{63,68,.35f,1},{317,56,.5f,0},{229,48,.0f,0},{305,96,.0f,0},{195,175,.7f,1},{3,96,.35f,0}};
static V nearstars(float x, float y) {
    V c = v(0,0,0);
    if (!STARS2) for (unsigned i = 0; i < sizeof STAR/sizeof *STAR; i++) { const float *s = STAR[i]; float dx = fabsf(x-s[0]), dy = fabsf(y-s[1]-.5f); if (dx > 9 || dy > 9) continue;
        float g = 1.5f*s[2]*expf(-(dx*dx*.9f+dy*dy*2.4f)); if (s[2] > 1) g += .5f*(expf(-dx*.75f-dy*dy*9) + expf(-dy*.75f-dx*dx*3));
        c = add(c, mul(s[3] > .5f ? v(1,.78f,.5f) : v(.80f,.90f,1), g)); }
    if (STARS2) { int X = floorf(x/11), Y = floorf(y/11);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { float h = hash3(X+i, Y+j, 501); if (h > .34f) continue;
            float cx = (X+i+hash3(X+i,Y+j,502))*11, cy = (Y+j+hash3(X+i,Y+j,503))*11, m = hash3(X+i,Y+j,504), dx = fabsf(x-cx), dy = fabsf(y-cy); float b = .12f+.9f*m*m*m*m;
            float g = b*expf(-(dx*dx+dy*dy)*5.f/(.35f+m)); if (m > .93f) g += .5f*(expf(-dx*.8f-dy*dy*22) + expf(-dy*.8f-dx*dx*22));
            c = add(c, mul(hash3(X+i,Y+j,505) > .7f ? v(1,.78f,.5f) : v(.80f,.90f,1), g)); } }
    return c; }

static V sky(float sx, float sy) {
    float cr = cosf(BH_ROLL), sr = sinf(BH_ROLL);
    float a = (sx-BH_X)/BH_SCALE, b = -(sy-BH_Y)/BH_SCALE;
    float px = a*cr - b*sr, py = a*sr + b*cr;
    const float D = 60;
    float ct = cosf(BH_TILT), st = sinf(BH_TILT);
    V eye = v(0, D*st, D*ct), fwd = v(0, -st, -ct), up = v(0, ct, -st), right = v(1, 0, 0);
    V dir = norm(add(add(mul(right, px/D), mul(up, py/D)), fwd));
    V x = eye, u = dir, h = cross(x, u); float h2 = dot(h, h);
    V col = v(0,0,0); float trans = 1; int fell = 0, cross_n = 0;
    for (int i = 0; i < 1200; i++) {
        float r = len(x);
        if (r < 1.005f) { fell = 1; break; }
        if (r > 22 && dot(x, u) > 0) break;      /* the star field is a shell 22 radii behind the hole */
        float dt = clampf(0.045f*r, 0.012f, 2.0f);
        if (fabsf(x.y) < 0.6f && r < DISK_OUT+2) dt = fminf(dt, 0.12f + fabsf(x.y)*0.6f);
        V acc = mul(x, -1.5f*h2/(r*r*r*r*r));
        V um = add(u, mul(acc, dt*0.5f)), xn = add(x, mul(um, dt));
        float rn = len(xn);
        V un = add(um, mul(xn, -1.5f*h2/(rn*rn*rn*rn*rn)*dt*0.5f));
        if (x.y*xn.y <= 0 && x.y != xn.y) {            /* through the disk plane */
            float f = x.y/(x.y-xn.y); V p = mixv(x, xn, f); float R = len(p);
            if (R > DISK_IN && R < DISK_OUT) {
                /* gas on a circular Kepler orbit: redshift g = nu_seen/nu_emitted */
                float om = sqrtf(0.5f/(R*R*R));
                V vel = mul(norm(v(p.z, 0, -p.x)), 1);  /* direction of rotation: left side comes to us */
                float vv = sqrtf(0.5f/fmaxf(R-1, .2f));  /* speed seen by a static observer */
                vv = fminf(vv, .72f);
                float mu = -dot(norm(u), vel);           /* photon travels from the gas to the eye */
                float g = sqrtf(1-1/R)*sqrtf(1-vv*vv)/(1 - vv*mu);
                float prof = powf(DISK_IN/R, 1.75f)*powf(1-sqrtf(DISK_IN*0.97f/R)*0.93f, 0.55f)*2.5f;
                float phi = atan2f(p.z, p.x) + 9.f*powf(R, -0.5f) + om*0;
                float n = fbm(v(cosf(phi)*1.6f+3, sinf(phi)*1.6f, R*2.1f), 4);
                float n2 = fbm(v(cosf(phi)*5+13, sinf(phi)*5, R*5.5f), 3);
                float tex = clampf(1.0f + 2.1f*n + 1.0f*n2, 0.05f, 2.4f);
                float I = prof*powf(g, 2.1f)*tex*1.45f*(cross_n ? 2.2f : 1);  /* 4 would be bolometric; softened for the eye */
                float edge = smooth(DISK_IN, DISK_IN+.25f, R)*(1-smooth(DISK_OUT*0.52f, DISK_OUT, R + 1.6f*n));
                float al = sat(edge*(0.55f + 0.6f*tex*0.5f));
                V e = ramp(I*edge*1.0f);
                col = add(col, mul(e, trans*fminf(1, al*1.4f)));
                trans *= 1-al*0.9f; cross_n += R < 8; } }
        x = xn; u = un;
        if (trans < 0.02f) break; }
    { float b = (sqrtf(h2)-2.62f)/.075f; col = add(col, mul(v(.56f,.13f,.016f), trans*expf(-b*b))); }   /* bloom of the thin photon ring */
    if (!fell && trans > 0.02f) {
        V d = norm(x);
        col = add(col, mul(add(mul(stars(d), sy > 56), nearstars(sx, sy)), trans)); }
    return col; }

/* ---- dragon ----------------------------------------------------------------------------- */
enum { M_SKIN = 1, M_BELLY, M_EYE, M_BONE, M_WING, M_MOUTH, M_TOOTH, M_ROCK, M_DROP };
typedef struct { V x, y, z, o; } Frame;                 /* world = o + x*a + y*b + z*c */
static inline V into(const Frame *f, V p) { p = sub(p, f->o); return v(dot(p,f->x), dot(p,f->y), dot(p,f->z)); }
static inline V outof(const Frame *f, V p) { return add(add(mul(f->x,p.x), mul(f->y,p.y)), mul(f->z,p.z)); }
static Frame F_body, F_head, F_wing[2];
static int KOMISZ = 1, FANGS = 0, HANDS = 1, DROPS = 1, SCENE = 0; static V FANG[2], SKIN1 = {.030f,.31f,.022f}, SKIN2 = {.075f,.50f,.045f}, WEB1 = {.36f,.30f,.03f}, WEB2 = {.30f,.10f,.008f};

static Frame frame(V o, float yaw, float pitch, float roll) {
    /* yaw turns the nose towards the viewer, pitch lifts it, roll leans the top towards the viewer */
    float cy = cosf(yaw), sy = sinf(yaw), cp = cosf(pitch), sp = sinf(pitch), cr = cosf(roll), sr = sinf(roll);
    V x = v(cy*cp, sp, sy*cp), z0 = v(-sy, 0, cy), y0 = cross(z0, x);
    Frame f; f.o = o; f.x = x; f.y = add(mul(y0, cr), mul(z0, sr)); f.z = sub(mul(z0, cr), mul(y0, sr));
    return f; }
static Frame child(const Frame *p, Frame c) {
    Frame f; f.x = outof(p, c.x); f.y = outof(p, c.y); f.z = outof(p, c.z); f.o = add(p->o, outof(p, c.o)); return f; }

static inline float ell(V p, V c, V r) {
    p = sub(p, c); V a = v(p.x/r.x, p.y/r.y, p.z/r.z), b = v(a.x/r.x, a.y/r.y, a.z/r.z);
    float k0 = len(a), k1 = len(b); return k0*(k0-1)/(k1+1e-6f); }
static inline float cone(V p, V a, V b, float ra, float rb) {      /* capsule with two radii */
    V pa = sub(p, a), ba = sub(b, a); float h = sat(dot(pa, ba)/dot(ba, ba));
    return len(sub(pa, mul(ba, h))) - mixf(ra, rb, h); }
static float bez(V p, V a, V b, V c, float ra, float rb, float pw) {    /* tapering curved tube */
    float best = 1e9f; V q = a; float t0 = 0;
    for (int i = 1; i <= 7; i++) {
        float t = i/7.f; V n = add(add(mul(a,(1-t)*(1-t)), mul(b,2*t*(1-t))), mul(c,t*t));
        V pa = sub(p, q), ba = sub(n, q); float h = sat(dot(pa, ba)/dot(ba, ba));
        float d = len(sub(pa, mul(ba, h))) - mixf(ra, rb, powf(mixf(t0, t, h), pw));
        best = i == 1 ? d : smin(best, d, .05f); q = n; t0 = t; }
    return best; }

typedef struct { float d; int m; float u, w; } Hit;     /* distance, material, two surface values */
static inline void put(Hit *h, float d, int m) { if (d < h->d) { h->d = d; h->m = m; h->u = h->w = 0; } }

/* The grin: half-angle, height and shape of the mouth on the snout */
#define MOUTH_A 1.32f
#define EYE_C v(.42f,.54f,.36f)
static void mouth(V q, float *inside, int *tooth, float *bump) {
    float a = atan2f(q.z, q.x - 0.02f), s = a/MOUTH_A;
    if (KOMISZ) { float mid = -0.33f + .26f*s*s*s*s + .12f*s*s + .05f*s, open = .030f*powf(fmaxf(1-s*s, 0), .3f);
        *inside = fabsf(s) > 1 || q.x < 0 ? -1 : open - fabsf(q.y-mid); *tooth = 0; *bump = 0; return; }
    float mid = -0.31f + 0.33f*s*s*s*s + 0.10f*s*s, open = 0.215f*powf(fmaxf(1-s*s, 0), 0.45f);
    float y = (q.y - mid)/(open + 1e-4f);
    float ins = (1 - fabsf(y))*open;                     /* > 0 inside, in units of length */
    if (fabsf(s) > 1) ins = -hypotf((fabsf(s)-1)*0.8f, q.y-mid);
    if (q.x < 0) ins = -1;
    *inside = ins; *tooth = 0; *bump = 0;
    if (ins > 0) {
        float ta = a/0.27f, ti = floorf(ta), tf = ta-ti-.5f;
        float up = 1 - 1.02f*powf(1 - powf(fabsf(tf)*2, 2.6f), .5f);      /* rounded tips of the upper row */
        float tb = ta+.5f, tj = floorf(tb), tg = tb-tj-.5f;
        float lo = -1 + 0.66f*powf(1 - powf(fabsf(tg)*2, 2.6f), .5f);
        float du = (y-up)*open, dl = (lo-y)*open, e = fmaxf(du, dl);
        if (e > 0.004f) { *tooth = 1; *bump = fminf(e, .06f); } } }

static Hit dragon(V w) {
    Hit h = {1e9f, 0, 0, 0};
    V p = into(&F_body, w);
    float far = len(sub(p, v(-.1f, .45f, 0)));
    if (far > 4.6f) { h.d = far - 4.0f; return h; }
    /* trunk */
    float b = ell(p, v(0,0,0), v(1.28f,1.14f,1.20f));
    b = smin(b, ell(p, v(.22f,-.44f,0), v(1.32f,1.22f,1.34f)), .35f);
    b = smin(b, ell(p, v(-.95f,-.16f,0), v(.92f,.92f,.94f)), .4f);
    /* tail */
    b = smin(b, bez(p, v(-1.15f,-.1f,0), v(-2.45f,-.75f,.25f), v(-2.75f,.75f,.45f), .60f, .10f, .62f), .28f);
    /* legs: chubby thighs, feet trailing behind */
    for (int s = -1; s <= 1; s += 2) {
        b = smin(b, ell(p, v(-.80f,-.84f,.84f*s), v(.52f,.46f,.40f)), .16f);
        b = smin(b, cone(p, v(-1.02f,-1.08f,.88f*s), v(-1.55f,-1.20f,.90f*s), .28f, .22f), .14f);
        for (int t = -1; t <= 1; t++)
            b = smin(b, len(sub(p, v(-1.73f-.03f*(t==0), -1.28f+.02f*t*s, (.90f+.15f*t)*s))) - .125f, .07f);
        /* arms */
        V sh = v(.72f,.02f,1.06f*s), el = HANDS ? (s > 0 ? v(1.45f,-.34f,1.38f) : v(1.62f,-.16f,-.86f)) : s > 0 ? v(1.12f,-.40f,1.42f) : v(1.55f,-.18f,-.95f),
          ha = HANDS ? (s > 0 ? v(2.12f,-.10f,.86f) : v(2.28f,.02f,-.26f)) : s > 0 ? v(1.60f,-.32f,1.30f) : v(2.20f,-.30f,-.70f);
        b = smin(b, cone(p, sh, el, .27f, .19f), .13f);
        b = smin(b, cone(p, el, ha, .185f, .165f), .06f);
        V hf = norm(sub(ha, el));
        for (int t = -1; t <= 1; t++) {
            V f = add(add(ha, mul(hf, .15f)), v(-.02f*t*t, .125f*t, .05f*(1-t*t)*s));
            b = smin(b, len(sub(p, f)) - .092f, .05f); } }
    put(&h, b, M_SKIN);
    /* claws */
    for (int s = -1; s <= 1; s += 2) for (int t = -1; t <= 1; t++) {
        V f = v(-1.79f, -1.32f+.02f*t*s, (.90f+.15f*t)*s);
        put(&h, cone(p, f, add(f, v(-.17f,-.10f,0)), .07f, .012f), M_BONE); }
    /* tail spade */
    { V q = sub(p, v(-2.78f,1.00f,.46f)); float c = cosf(.35f), s = sinf(.35f);
      V r = v(q.x*c - q.y*s, q.x*s + q.y*c, q.z);
      float ax = fabsf(r.x), d2 = fmaxf(ax*.82f + r.y*.57f - .34f, -r.y - .16f - ax*.35f);
      float d = smax(d2, fabsf(r.z) - .10f + ax*.10f, .10f);
      h.d = smin(h.d, d*0.85f, .10f); if (d < b) h.m = M_SKIN; }
    /* wings: a curved bat wing, thin, with three fingers */
    for (int s = 0; s < 2; s++) {
        V q = into(&F_wing[s], w);                       /* x back, y up, z thickness */
        if (len(sub(q, v(.55f,.65f,0))) > 1.7f) continue;
        q.z += .16f*q.x*q.x - .10f*q.y + .05f;
        V tip[4] = {{.42f,1.42f,0},{1.08f,1.16f,0},{1.42f,.62f,0},{1.10f,.02f,0}}, root = {0,0,0}, knuck = {-.06f,.74f,0};
        float bones = cone(q, root, knuck, .115f, .075f), web = 1e9f;
        for (int i = 0; i < 4; i++) bones = fminf(bones, cone(q, i==3 ? root : knuck, tip[i], .065f, .022f));
        /* membrane: triangles fan between fingers, each with a scalloped outer edge */
        V fan[5] = {tip[0],tip[1],tip[2],tip[3],root};
        for (int i = 0; i < 3; i++) {
            V a = fan[i], c = fan[i+1]; float e = 0;
            V k = knuck; float d;
            #define EDGE(P,Q) ((q.x-(P).x)*((Q).y-(P).y) - (q.y-(P).y)*((Q).x-(P).x))/sqrtf(((Q).x-(P).x)*((Q).x-(P).x)+((Q).y-(P).y)*((Q).y-(P).y))
            d = fmaxf(-EDGE(k,a), EDGE(k,c)); 
            V m = mul(add(a,c), .5f); V o = norm(sub(m, k)); float half = len(sub(a,c))*.5f;
            float R = half*1.45f; V cc = add(m, mul(o, sqrtf(R*R-half*half)));
            e = R - sqrtf((q.x-cc.x)*(q.x-cc.x)+(q.y-cc.y)*(q.y-cc.y));
            d = fmaxf(d, e);
            float cap = (q.x-m.x)*o.x+(q.y-m.y)*o.y; d = fmaxf(d, cap);
            web = fminf(web, d); }
        { float d = fmaxf(EDGE(root,knuck), -EDGE(root,tip[3])); d = fmaxf(d, EDGE(knuck,tip[3])); web = fminf(web, d); }
        float mem = fmaxf(web, fabsf(q.z) - .018f)*.75f;
        put(&h, smin(bones, b+.02f, .12f)*.9f, M_SKIN);
        put(&h, mem, M_WING); }
    /* grease flying off */
    if (DROPS) { static const float D[4][4] = {{-2.35f,-1.75f,.5f,.13f},{-3.05f,-1.35f,.4f,.085f},{.75f,-2.02f,.6f,.12f},{.52f,-2.42f,.6f,.07f}};
      for (int i = 0; i < 4; i++) { V a = v(D[i][0],D[i][1],D[i][2]); put(&h, cone(p, a, add(a, v(i<2 ? .42f*D[i][3]/.13f : .06f, i<2 ? .12f : .30f*D[i][3]/.12f, 0)), D[i][3], .012f), M_SKIN); } }
    /* back plates between the wings and the tail */
    for (int i = 0; i < 5; i++) {
        static const float bx[5] = {-1.95f,-1.62f,-1.24f,-.86f,.42f}, by[5] = {-.12f,.10f,.42f,.72f,.98f}, bh[5] = {.18f,.22f,.27f,.28f,.001f};
        if (i == 4) break;
        V a = v(bx[i], by[i], .06f); put(&h, cone(p, a, add(a, v(-.16f, bh[i], 0)), .13f, .02f), M_BONE); }
    /* head */
    V q = into(&F_head, w); float hd = len(sub(q, v(.2f,.1f,0)));
    if (hd > 2.0f) { h.d = fminf(h.d, hd-1.7f); }
    else {
        float az = fabsf(q.z); V m = v(q.x, q.y, az);
        float k = ell(q, v(0,.08f,0), v(.76f,.68f,.74f));
        k = smin(k, ell(q, v(.52f,-.16f,0), v(.68f,.46f,.64f)), .25f);           /* snout */
        k = smin(k, ell(m, v(.18f,-.30f,.42f), v(.44f,.38f,.36f)), .2f);         /* cheeks */
        k = smin(k, ell(q, v(.44f,-.52f,0), v(.68f,.42f,.62f)), .15f);           /* jaw */
        k = smin(k, len(sub(m, v(1.00f,.13f,.20f))) - .125f, .14f);               /* nostril bumps */
        k = smax(k, -(len(sub(m, v(1.13f,.17f,.235f))) - .065f), .05f);
        /* brows and lids */
        V ec = EYE_C; V eq = sub(m, ec);
        float ball = len(eq) - .39f, lid = len(eq) - .44f;
        V cut = norm(v(.55f,-.80f,.12f)); if (!KOMISZ) lid = smax(lid, dot(eq, cut) + .02f, .04f);
        else { V c1 = norm(v(.34f,-.90f,.26f)), c2 = norm(v(.30f,.95f,0)); float l0 = lid; lid = smax(l0, dot(eq, c1) - .125f, .03f); lid = fminf(lid, smax(l0, dot(eq, c2) + .25f, .03f));
            lid = smin(lid, cone(m, v(.74f,.80f,.16f), v(.50f,.97f,.56f), .085f, .05f), .12f); }
        k = smin(k, lid, .10f);
        float ins, bump; int tooth; mouth(q, &ins, &tooth, &bump);
        int mk = M_SKIN;
        if (k < .3f) {
            float lip = .05f*expf(-(ins+.05f)*(ins+.05f)/.0022f);
            if (q.x > -.1f) { k -= lip; k += (KOMISZ ? .07f : .10f)*smooth(0, .035f, ins); if (ins > (KOMISZ ? .004f : .012f)) { mk = tooth ? M_TOOTH : M_MOUTH; k -= bump*1.1f; } } }
        k *= .8f;
        /* horn-ears */
        float e = KOMISZ ? bez(m, v(-.12f,.48f,.36f), v(-.14f,1.08f,.50f), v(-.60f,1.62f,.70f), .25f, .025f, .9f) : bez(m, v(-.18f,.52f,.36f), v(-.18f,1.02f,.50f), v(-.42f,1.36f,.62f), .21f, .03f, .9f);
        /* neck joins with the trunk */
        float nk = smin(h.m == M_SKIN ? h.d : 1e9f, k, mk == M_SKIN ? .22f : .001f);
        if (k < h.d || nk < h.d) { h.d = fminf(nk, h.d); h.m = mk; if (mk != M_SKIN && k > nk+.01f) h.m = M_SKIN; h.u = 1; }
        if (e < h.d + .1f) { float t = sat((m.y-.55f)/.75f) + (KOMISZ ? .22f : 0); float jd = smin(h.d, e, .10f);
            if (e < h.d) { h.m = t > .42f ? M_BONE : M_SKIN; h.u = 1; } h.d = jd; }
        put(&h, ball, M_EYE);
        if (FANGS) for (int i = 0; i < 2; i++) put(&h, cone(q, FANG[i], add(FANG[i], v(.02f, -.23f, 0)), .070f, .012f), M_TOOTH); }
    return h; }

/* ---- asteroids -------------------------------------------------------------------------- */
typedef struct { float sx, sy, r; int seed; float sq; V col; } Rock;
static const Rock rocks_old[] = {
    {288, 174, 35, 19, .80f, {.21f,.20f,.19f}},
    { 24,  78, 12.5f, 11, .85f, {.36f,.29f,.24f}},
    {204, 188,  9, 23, .8f, {.34f,.31f,.30f}},
    {303,  66,  6.5f, 41, .8f, {.33f,.27f,.24f}},
    { 52, 186,  6.5f, 57, .85f, {.34f,.31f,.30f}} };
#define NR NRK
static Rock RK[32]; static int NRK = 0;
static float rockd(const Rock *R, V p, int fine) {      /* p in radii */
    float s = R->seed*7.3f;
    V q = v(p.x, p.y/R->sq, p.z);
    float r = len(q), d = r - .86f; V n = mul(q, 1/(r+1e-6f));
    d -= .30f*noise(add(mul(n, 1.3f), v(s,0,0)));
    for (int i = 0; i < 26; i++) {                       /* craters: bowl and rim */
        float z = 1-2*(i+.5f)/26, a = i*2.39996f + s, k = sqrtf(1-z*z);
        V c = norm(add(v(k*cosf(a), z, k*sinf(a)), mul(v(hash3(i,1,R->seed)-.5f, hash3(i,2,R->seed)-.5f, hash3(i,3,R->seed)-.5f), .7f)));
        float cr = .10f + .30f*powf(hash3(i,4,R->seed), 2.2f), x = len(sub(n, c))/cr;
        if (x < 1.6f) d -= cr*(x < 1 ? -.34f*(1-x*x)+.10f : .10f*expf(-(x-1)*(x-1)*16)); }
    if (fine) d -= .045f*fbm(add(mul(n, 5), v(s,2,0)), 4);
    return d*R->sq*.72f; }

/* ---- scene ------------------------------------------------------------------------------ */
static float DR_X = 97, DR_Y = 133, DR_S = 30, YAW = .58f, PITCH = .10f, ROLL = -.16f, HYAW = .42f, HPITCH = -.10f;
#define CAM 14.f
static V LKEY, LDISK, LDISK2, LFILL, LUNDER;

static V lights_env(V d) {   /* what a wet surface mirrors */
    V c = mul(v(.05f,.08f,.16f), .35f+.35f*d.y);
    /* key: a big soft window */
    V a = norm(cross(v(0,1,0), LKEY)), b = cross(LKEY, a);
    float f = dot(d, LKEY); if (f > 0) { float u = dot(d,a)/f, w = dot(d,b)/f;
        float box = (1-smooth(.30f,.40f,fabsf(u)))*(1-smooth(.34f,.44f,fabsf(w))); c = add(c, mul(v(1,1,.97f), 15*box)); }
    /* a second, smaller lamp for glints along the back */
    { float q = dot(d, norm(v(-.62f,.62f,.48f))); c = add(c, mul(v(1,1,.95f), 13*smooth(.970f, .982f, q))); }
    /* the glowing disk: a band low behind the dragon */
    float back = smooth(.05f, -.5f, d.z), band = expf(-powf((d.y - .22f*d.x)/.20f, 2));
    c = add(c, mul(v(1,.50f,.12f), 3.2f*back*band));
    return c; }


enum { T_GREASE = 20, T_STEEL, T_LABEL, T_SHIELD, T_RIM, T_BOMB, T_FUSE, T_SPARK, T_PLANET, T_RING };
static float cyl(V p, float r, float h, float k) { float a = hypotf(p.x, p.z) - r, b = fabsf(p.y) - h; return fminf(fmaxf(a, b), 0) + hypotf(fmaxf(a+k, 0), fmaxf(b+k, 0)) - k + (fmaxf(a,b) < -k ? k : 0)*0; }
static float ROT = .35f, TIP = .30f;
static V turn(V p) { float c = cosf(TIP), s = sinf(TIP); p = v(p.x, p.y*c - p.z*s, p.y*s + p.z*c); c = cosf(ROT); s = sinf(ROT); return v(p.x*c - p.z*s, p.y, p.x*s + p.z*c); }
static Hit item(V w) {
    Hit h = {1e9f, 0, 0, 0}; V p = turn(w);
    if (SCENE == 1) {                                                  /* a drop of grease */
        float d = len(sub(p, v(0,-.35f,0))) - .95f; d = smin(d, cone(p, v(0,.1f,0), v(.12f,1.55f,0), .62f, .03f), .5f); put(&h, d*.8f, T_GREASE); }
    if (SCENE == 2) {                                                  /* the tub */
        float y = p.y, r = .98f + .16f*y, q = hypotf(p.x, p.z), wall = fmaxf(fabsf(q - r) - .05f, fabsf(y) - 1.05f);
        wall = fminf(wall, fmaxf(q - r, fabsf(y+1.0f) - .06f)); put(&h, wall*.9f - .01f, fabsf(y+.10f) < .52f && q > r ? T_LABEL : T_STEEL);
        put(&h, hypotf(q-1.17f, y-1.05f) - .075f, T_STEEL); put(&h, hypotf(q-.84f, y+1.02f) - .06f, T_STEEL);
        float g = ell(p, v(0,.98f,0), v(1.10f,.42f + .05f*sinf(p.x*5)*cosf(p.z*4),1.10f)); g = smin(g, len(sub(p, v(.15f,1.42f,.1f))) - .30f, .35f);
        static const float DR[6][3] = {{.25f,.95f,.15f},{.95f,.60f,.12f},{1.75f,1.25f,.14f},{2.5f,.5f,.11f},{4.2f,.8f,.13f},{5.3f,.6f,.12f}};
        for (int i = 0; i < 6; i++) { float a = DR[i][0]; V t = v(1.20f*sinf(a), 1.06f, 1.20f*cosf(a)), e = v((1.16f-.14f*DR[i][1])*sinf(a), 1.06f-DR[i][1], (1.16f-.14f*DR[i][1])*cosf(a));
            g = smin(g, cone(p, t, e, DR[i][2]*.85f, DR[i][2]*1.15f), .13f); }
        put(&h, g*.8f, T_GREASE);
        { V k = v(p.x, p.y-1.0f, p.z+.25f); float c = cosf(.55f), s = sinf(.55f); k = v(k.x, k.y*c - k.z*s, k.y*s + k.z*c); float a = hypotf(k.x, k.y) - 1.22f; put(&h, k.y < 0 ? 9 : hypotf(a, k.z) - .045f, T_STEEL); } }
    if (SCENE == 3) {                                                  /* the shield */
        float x = fabsf(p.x), y = p.y, e = y > .2f ? fmaxf(x - 1.0f, y - 1.15f + .16f*cosf(x*3.1f)) : hypotf(x + .62f, (y-.2f)) - 1.62f; e = fmaxf(e, x - 1.0f);
        float z = p.z + .28f*p.x*p.x + .10f*p.y*p.y; put(&h, smax(e + .10f, fabsf(z) - .10f, .06f)*.8f, T_SHIELD); put(&h, smax(fabsf(e) - .11f, fabsf(z) - .17f, .08f)*.8f, T_RIM);
        put(&h, smax(fmaxf(fminf(fabsf(p.x) - .07f, fabsf(p.y-.25f) - .07f), e), fabsf(z) - .14f, .05f)*.8f, T_RIM); }
    if (SCENE == 4) {                                                  /* the vacuum bomb */
        put(&h, len(sub(p, v(0,-.25f,0))) - 1.05f, T_BOMB); { V q = sub(p, v(.42f,.72f,0)); float c = cosf(-.4f), s = sinf(-.4f); q = v(q.x*c - q.y*s, q.x*s + q.y*c, q.z); put(&h, cyl(q, .30f, .17f, .05f)*.9f, T_RIM); }
        put(&h, bez(p, v(.48f,.85f,0), v(.75f,1.45f,0), v(1.15f,1.30f,.1f), .07f, .055f, 1), T_FUSE); put(&h, len(sub(p, v(1.18f,1.30f,.1f))) - .16f - .07f*sinf(p.x*23)*sinf(p.y*21)*sinf(p.z*19), T_SPARK); }
    if (SCENE == 5) {                                                  /* a planet with a ring */
        put(&h, len(p) - 1, T_PLANET); float q = hypotf(p.x, p.z); put(&h, fmaxf(fabsf(p.y) - .012f, fabsf(q - 1.78f) - .38f)*.8f, T_RING); }
    return h; }
static Hit scene(V p) { return SCENE ? item(p) : dragon(p); }
static V normal(V p, float e) {
    V n = v(0,0,0);
    static const V k[4] = {{1,-1,-1},{-1,-1,1},{-1,1,-1},{1,1,1}};
    for (int i = 0; i < 4; i++) n = add(n, mul(k[i], scene(add(p, mul(k[i], e))).d));
    return norm(n); }
static float shadow(V p, V l, float k) {
    float r = 1, t = .05f;
    for (int i = 0; i < 40 && t < 6; i++) { float d = scene(add(p, mul(l, t))).d;
        r = fminf(r, .5f+.5f*k*d/t); if (r < 0) break; t += clampf(d, .03f, .5f); }
    r = sat(r); return r*r*(3-2*r); }
static float occl(V p, V n) {
    float o = 0, s = 1; for (int i = 1; i <= 5; i++) { float t = .07f*i*1.4f; o += (t - scene(add(p, mul(n, t))).d)*s; s *= .72f; }
    return sat(1 - 1.15f*o); }

static float bumpmap(V p, int m, float u) {             /* skin relief: soft round scales */
    V q = u ? into(&F_head, p) : into(&F_body, p);
    float s = 7.5f; q = mul(q, s);
    int X = floorf(q.x), Y = floorf(q.y), Z = floorf(q.z); float a = 9, b = 9;
    for (int k = -1; k <= 1; k++) for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        V c = v(X+i+.5f+.7f*(hash3(X+i,Y+j,Z+k)-.5f), Y+j+.5f+.7f*(hash3(X+i,Y+j,Z+k+91)-.5f), Z+k+.5f+.7f*(hash3(X+i,Y+j,Z+k+47)-.5f));
        V d = sub(q, c); float e = dot(d, d); if (e < a) { b = a; a = e; } else if (e < b) b = e; }
    return smooth(0, .8f, sqrtf(b)-sqrtf(a)); }

static V shade(V p, V rd, Hit h) {
    V n = normal(p, .004f), alb = v(.05f,.42f,.035f); float gloss = .85f, trans = 0, spec = 1;
    V bp = into(&F_body, p), hp = into(&F_head, p); int m = h.m;
    
    if (m == M_SKIN || m == M_WING) {
        float mott = fbm(mul(bp, 2.3f), 3);
        alb = mixv(SKIN1, SKIN2, sat(.45f+1.3f*mott));
        /* belly plates: the lower front of the trunk, white like the dragon in the game */
        if (!h.u) {
            V c = sub(bp, v(.18f,-.15f,0)); V c1 = norm(c); float bd = dot(c1, norm(v(.62f,-.78f,0)));
            float lim = .56f, inr = bp.x > -.75f ? 1 : 0; float r = len(c);
            if (inr && r < 1.80f && fabsf(bp.z) < 1.30f) {
                float k = smooth(lim-.02f, lim+.03f, bd);
                float th = atan2f(c.y, c.x)*5.4f, f = th - floorf(th);
                float gr = smooth(0, .16f, f)*smooth(1.0f, .90f, f);
                V bc = mul(v(.90f,.88f,.80f), .30f+.70f*gr);
                /* arms and thighs lie over the belly and stay green */
                float arm = fminf(cone(bp, v(.72f,.02f,1.06f), v(1.12f,-.40f,1.42f), .27f, .19f), cone(bp, v(1.12f,-.40f,1.42f), v(1.8f,-.30f,1.26f), .185f, .165f));
                arm = fminf(arm, fminf(cone(bp, v(.72f,.02f,-1.06f), v(1.55f,-.18f,-.95f), .27f, .19f), cone(bp, v(1.55f,-.18f,-.95f), v(2.4f,-.30f,-.65f), .185f, .2f)));
                if (HANDS) { arm = fminf(cone(bp, v(.72f,.02f,1.06f), v(1.45f,-.34f,1.38f), .27f, .19f), cone(bp, v(1.45f,-.34f,1.38f), v(2.25f,-.05f,.80f), .185f, .2f)); arm = fminf(arm, fminf(cone(bp, v(.72f,.02f,-1.06f), v(1.62f,-.16f,-.86f), .27f, .19f), cone(bp, v(1.62f,-.16f,-.86f), v(2.4f,.05f,-.2f), .185f, .2f))); }
                arm = fminf(arm, ell(bp, v(-.80f,-.84f,.84f), v(.52f,.46f,.40f)));
                k *= smooth(.03f, .07f, arm);
                alb = mixv(alb, bc, k); if (k > .5f) { m = M_BELLY; n = norm(add(n, mul(outof(&F_body, norm(v(-c.y,c.x,0))), .55f*(smooth(.2f,0,f)-smooth(.8f,1,f))))); } } }
        if (m == M_SKIN) {
            float e = .012f, b0 = bumpmap(p, m, h.u);
            V g = v(bumpmap(add(p, v(e,0,0)), m, h.u)-b0, bumpmap(add(p, v(0,e,0)), m, h.u)-b0, bumpmap(add(p, v(0,0,e)), m, h.u)-b0);
            g = mul(g, 1/e); g = sub(g, mul(n, dot(g, n)));
            n = norm(sub(n, mul(g, -.0085f))); alb = mul(alb, .88f+.16f*b0); }
        if (m == M_WING) { V wq = into(&F_wing[bp.z > 0 ? 0 : 1], p); float f = sat(len(sub(wq, v(-.06f,.74f,0)))/1.45f); alb = mixv(SKIN1, mixv(WEB1, WEB2, smooth(.55f,1,f)), smooth(.1f,.6f,f)); trans = .6f*f; gloss = .5f; }
    } else if (m == M_EYE) {
        V q = v(hp.x, hp.y, fabsf(hp.z)); V d = norm(sub(q, EYE_C));
        float side = hp.z > 0 ? 1 : -1; V look = norm(v(.80f, KOMISZ ? -.10f : -.02f, side > 0 ? .38f : -.42f)); if (KOMISZ) look = norm(v(.86f, -.13f, side > 0 ? .30f : -.10f));
        float a = acosf(clampf(dot(d, look), -1, 1));
        alb = v(.95f,.95f,.93f);
        if (a < .62f) alb = mixv(v(.10f,.45f,.04f), v(.03f,.16f,.02f), smooth(.50f,.62f,a));
        if (a < .52f) alb = v(.003f,.003f,.004f);
        gloss = 1;
    } else if (m == M_TOOTH) { alb = v(.98f,.95f,.84f); gloss = .8f; }
    else if (m == M_BONE) { alb = v(.80f,.72f,.42f); gloss = .8f; }
    else if (m == M_MOUTH) { alb = v(.05f,.006f,.008f); gloss = .2f; }
    if (dot(n, rd) > 0) n = norm(sub(n, mul(rd, 1.02f*dot(n, rd))));
    V o = add(p, mul(n, .015f));
    float ao = occl(p, n), sk = shadow(o, LKEY, 4.5f), sd = shadow(o, LDISK, 9), sd2 = shadow(o, LDISK2, 9);
    float wrap = m == M_SKIN || m == M_BELLY ? .18f : 0;
    float dk = sat((dot(n, LKEY)+wrap)/(1+wrap)), dd = sat(dot(n, LDISK)), dd2 = sat(dot(n, LDISK2)), df = sat(.5f+.5f*dot(n, LFILL));
    V L = mul(v(1,.98f,.93f), 2.2f*dk*(m == M_TOOTH ? .55f+.45f*sk : sk));
    L = add(L, mul(v(1,.46f,.10f), 2.4f*dd*sd));
    L = add(L, mul(v(1,.56f,.16f), 1.5f*dd2*sd2));
    L = add(L, mul(v(1,.80f,.34f), (m == M_BELLY ? .22f : 1.0f)*sat(.25f+.75f*dot(n, LUNDER))*(.35f+.65f*ao)));       /* near edge of the disk, from below */
    L = add(L, mul(v(.10f,.20f,.42f), .30f*df*ao));
    L = add(L, mul(v(.10f,.12f,.12f), (m == M_TOOTH ? 3.2f : m == M_BELLY ? 2.0f : 1.5f)*ao));
    V c = mulv(alb, L);
    if (trans > 0) c = add(c, mul(mulv(alb, v(1.6f,.75f,.2f)), 1.5f*sat(-dot(n, LDISK)+.25f)));    /* disk light through the web */
    if (m == M_TOOTH) c = mixv(c, mul(alb, .85f), .55f);
    if (m == M_EYE) c = mixv(c, mul(alb, .95f), .72f);
    float catchl = 0;
    if (m == M_EYE) {     /* one hard glint, two double pixels wide on the C64 */
        V d = norm(sub(v(hp.x, hp.y, fabsf(hp.z)), EYE_C)), g = hp.z > 0 ? v(.80f,.21f,.40f) : v(.86f,.21f,-.42f);
        catchl = 1-smooth(.15f, .19f, acosf(clampf(dot(d, norm(g)), -1, 1))); }
    /* wet coat */
    V r = sub(rd, mul(n, 2*dot(n, rd)));
    float fr = .045f + .955f*powf(1-sat(-dot(n, rd)), 5), vis = shadow(o, r, 5);
    float glow = .35f + .65f*vis;
    V env = lights_env(r); c = add(c, mul(env, gloss*(m == M_EYE ? 0 : fr + .035f)*glow*spec));
    /* sheen lobe of the grease around the sharp highlight */
    V hv = norm(sub(LKEY, rd)); float nh = sat(dot(n, hv));
    c = add(c, mul(v(.85f,1,.75f), gloss*(.62f*powf(nh, 30))*sk*(m == M_MOUTH ? .2f : m == M_EYE ? 0 : 1)));
    if (m == M_EYE) { c = mixv(c, v(1.3f,1.3f,1.3f), catchl); }
    return c; }


static V itemshade(V p, V rd, Hit h) {
    V n = normal(p, .004f), q = turn(p), alb = v(.5f,.5f,.5f); float gloss = .8f, glow = 0; int m = h.m;
    if (m == T_GREASE) alb = mixv(v(.90f,.40f,.01f), v(1.0f,.62f,.04f), sat(.5f+.4f*q.y)); else if (m == T_STEEL) { alb = v(.42f,.45f,.50f); }
    else if (m == T_LABEL) { alb = v(.86f,.83f,.74f); gloss = .25f; if (fabsf(fabsf(q.y+.10f) - .44f) < .035f) alb = v(.05f,.34f,.04f); }
    else if (m == T_SHIELD) alb = q.x*(q.y-.25f) > 0 ? v(.05f,.52f,.50f) : v(.02f,.30f,.34f); else if (m == T_RIM) alb = v(.62f,.66f,.70f);
    else if (m == T_BOMB) alb = v(.78f,.16f,.24f); else if (m == T_FUSE) { alb = v(.55f,.42f,.25f); gloss = .1f; } else if (m == T_SPARK) { alb = v(1,.75f,.2f); glow = 1; }
    else if (m == T_PLANET) { float b = fbm(v(q.x*1.2f, q.y*7 + .5f*noise(mul(q, 3)), q.z*1.2f), 4); alb = mixv(v(.16f,.10f,.46f), v(.60f,.30f,.66f), sat(.5f+1.3f*b)); gloss = .05f; }
    else if (m == T_RING) { float r = hypotf(q.x, q.z), b = .5f+.5f*sinf(r*38)*sinf(r*17+1); alb = mixv(v(.34f,.10f,.20f), v(.85f,.42f,.48f), b); gloss = 0; }
    if (dot(n, rd) > 0) n = mul(n, -1);
    V o = add(p, mul(n, .02f)); float ao = occl(p, n), sk = shadow(o, LKEY, 5), dk = sat((dot(n, LKEY)+.12f)/1.12f);
    V L = mul(v(1,.98f,.93f), 2.0f*dk*sk); L = add(L, mul(v(1,.55f,.22f), .55f*sat(dot(n, LDISK2)))); L = add(L, mul(v(.35f,.42f,.55f), .55f*ao*(.6f+.4f*n.y)));
    V c = mulv(alb, L); if (m == T_GREASE) c = add(c, mul(alb, .20f + .22f*powf(1-sat(-dot(n, rd)), 2)));
    V r = sub(rd, mul(n, 2*dot(n, rd))); float fr = .05f + .95f*powf(1-sat(-dot(n, rd)), 5); if (m == T_STEEL || m == T_RIM) fr = .28f + .6f*fr;
    c = add(c, mul(lights_env(r), gloss*(fr + .02f)*(.4f+.6f*shadow(o, r, 5)))); float nh = sat(dot(n, norm(sub(LKEY, rd)))); c = add(c, mul(v(1,1,.92f), gloss*.5f*powf(nh, 40)*sk));
    return glow > 0 ? v(1.3f,1.0f,.45f) : c; }

static V rockshade(const Rock *R, V p, V rd) {
    V n = v(0,0,0); static const V k[4] = {{1,-1,-1},{-1,-1,1},{-1,1,-1},{1,1,1}}; float e = R->r > 20 ? .006f : .02f;
    for (int i = 0; i < 4; i++) n = add(n, mul(k[i], rockd(R, add(p, mul(k[i], e)), 1)));
    n = norm(n);
    V ld = norm(v(BH_X-R->sx, -(BH_Y-R->sy), -14));       /* lit by the disk from behind */
    V lk = norm(v(-.70f,.66f,.26f));
    float s = 1, t = .04f; for (int i = 0; i < 24; i++) { float d = rockd(R, add(p, mul(lk, t)), 0); s = fminf(s, .5f+.5f*10*d/t); if (s < 0) break; t += clampf(d,.03f,.2f); if (t > 1.5f) break; }
    s = sat(s);
    float ma = 1 + .5f*fbm(mul(p, 3), 3);
    V L = mul(v(1,.98f,.95f), 2.3f*s*sat(dot(n, lk)));
    L = add(L, mul(v(1,.45f,.12f), 3.2f*sat(dot(n, ld))));
    L = add(L, v(.13f,.135f,.15f));
    (void)rd; return mul(mulv(R->col, L), ma); }

/* ---- greasy letters: round strokes from a file ------------------------------------------ */
typedef struct { int g; float ax, ay, bx, by, r; int drip; } Stroke;
static Stroke *ST; static int NST, NG; static float GB[256][4], LTOP = 0, LBOT = 25, INF = 5.0f; static V LC1 = {.20f,.90f,.14f}, LC2 = {.030f,.36f,.025f};
static float seg(float x, float y, float ax, float ay, float bx, float by) {
    float px = x-ax, py = y-ay, dx = bx-ax, dy = by-ay, h = sat((px*dx+py*dy)/(dx*dx+dy*dy+1e-6f)); return hypotf(px-dx*h, py-dy*h); }
static void readletters(const char *f) {
    FILE *q = fopen(f, "r"); if (!q) exit(3); ST = malloc(sizeof(Stroke)*20000); Stroke t;
    while (fscanf(q, "%d %f %f %f %f %f %d", &t.g, &t.ax, &t.ay, &t.bx, &t.by, &t.r, &t.drip) == 7) { if (t.g >= NG) { NG = t.g+1; GB[t.g][0] = GB[t.g][1] = 1e9f; GB[t.g][2] = GB[t.g][3] = -1e9f; }
        float *b = GB[t.g], m = t.r + 5; b[0] = fminf(b[0], fminf(t.ax,t.bx)-m); b[1] = fminf(b[1], fminf(t.ay,t.by)-m); b[2] = fmaxf(b[2], fmaxf(t.ax,t.bx)+m); b[3] = fmaxf(b[3], fmaxf(t.ay,t.by)+m); ST[NST++] = t; } fclose(q); }
static float logod(float x, float y) {
    float best = 1e9f; int k = 0;
    while (k < NST) { int g = ST[k].g; float *b = GB[g]; if (x < b[0] || x > b[2] || y < b[1] || y > b[3]) { while (k < NST && ST[k].g == g) k++; continue; }
        float d = 1e9f, e = 1e9f; for (; k < NST && ST[k].g == g; k++) { Stroke *t = ST+k; if (!t->drip) d = fminf(d, seg(x, y, t->ax, t->ay, t->bx, t->by) - t->r);
            else { float u = sat((y-t->ay)/(t->by-t->ay)); float c = seg(x, y, t->ax, t->ay, t->bx, t->by) - t->r*(.62f+.10f*cosf(u*9)+.45f*smooth(.72f,1,u)); e = fminf(e, c); } }
        best = fminf(best, e < 1e8f ? smin(d, e, 3.2f) : d); }
    return best; }
static int logo(float x, float y, V *col, float *alpha) {
    float d = logod(x, y); if (d > 2.2f) return 0;
    if (d > 0) { *col = v(.004f,.02f,.004f); *alpha = 1-smooth(1.1f, 2.2f, d); return 1; }
    float R = INF, e = .2f, hgt[3], xs[3] = {x, x+e, x}, ys[3] = {y, y, y+e};
    for (int i = 0; i < 3; i++) { float t = sat(-logod(xs[i], ys[i])/R); hgt[i] = R*sqrtf(1-(1-t)*(1-t)); }
    V n = norm(v(-(hgt[1]-hgt[0])/e, (hgt[2]-hgt[0])/e, .95f)), l = norm(v(-.35f,.72f,.60f)), r = v(2*n.z*n.x, 2*n.z*n.y, 2*n.z*n.z-1);
    float dk = sat(dot(n, l)), t = sat((y-LTOP+4)/(LBOT-LTOP+6)); V alb = mixv(LC1, LC2, t), c = mul(alb, .22f + 1.05f*dk);
    c = add(c, mul(mixv(LC1, v(1,1,1), .3f), .20f*powf(sat(dot(n, norm(v(.5f,-.7f,.35f)))), 3)));                  /* light from below, through the grease */
    c = add(c, mul(v(1,1,.95f), 1.25f*smooth(.90f, .955f, dot(r, l)))); *col = c; *alpha = 1; return 1; }

/* ---- frame ------------------------------------------------------------------------------ */
static V tone(V c) { /* gentle shoulder, keeps the hue */
    float m = fmaxf(c.x, fmaxf(c.y, c.z)); if (m > .75f) { float t = .75f + .27f*(1-expf(-(m-.75f)/.45f)); float s = t/m;
        float w = sat((m-1.0f)*.55f); c = mul(c, s); c = mixv(c, v(t,t,t), w); } return c; }
static int enc(float x) { x = sat(x); x = x <= .0031308f ? 12.92f*x : 1.055f*powf(x, 1/2.4f)-.055f; return (int)(x*255+.5f); }

static V pixel(float sx, float sy, int layers, float *depth, float *cov) {
    *depth = -200; *cov = 0; V lc = v(0,0,0); float a = 0, la = 0;
    if (layers & 8 && logo(sx, sy, &lc, &a)) { la = a; if (a >= .999f) { *depth = 1e6f; *cov = 1; return tone(lc); } }
    V base = v(0,0,0); int done = 0;
    if (layers & 4) { float x = (sx-DR_X)/DR_S, y = -(sy-DR_Y)/DR_S; V ro = v(0,0,CAM), rd = norm(v(x, y, -CAM)); float t = CAM-4.6f;
        for (int i = 0; i < 300; i++) { V p = add(ro, mul(rd, t)); Hit h = scene(p); if (h.d < .0010f) { base = SCENE ? itemshade(p, rd, h) : shade(p, rd, h); done = 1; *depth = p.z*30; break; } t += h.d*.75f; if (t > CAM+4.5f) break; } }
    if (!done && layers & 2) for (int i = 0; i < NR && !done; i++) { const Rock *R = &RK[i]; float x = (sx-R->sx)/R->r, y = -(sy-R->sy)/R->r; if (x*x+y*y > 1.9f) continue;
        float t = 0; V ro = v(x,y,1.5f), rd = v(0,0,-1); for (int k = 0; k < 120; k++) { V p = add(ro, mul(rd, t)); float d = rockd(R, p, 1); if (d < .002f) { base = rockshade(R, p, rd); done = 1; break; } t += d; if (t > 3) break; } }
    *cov = done; if (!done && layers & 1) { base = sky(sx, sy); *cov = 1; }
    if (la > 0) { V r = mixv(mul(base, *cov), lc, la); float c = la + *cov*(1-la); *cov = c; return tone(mul(r, 1/c)); }
    return tone(base); }

int main(int argc, char **argv) {
    const char *out = "ki.raw"; int W = 1280, H = 800, A = 2, L = 15; float X0 = 0, Y0 = 0, UW = 320, HALO = .93f; V c1 = {.075f,.50f,.045f};
    for (int i = 1; i < argc; i++) { char *k = argv[i], *e = strchr(k, '='); if (!e) continue; *e++ = 0; float f = atof(e);
        #define P(n, x) if (!strcmp(k, n)) x
        P("out", out = e); P("w", W = f); P("h", H = f); P("aa", A = f); P("layers", L = f); P("x0", X0 = f); P("y0", Y0 = f); P("uw", UW = f); P("halo", HALO = f); P("bhx", BH_X = f); P("bhy", BH_Y = f); P("bhs", BH_SCALE = f); P("stars", STARS2 = f);
        P("drx", DR_X = f); P("dry", DR_Y = f); P("drs", DR_S = f); P("yaw", YAW = f); P("pitch", PITCH = f); P("roll", ROLL = f); P("hyaw", HYAW = f); P("hpitch", HPITCH = f); P("komisz", KOMISZ = f); P("hands", HANDS = f); P("drops", DROPS = f); P("scene", SCENE = f); P("rot", ROT = f); P("tip", TIP = f);
        P("letters", readletters(e)); P("ltop", LTOP = f); P("lbot", LBOT = f); P("inf", INF = f);
        P("skin", { sscanf(e, "%f,%f,%f", &c1.x, &c1.y, &c1.z); SKIN2 = c1; SKIN1 = mul(c1, .58f); WEB1 = add(mul(c1, .55f), v(.22f,.18f,.05f)); WEB2 = add(mul(c1, .35f), v(.20f,.07f,.01f)); });
        P("lcol", { V a; sscanf(e, "%f,%f,%f", &a.x, &a.y, &a.z); LC1 = a; LC2 = v(a.x*.30f, a.y*.36f, a.z*.30f); });
        P("rocks", { NR = 0; char *q = e; Rock r; int n; while (sscanf(q, "%f,%f,%f,%d%n", &r.sx, &r.sy, &r.r, &r.seed, &n) == 4) { r.sq = .83f; r.col = v(.30f,.27f,.25f); RK[NR++] = r; q += n; if (*q == ';') q++; } }); }
    F_body = frame(v(0,0,0), YAW, PITCH, ROLL); F_head = child(&F_body, frame(v(1.18f,1.00f,.10f), HYAW, HPITCH, .10f));
    { Frame a = {{-.86f,.10f,.42f},{.0f,1,.10f},{0,0,1},{-.18f,.72f,.55f}}, b = {{-.80f,.10f,-.35f},{.25f,1,-.30f},{0,0,1},{.10f,.80f,-.50f}};
      Frame *f[2] = {&a, &b}; for (int i = 0; i < 2; i++) { f[i]->x = norm(f[i]->x); f[i]->y = norm(sub(f[i]->y, mul(f[i]->x, dot(f[i]->x, f[i]->y)))); f[i]->z = cross(f[i]->x, f[i]->y); F_wing[i] = child(&F_body, *f[i]); } }
    if (KOMISZ && !SCENE) { for (int i = 0; i < 2; i++) { float a = i ? -.02f : .62f, s = a/MOUTH_A, y = -.315f + .26f*s*s*s*s + .12f*s*s + .05f*s; for (float r = 2; r > .2f; r -= .004f) { V q = v(.02f + r*cosf(a), y, r*sinf(a)); if (dragon(add(F_head.o, outof(&F_head, q))).d < .03f) { FANG[i] = v(.02f + (r+.015f)*cosf(a), y+.03f, (r+.015f)*sinf(a)); break; } } } FANGS = 1; }
    LKEY = norm(v(.22f,.78f,.62f)); LDISK = norm(v(.85f,.12f,-.42f)); LDISK2 = norm(v(-.80f,-.30f,-.40f)); LUNDER = norm(v(.75f,-.60f,.30f)); LFILL = norm(v(-.4f,-.7f,.5f));
    if (SCENE) LKEY = norm(v(-.45f,.70f,.62f));
    unsigned char *im = malloc((size_t)W*H*4); V *pic = malloc(sizeof(V)*W*H); float *dep = malloc(sizeof(float)*W*H), *cv = malloc(sizeof(float)*W*H); float U = UW/W; int y;
    #pragma omp parallel for schedule(dynamic, 4)
    for (y = 0; y < H; y++) for (int x = 0; x < W; x++) { V c = v(0,0,0); float zmax = -1e9f, ca = 0;
        for (int j = 0; j < A; j++) for (int i = 0; i < A; i++) { float z, o; V p = pixel(X0 + (x+(i+.5f)/A)*U, Y0 + (y+(j+.5f)/A)*U, L, &z, &o); zmax = fmaxf(zmax, z); ca += o; c = add(c, mul(v(sat(p.x), sat(p.y), sat(p.z)), o)); }
        pic[y*W+x] = ca > 0 ? mul(c, 1/ca) : v(0,0,0); cv[y*W+x] = ca/(A*A); dep[y*W+x] = zmax; }
    int rad = (int)(5*(DR_S/30)/U); if (rad < 2) rad = 2; int st = rad > 24 ? rad/12 : 2;
    #pragma omp parallel for schedule(dynamic, 8)
    for (y = 0; y < H; y++) for (int x = 0; x < W; x++) { float z = dep[y*W+x], s = 0, n = 0; V c = pic[y*W+x]; float a = cv[y*W+x];
        if (HALO > 0 && a > 0 && z < 1e5f) { for (int j = -rad; j <= rad; j += st) for (int i = -rad; i <= rad; i += st) { if (i*i+j*j > rad*rad || y+j < 0 || y+j >= H || x+i < 0 || x+i >= W) continue;
                float o = dep[(y+j)*W+x+i], w = expf(-2.2f*(i*i+j*j)/(float)(rad*rad)); n += w; if (o < 1e5f) s += w*sat((o-z-4)/9); } c = mul(c, 1 - HALO*smooth(.10f, .46f, s/n)); }
        unsigned char *q = im + ((size_t)y*W+x)*4; q[0] = enc(c.x); q[1] = enc(c.y); q[2] = enc(c.z); q[3] = (int)(a*255+.5f); }
    FILE *f = fopen(out, "wb"); fwrite(im, 4, (size_t)W*H, f); fclose(f); return 0; }
