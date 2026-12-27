/* title3d.c - opening picture of "Zsirsarkany" (Grease Dragon), rendered from formulas only.
 *
 * Signed distance functions for the dragon, the asteroids and the logo; null geodesics of the
 * Schwarzschild metric for the black hole and its accretion disk.  No pictures, fonts or meshes.
 *
 *   gcc -O3 -march=native -ffast-math -fopenmp title3d.c -o title3d -lm
 *   ./title3d OUT.ppm [WIDTH=1280] [AA=2] [LAYERS=15]      layers: 1 sky 2 rocks 4 dragon 8 logo
 *
 * Screen units everywhere: the C64 screen, 320 x 200, y down.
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
#define BH_X 226.f          /* centre on the screen */
#define BH_Y 108.f
#define BH_SCALE 11.2f      /* pixels per Schwarzschild radius; the shadow is 2.6 of them */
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
    for (unsigned i = 0; i < sizeof STAR/sizeof *STAR; i++) { const float *s = STAR[i]; float dx = fabsf(x-s[0]), dy = fabsf(y-s[1]-.5f); if (dx > 9 || dy > 9) continue;
        float g = 1.5f*s[2]*expf(-(dx*dx*.9f+dy*dy*2.4f)); if (s[2] > 1) g += .5f*(expf(-dx*.75f-dy*dy*9) + expf(-dy*.75f-dx*dx*3));
        c = add(c, mul(s[3] > .5f ? v(1,.78f,.5f) : v(.80f,.90f,1), g)); }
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
        V sh = v(.72f,.02f,1.06f*s), el = s > 0 ? v(1.12f,-.40f,1.42f) : v(1.55f,-.18f,-.95f),
          ha = s > 0 ? v(1.60f,-.32f,1.30f) : v(2.20f,-.30f,-.70f);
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
    { static const float D[4][4] = {{-2.35f,-1.75f,.5f,.13f},{-3.05f,-1.35f,.4f,.085f},{.75f,-2.02f,.6f,.12f},{.52f,-2.42f,.6f,.07f}};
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
        V cut = norm(v(.55f,-.80f,.12f)); lid = smax(lid, dot(eq, cut) + .02f, .04f);
        k = smin(k, lid, .10f);
        float ins, bump; int tooth; mouth(q, &ins, &tooth, &bump);
        int mk = M_SKIN;
        if (k < .3f) {
            float lip = .05f*expf(-(ins+.05f)*(ins+.05f)/.0022f);
            if (q.x > -.1f) { k -= lip; k += .10f*smooth(0, .035f, ins); if (ins > .012f) { mk = tooth ? M_TOOTH : M_MOUTH; k -= bump*1.1f; } } }
        k *= .8f;
        /* horn-ears */
        float e = bez(m, v(-.18f,.52f,.36f), v(-.18f,1.02f,.50f), v(-.42f,1.36f,.62f), .21f, .03f, .9f);
        /* neck joins with the trunk */
        float nk = smin(h.m == M_SKIN ? h.d : 1e9f, k, mk == M_SKIN ? .22f : .001f);
        if (k < h.d || nk < h.d) { h.d = fminf(nk, h.d); h.m = mk; if (mk != M_SKIN && k > nk+.01f) h.m = M_SKIN; h.u = 1; }
        if (e < h.d + .1f) { float t = sat((m.y-.55f)/.75f); float jd = smin(h.d, e, .10f);
            if (e < h.d) { h.m = t > .42f ? M_BONE : M_SKIN; h.u = 1; } h.d = jd; }
        put(&h, ball, M_EYE); }
    return h; }

/* ---- asteroids -------------------------------------------------------------------------- */
typedef struct { float sx, sy, r; int seed; float sq; V col; } Rock;
static const Rock rocks[] = {
    {288, 174, 35, 19, .80f, {.21f,.20f,.19f}},
    { 24,  78, 12.5f, 11, .85f, {.36f,.29f,.24f}},
    {204, 188,  9, 23, .8f, {.34f,.31f,.30f}},
    {303,  66,  6.5f, 41, .8f, {.33f,.27f,.24f}},
    { 52, 186,  6.5f, 57, .85f, {.34f,.31f,.30f}} };
#define NROCK (int)(sizeof rocks/sizeof *rocks)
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
#define DR_X 97.f           /* the dragon's place on the screen and its size */
#define DR_Y 133.f
#define DR_S 30.f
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

static Hit scene(V p) { return dragon(p); }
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
        alb = mixv(v(.030f,.31f,.022f), v(.075f,.50f,.045f), sat(.45f+1.3f*mott));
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
                arm = fminf(arm, ell(bp, v(-.80f,-.84f,.84f), v(.52f,.46f,.40f)));
                k *= smooth(.03f, .07f, arm);
                alb = mixv(alb, bc, k); if (k > .5f) { m = M_BELLY; n = norm(add(n, mul(outof(&F_body, norm(v(-c.y,c.x,0))), .55f*(smooth(.2f,0,f)-smooth(.8f,1,f))))); } } }
        if (m == M_SKIN) {
            float e = .012f, b0 = bumpmap(p, m, h.u);
            V g = v(bumpmap(add(p, v(e,0,0)), m, h.u)-b0, bumpmap(add(p, v(0,e,0)), m, h.u)-b0, bumpmap(add(p, v(0,0,e)), m, h.u)-b0);
            g = mul(g, 1/e); g = sub(g, mul(n, dot(g, n)));
            n = norm(sub(n, mul(g, -.0085f))); alb = mul(alb, .88f+.16f*b0); }
        if (m == M_WING) { V wq = into(&F_wing[bp.z > 0 ? 0 : 1], p); float f = sat(len(sub(wq, v(-.06f,.74f,0)))/1.45f); alb = mixv(v(.05f,.34f,.03f), mixv(v(.36f,.30f,.03f), v(.30f,.10f,.008f), smooth(.55f,1,f)), smooth(.1f,.6f,f)); trans = .6f*f; gloss = .5f; }
    } else if (m == M_EYE) {
        V q = v(hp.x, hp.y, fabsf(hp.z)); V d = norm(sub(q, EYE_C));
        float side = hp.z > 0 ? 1 : -1; V look = norm(v(.80f, -.02f, side > 0 ? .38f : -.42f));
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

/* ---- logo: eleven fat letters made of round strokes, running with grease ----------------- */
typedef struct { float w; int n; float s[6][4]; int accent; } Glyph;   /* unit box: x 0..w, y 0 top..1 bottom */
static const Glyph GL[] = {
    /* Z */ {.80f, 3, {{0,0,.80f,0},{.76f,.06f,.04f,.94f},{0,1,.80f,1}}, 0},
    /* S */ {.74f, 0, {{0}}, 0},
    /* I */ {.0f,  1, {{0,0,0,1}}, 1},
    /* R */ {.74f, 0, {{0}}, 0},
    /* A */ {.86f, 3, {{.43f,0,0,1},{.43f,0,.86f,1},{.20f,.70f,.66f,.70f}}, 1},
    /* K */ {.74f, 3, {{0,0,0,1},{.72f,0,.10f,.55f},{.22f,.45f,.74f,1}}, 0},
    /* N */ {.76f, 3, {{0,0,0,1},{0,.02f,.76f,.98f},{.76f,0,.76f,1}}, 0},
    /* Y */ {.82f, 3, {{0,0,.41f,.50f},{.82f,0,.41f,.50f},{.41f,.50f,.41f,1}}, 0} };
static const int WORD[11] = {0,1,2,3,1,4,3,5,4,6,7};     /* Z S I R S A R K A N Y */
#define LG_TOP 14.6f
#define LG_H 25.f            /* centre line height; the strokes add their radius */
#define LG_R 4.6f
#define LG_W 21.f            /* width of one box unit */
#define LG_GAP 12.6f
static float LGX[11];
static float seg(float x, float y, float ax, float ay, float bx, float by) {
    float px = x-ax, py = y-ay, dx = bx-ax, dy = by-ay, h = sat((px*dx+py*dy)/(dx*dx+dy*dy+1e-6f));
    return hypotf(px-dx*h, py-dy*h); }
static float arc(float x, float y, float cx, float cy, float rx, float ry, float a0, float a1) {
    float best = 1e9f, qx = 0, qy = 0;                    /* angles in turns, clockwise from the right */
    for (int i = 0; i <= 10; i++) { float a = 6.2831853f*mixf(a0, a1, i/10.f), nx = cx+rx*cosf(a), ny = cy+ry*sinf(a);
        if (i) best = fminf(best, seg(x, y, qx, qy, nx, ny));
        qx = nx; qy = ny; }
    return best; }
static float letter(int i, float x, float y) {           /* distance to letter i, negative inside */
    int k = WORD[i]; const Glyph *g = &GL[k];
    float wob = (i*37%11-5)*.18f; x -= LGX[i]; y -= LG_TOP + wob;
    float d = 1e9f, W = LG_W, H = LG_H, R = LG_R;
    if (k == 1) {          /* S */
        float w = g->w*W; d = arc(x, y, w*.5f, H*.25f, w*.5f, H*.25f, -.09f, -.75f);
        d = fminf(d, arc(x, y, w*.5f, H*.75f, w*.5f, H*.25f, -.25f, .41f)) + .5f; }
    else if (k == 3) {     /* R */
        float w = g->w*W; d = seg(x, y, 0, 0, 0, H); d = fminf(d, seg(x, y, 0, 0, w*.55f, 0)); d = fminf(d, seg(x, y, 0, H*.56f, w*.55f, H*.56f));
        d = fminf(d, arc(x, y, w*.55f, H*.28f, w*.42f, H*.28f, -.25f, .25f)); d = fminf(d, seg(x, y, w*.42f, H*.56f, w, H)); }
    else for (int j = 0; j < g->n; j++) d = fminf(d, seg(x, y, g->s[j][0]*W, g->s[j][1]*H, g->s[j][2]*W, g->s[j][3]*H));
    d -= R;
    if (g->accent) { float cx = k == 2 ? 0 : g->w*W*.5f; d = fminf(d, seg(x, y, cx-.6f, -R-3.7f, cx+4.6f, -R-7.4f) - 2.2f); }
    return d; }
/* drips: x offset in pixels from the letter's left stroke, length, thickness */
static const float DRIP[][4] = {{0,2,9,2.2f},{0,13,15,2.6f},{1,8,11,2.4f},{2,0,17,2.7f},{3,0,8,2.3f},{4,4,13,2.4f},{4,12,7,2.0f},{5,0,14,2.5f},{6,16,10,2.3f},{7,0,16,2.6f},{7,15,8,2.1f},{8,18,15,2.6f},{8,1,7,2.0f},{9,16,11,2.4f},{10,9,17,2.7f}};
static float logod(float x, float y, int *which) {
    float best = 1e9f;
    for (int i = 0; i < 11; i++) {
        if (x < LGX[i]-9 || x > LGX[i]+30) continue;
        float d = letter(i, x, y);
        for (unsigned j = 0; j < sizeof DRIP/sizeof *DRIP; j++) if ((int)DRIP[j][0] == i) {
            float dx = LGX[i]+DRIP[j][1], y0 = LG_TOP+LG_H, y1 = y0+LG_R+DRIP[j][2]*.52f, r = DRIP[j][3];
            float t = sat((y-y0)/(y1-y0));
            float e = seg(x, y, dx, y0, dx, y1) - r*(.62f+.10f*cosf(t*9)+.45f*smooth(.72f,1,t));
            d = smin(d, e, 3.2f); }
        if (d < best) { best = d; *which = i; } }
    return best; }
static int logo(float x, float y, V *col, float *alpha) {
    if (y > 66) return 0;
    int w = 0; float d = logod(x, y, &w);
    if (d > 2.6f) return 0;
    if (d > 0) { *col = v(0,0,0); *alpha = 1-smooth(1.6f, 2.6f, d); return 1; }           /* black outline keeps it readable */
    /* inflate: height from the distance to the edge, normal from its gradient */
    float R = 5.0f, e = .35f; int q;
    float hgt[3]; float xs[3] = {x, x+e, x}, ys[3] = {y, y, y+e};
    for (int i = 0; i < 3; i++) { float t = sat(-logod(xs[i], ys[i], &q)/R); hgt[i] = R*sqrtf(1-(1-t)*(1-t)); }
    V n = norm(v(-(hgt[1]-hgt[0])/e, (hgt[2]-hgt[0])/e, .95f));
    V l = norm(v(-.35f,.72f,.60f)), r = v(2*n.z*n.x, 2*n.z*n.y, 2*n.z*n.z-1);
    float dk = sat(dot(n, l)), t = sat((y-LG_TOP+4)/(LG_H+6));
    V alb = mixv(v(.20f,.90f,.14f), v(.030f,.36f,.025f), t);
    V c = mul(alb, .22f + 1.05f*dk);
    float s = smooth(.90f, .955f, dot(r, l)); c = add(c, mul(v(1,1,.95f), 1.25f*s));
    *col = c; *alpha = 1; return 1; }

/* ---- frame ------------------------------------------------------------------------------ */
static V tone(V c) { /* gentle shoulder, keeps the hue */
    float m = fmaxf(c.x, fmaxf(c.y, c.z)); if (m > .75f) { float t = .75f + .27f*(1-expf(-(m-.75f)/.45f)); float s = t/m;
        float w = sat((m-1.0f)*.55f); c = mul(c, s); c = mixv(c, v(t,t,t), w); } return c; }
static int enc(float x) { x = sat(x); x = x <= .0031308f ? 12.92f*x : 1.055f*powf(x, 1/2.4f)-.055f; return (int)(x*255+.5f); }

static V pixel(float sx, float sy, int layers, float *depth) {      /* depth in screen pixels, larger = nearer */
    *depth = -200;
    V c = v(0,0,0); float a;
    if (layers & 8 && logo(sx, sy, &c, &a) && a >= .999f) { *depth = 1e6f; return tone(c); }
    V lc = c; float la = (layers & 8) && logo(sx, sy, &lc, &a) ? a : 0;
    V base = v(0,0,0); int done = 0;
    if (layers & 4) {
        float x = (sx-DR_X)/DR_S, y = -(sy-DR_Y)/DR_S;
        V ro = v(0,0,CAM), rd = norm(v(x, y, -CAM));
        float t = CAM-4.6f;
        for (int i = 0; i < 220; i++) { V p = add(ro, mul(rd, t)); Hit h = scene(p);
            if (h.d < .0012f) { base = shade(p, rd, h); done = 1; *depth = p.z*DR_S; break; }
            t += h.d*.8f; if (t > CAM+4.5f) break; } }
    if (!done && layers & 2) for (int i = 0; i < NROCK && !done; i++) {
        const Rock *R = &rocks[i]; float x = (sx-R->sx)/R->r, y = -(sy-R->sy)/R->r; if (x*x+y*y > 1.9f) continue;
        float t = 0; V ro = v(x,y,1.5f), rd = v(0,0,-1);
        for (int k = 0; k < 90; k++) { V p = add(ro, mul(rd, t)); float d = rockd(R, p, 1); if (d < .002f) { base = rockshade(R, p, rd); done = 1; break; } t += d; if (t > 3) break; } }
    if (!done && layers & 1) base = sky(sx, sy);
    return tone(mixv(base, lc, la)); }

int main(int argc, char **argv) {
    const char *out = argc > 1 ? argv[1] : "title.ppm"; int W = argc > 2 ? atoi(argv[2]) : 1280, A = argc > 3 ? atoi(argv[3]) : 2, L = argc > 4 ? atoi(argv[4]) : 15;
    int H = W*200/320;
    F_body = frame(v(0,0,0), .58f, .10f, -.16f);
    F_head = child(&F_body, frame(v(1.18f,1.00f,.10f), .42f, -.10f, .10f));
    /* wing frames: x runs back, y up */
    { Frame a = {{-.86f,.10f,.42f},{.0f,1,.10f},{0,0,1},{-.18f,.72f,.55f}}, b = {{-.80f,.10f,-.35f},{.25f,1,-.30f},{0,0,1},{.10f,.80f,-.50f}};
      Frame *f[2] = {&a, &b}; for (int i = 0; i < 2; i++) { f[i]->x = norm(f[i]->x); f[i]->y = norm(sub(f[i]->y, mul(f[i]->x, dot(f[i]->x, f[i]->y)))); f[i]->z = cross(f[i]->x, f[i]->y); F_wing[i] = child(&F_body, *f[i]); } }
    LKEY = norm(v(.22f,.78f,.62f)); LDISK = norm(v(.85f,.12f,-.42f)); LDISK2 = norm(v(-.80f,-.30f,-.40f)); LUNDER = norm(v(.75f,-.60f,.30f)); LFILL = norm(v(-.4f,-.7f,.5f));
    { float x = 0; for (int i = 0; i < 11; i++) { LGX[i] = x; x += GL[WORD[i]].w*LG_W + LG_GAP; if (WORD[i] == 6 || WORD[i] == 4 || WORD[i]==7) x -= 1.0f; }
      float tot = x - LG_GAP, off = 160 - tot*.5f; for (int i = 0; i < 11; i++) LGX[i] += off; fprintf(stderr, "logo %.1f..%.1f\n", LGX[0]-LG_R, LGX[0]+tot+LG_R); }
    unsigned char *im = malloc(W*H*3); V *pic = malloc(W*H*sizeof(V)); float *dep = malloc(W*H*sizeof(float));
    #pragma omp parallel for schedule(dynamic, 4)
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        V c = v(0,0,0); float zmax = -1e9f;
        for (int j = 0; j < A; j++) for (int i = 0; i < A; i++) { float z; V p = pixel((x+(i+.5f)/A)*320/W, (y+(j+.5f)/A)*200/H, L, &z); zmax = fmaxf(zmax, z);
            c = add(c, v(sat(p.x), sat(p.y), sat(p.z))); }
        pic[y*W+x] = mul(c, 1.f/(A*A)); dep[y*W+x] = zmax; }
    /* Dark halo behind nearer edges ("unsharp masking the depth buffer", Luft et al. 2006): parts of the
     * same green come apart, and the dragon gets a black contour against the fire - for the C64's cells. */
    int rad = 5*W/320;
    #pragma omp parallel for schedule(dynamic, 8)
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        float z = dep[y*W+x], s = 0, n = 0; V c = pic[y*W+x];
        if (z < 1e5f) { for (int j = -rad; j <= rad; j += 2) for (int i = -rad; i <= rad; i += 2) {
                if (i*i+j*j > rad*rad || y+j < 0 || y+j >= H || x+i < 0 || x+i >= W) continue;
                float o = dep[(y+j)*W+x+i], w = expf(-2.2f*(i*i+j*j)/(float)(rad*rad)); n += w; if (o < 1e5f) s += w*sat((o-z-4)/9); }
            c = mul(c, 1 - .93f*smooth(.10f, .46f, s/n)); }
        unsigned char *q = im + (y*W+x)*3; q[0] = enc(c.x); q[1] = enc(c.y); q[2] = enc(c.z); }
    FILE *f = fopen(out, "wb"); fprintf(f, "P6\n%d %d\n255\n", W, H); fwrite(im, 3, W*H, f); fclose(f); return 0; }
