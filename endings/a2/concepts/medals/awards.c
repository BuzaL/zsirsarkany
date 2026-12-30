/* awards.c - five ideas for the three awards of ending A2 in three dimensions: things, dragon heads, trophies, portraits. The dragon, the noise and the
 * light are those of the opening picture (gfx/title/title3d.c, as ../render.py and ../../art/draw.py prepare it; draw.py includes it here).
 *   awards OUT.ppm CONCEPT KIND [SCALE] [AA]      one award, 104 x 48 dots of the C64 times SCALE; kind 0 rocks smashed, 1 falls survived, 2 grease eaten
 */
#define scene_dragon dragon
#include TITLE
enum { O_ROCK = 20, O_HOT, O_GREASE, O_ENAMEL, O_RIM, O_HEART, O_PLASTER, O_PAD, O_GOLD, O_FLAME, O_STEEL, O_WOOD, O_LINE };
static int CONCEPT, KIND; static __thread int RED;
static Rock ROCKY = {0, 0, 40, 19, .92f, {.27f, .26f, .25f}};
static inline V rotz(V p, float a) { float c = cosf(a), s = sinf(a); return v(p.x*c+p.y*s, -p.x*s+p.y*c, p.z); }
static inline V roty(V p, float a) { float c = cosf(a), s = sinf(a); return v(p.x*c+p.z*s, p.y, -p.x*s+p.z*c); }
static inline V rotx(V p, float a) { float c = cosf(a), s = sinf(a); return v(p.x, p.y*c+p.z*s, -p.y*s+p.z*c); }
static float rock(V p, V c, float r, int seed) { Rock R = ROCKY; R.seed = seed; V q = mul(sub(p, c), 1/r); float l = len(q); return l > 1.6f ? (l-1.4f)*r : rockd(&R, q, 1)*r; }
/* a rock that breaks: the halves turn away from each other, inside it glows */
static void broken(Hit *h, V p, V c, float r, int seed, float gap, float turn, float open) {
    for (int s = -1; s <= 1; s += 2) { V q = rotz(sub(p, add(c, v(s*gap, -.10f*r*(s > 0), 0))), s*-turn); q = roty(q, -s*open); float jag = r*(.13f*(fabsf(fmodf(q.y/r*2.6f+9.3f, 2)-1)*2-1) + .06f*noise(v(q.y/r*7, q.z/r*7, 3)));
        float a = rock(q, v(0,0,0), r, seed), b = -(s*(q.x-jag))*.75f; if (b > a) put(h, b, O_HOT); else put(h, a, O_ROCK); } }
static float heart2(float x, float y) {               /* exact distance to a heart, tip at 0, 0 (Inigo Quilez) */
    x = fabsf(x); if (y+x > 1) return hypotf(x-.25f, y-.75f) - .35355f; float a = x*x+(y-1)*(y-1), m = .5f*fmaxf(x+y, 0), b = (x-m)*(x-m)+(y-m)*(y-m); return sqrtf(fminf(a, b))*(x > y ? 1 : -1); }
static float heart(V p, float s) { float d = heart2(p.x/s, p.y/s+.58f)*s, r = .30f*s; float o = fmaxf(d+r, 0); return (hypotf(o, p.z) - r)*.8f; }
static void plaster(Hit *h, V p, float body, V c, float turn, float l, float w) {   /* a strip that lies on "body" */
    V q = rotz(sub(p, c), turn); float x = fabsf(q.x), y = fabsf(q.y), e = hypotf(fmaxf(x-l+w, 0), y) - w; if (x < l-w) e = y-w; float d = smax(e, body-.055f, .03f); if (p.z < c.z-.6f) return;
    if (fmaxf(e-.06f, body-.03f) < h->d+.002f && e > 0) put(h, h->d-.0015f, O_LINE); if (d < h->d+.02f) put(h, d*.8f, x < w*.85f ? O_PAD : O_PLASTER); }
static float ring(V p, float R, float r) { float a = hypotf(p.x, p.z)-R; return hypotf(a, p.y)-r; }     /* around y */
static void tub(Hit *h, V p, float s, int up) {        /* the tub for the grease: white enamel, blue rim, two handles. Its middle is 0 */
    V q = mul(p, 1/s); if (!up) q.y = -q.y; float r = hypotf(q.x, q.z), R = .80f + .09f*q.y, w = fmaxf(r-R, fabsf(q.y)-.72f); float in = fmaxf(r-R+.07f, -(q.y+.60f)); w = fmaxf(w, -in);
    put(h, w*.9f*s, O_ENAMEL); put(h, ring(sub(q, v(0,.72f,0)), .865f, .075f)*s, O_RIM); put(h, ring(sub(q, v(0,-.70f,0)), .74f, .06f)*s, O_RIM);
    for (int i = -1; i <= 1; i += 2) { V a = sub(q, v(i*.93f, .30f, .10f)); float k = hypotf(a.x, a.y*.9f)-.23f; put(h, (hypotf(k, a.z)-.06f)*s, O_RIM); } }
static float drip(V p, float x, float z, float top, float l, float r) { return smin(cone(p, v(x,top,z), v(x,top-l,z), r*.75f, r*.55f), len(sub(p, v(x,top-l,z)))-r, .08f); }
static float drop(V p, V c, float r) { V q = sub(p, c); return smin(len(q)-r, cone(q, v(0,0,0), v(0,2.1f*r,0), r*.86f, .01f), .1f*r); }
/* the head alone, with other faces: open: how far the mouth is open, shut: lids (left, right as we see them), gap: a tooth is missing */
static float OPEN = 0, LID[2] = {0, 0}, EARS = 1, CHEEK = 1; static int GAP = -99;
static Hit head(V w) {
    Hit h = {1e9f, 0, 0, 0}; V q = into(&F_head, w); float hd = len(sub(q, v(.2f,0,0))); if (hd > 2.4f) { h.d = hd-2.0f; return h; }
    float az = fabsf(q.z); V m = v(q.x, q.y, az); V j = sub(q, v(-.25f,-.35f,0)); j = add(rotz(j, OPEN*-.9f), v(-.25f,-.35f,0)); V jm = v(j.x, j.y, fabsf(j.z));
    float k = ell(q, v(0,.08f,0), v(.76f,.68f,.74f)); k = smin(k, ell(q, v(.52f,-.16f,0), v(.68f,.46f,.64f)), .25f); k = smin(k, ell(jm, v(.18f,-.30f-.05f*(CHEEK-1),.42f*CHEEK), v(.44f*CHEEK,.38f*CHEEK,.36f*CHEEK)), .2f);
    k = smin(k, ell(j, v(.44f,-.52f,0), v(.68f,.42f,.62f)), OPEN > 0 ? .06f : .15f); k = smin(k, len(sub(m, v(1.00f,.13f,.20f))) - .125f, .14f); k = smax(k, -(len(sub(m, v(1.13f,.17f,.235f))) - .065f), .05f);
    V eq = sub(m, EYE_C); float ball = len(eq)-.39f, lid = len(eq)-.44f; float side = q.z*FLIP > 0 ? LID[0] : LID[1]; V cut = norm(v(.55f,-.80f,.12f)); lid = smax(lid, dot(eq, cut)+.02f-side, .04f); k = smin(k, lid, .10f);
    int mk = M_SKIN; float ins, bump; int tooth;
    if (OPEN > 0) {                                    /* a wide mouth: a wedge between snout and jaw, with pointed teeth of their own */
        float a = atan2f(q.z, q.x), y0 = -.24f; float up = q.y-y0-.05f*cosf(a*3), lo = -(j.y+.42f); float cav = smax(fmaxf(up, lo), ell(q, v(.80f,-.50f,0), v(.98f,.72f,.86f)), .05f); k = smax(k, -cav, .05f); if (-cav > k-.03f && k > -.2f && cav < .02f) mk = M_MOUTH;
        for (int i = -3; i <= 3; i++) { if (i == GAP) continue; float t = i*.33f; V d = v(cosf(t), 0, sinf(t)); float R = .66f+.40f*powf(cosf(t), 1.5f)*1.0f; V r0 = v(.10f+R*d.x*.93f, y0+.05f, R*d.z*.72f), r1 = add(r0, v(.02f,-.30f,0)); put(&h, cone(q, r0, r1, .105f, .02f), M_TOOTH);
            V s0 = v(.12f+R*d.x*.86f, -.44f, R*d.z*.66f), s1 = add(s0, v(0,.24f,0)); put(&h, cone(j, s0, s1, .095f, .02f), M_TOOTH); }
    } else { mouth(q, &ins, &tooth, &bump); if (k < .3f) { float lip = .05f*expf(-(ins+.05f)*(ins+.05f)/.0022f); if (q.x > -.1f) { k -= lip; k += .10f*smooth(0,.035f,ins); if (ins > .012f) { float ta = atan2f(q.z, q.x-.02f)/.27f; if (tooth && (int)floorf(ta) == GAP) tooth = 0, bump = -.02f; mk = tooth ? M_TOOTH : M_MOUTH; k -= bump*1.1f; } } } }
    k *= .8f; if (k < h.d) { h.d = k; h.m = mk; } 
    if (EARS) { float e = bez(m, v(-.18f,.52f,.36f), v(-.18f,1.02f,.50f), v(-.42f,1.36f,.62f), .21f, .03f, .9f), t = sat((m.y-.55f)/.75f); if (e < h.d+.1f) { float jd = smin(h.d, e, .10f); if (e < h.d) h.m = t > .42f ? M_BONE : M_SKIN; h.d = jd; } }
    put(&h, ball, M_EYE); h.u = 1; return h; }

static Hit world(V p) {
    Hit h = {1e9f, 0, 0, 0};
    if (CONCEPT == 1 && KIND == 0) {                   /* a boulder flies apart */
        broken(&h, p, v(0,0,0), .98f, 19, .58f, .16f, .45f);
        static const float S[9][4] = {{-1.75f,.55f,.2f,.17f},{1.72f,.62f,.2f,.20f},{-1.55f,-.62f,.3f,.13f},{1.62f,-.55f,.1f,.15f},{.10f,.98f,.5f,.13f},{-.55f,.98f,.1f,.09f},{.62f,1.02f,.1f,.10f},{-2.15f,.05f,0,.10f},{2.15f,.08f,0,.11f}};
        for (int i = 0; i < 9; i++) put(&h, rock(p, v(S[i][0],S[i][1],S[i][2]), S[i][3], 11+i*12), O_ROCK); }
    if (CONCEPT == 1 && KIND == 1) { V q = rotz(roty(p, -.18f), .06f); float b = heart(q, 1.62f); put(&h, b, O_HEART); plaster(&h, q, b, v(-.05f,.10f,.4f), -.55f, .72f, .17f); plaster(&h, q, b, v(-.05f,.10f,.4f), 1.02f, .72f, .17f); }
    if (CONCEPT == 1 && KIND == 2) { V q = rotx(sub(p, v(0,-.20f,0)), .34f); tub(&h, q, .98f, 1);
        float g = ell(q, v(0,.70f,0), v(.84f,.46f,.84f)); g = smin(g, ell(q, v(.12f,.98f,.1f), v(.36f,.34f,.36f)), .3f); g = smin(g, drip(q, -.42f,.84f,.74f,.98f,.19f), .16f); g = smin(g, drip(q, -.02f,.92f,.74f,.46f,.16f), .16f); g = smin(g, drip(q, .50f,.76f,.74f,.26f,.15f), .16f); put(&h, g*.8f, O_GREASE);
        put(&h, drop(p, v(1.55f,-.62f,.2f), .22f), O_GREASE); put(&h, drop(p, v(-1.55f,-.35f,.2f), .16f), O_GREASE); }
    if (CONCEPT == 2) { h = head(p); V q = into(&F_head, p);
        if (KIND == 0) { V c = outof(&F_head, v(1.02f,-.55f,.10f)); Hit r = {1e9f,0,0,0}; broken(&r, rotz(p, .10f), rotz(add(c, v(.12f,0,.10f)), .10f), .62f, 23, .15f, .22f, .10f); put(&r, ell(p, add(c, v(.12f,0,-.05f)), v(.16f,.50f,.20f)), O_HOT); if (r.d < h.d) h = r;
            static const float S[7][4] = {{1.22f,1.05f,1.0f,.12f},{1.62f,.45f,1.0f,.17f},{1.95f,-.25f,.8f,.13f},{1.75f,-1.05f,1.0f,.16f},{.35f,-1.42f,1.4f,.13f},{2.25f,.62f,.8f,.09f},{2.3f,-.85f,.8f,.10f}}; for (int i = 0; i < 7; i++) { float d = rock(p, v(S[i][0],S[i][1]-.1f,S[i][2]), S[i][3], 5+i*9); if (d < h.d) { h.d = d; h.m = O_ROCK; } } }
        if (KIND == 2) { V up = sub(p, outof(&F_head, v(-.02f,1.24f,.0f))); V t = rotx(rotz(up, -.20f), -.16f); Hit r = {1e9f,0,0,0}; tub(&r, t, .78f, 0); if (r.d < h.d) h = r;
            float g = ring(sub(t, v(0,-.56f,0)), .66f, .11f); static const float D[5][3] = {{-.62f,.38f,.80f},{-.28f,.68f,.22f},{.10f,.74f,.50f},{.40f,.62f,.20f},{.66f,.32f,.62f}}; for (int i = 0; i < 5; i++) g = smin(g, drip(t, D[i][0], D[i][1], -.52f, D[i][2], .105f), .12f); put(&h, g*.8f, O_GREASE);
            V j = sub(q, v(1.05f,-.60f,.18f)); float k = smin(ell(j, v(0,0,0), v(.16f,.10f,.42f)), drip(j, .02f, .22f, 0, .36f, .10f), .12f); k = smin(k, drip(j, .04f, -.12f, 0, .20f, .09f), .12f); put(&h, k*.8f, O_GREASE); put(&h, drop(p, v(.95f,-1.28f,1.2f), .12f), O_GREASE); } }
    if (CONCEPT == 5 && KIND == 1) h = dragon(p);      /* beside the numbers: a dragon that rises again, a drop */
    if (CONCEPT == 5 && KIND == 2) put(&h, drop(p, v(0,0,0), 1), O_GREASE);
    if (CONCEPT == 4 || CONCEPT == 6) { h = dragon(p); h.d *= .9f; if (CONCEPT == 4) { if (h.m) h.m = O_GOLD; float g = rock(p, v(.1f,-2.45f,0), 1.55f, 57); g = fmaxf(g, p.y+1.52f); put(&h, g*.8f, O_ROCK); }
        if (KIND == 0) { V a = v(1.75f,-.25f,1.1f), b = CONCEPT == 6 ? v(3.35f,.62f,1.1f) : v(2.75f,1.35f,1.1f); put(&h, cone(p, a, b, .12f, .12f), O_WOOD); V q = sub(p, b); V t = norm(sub(b, a)); float y = dot(q, t), x = dot(q, v(t.y,-t.x,0)); V e = v(fmaxf(fabsf(x)-(CONCEPT == 6 ? .85f : .72f),0), fmaxf(fabsf(y)-.40f,0), fmaxf(fabsf(q.z)-.35f,0)); put(&h, len(e)-.08f, O_STEEL); if (CONCEPT == 4) broken(&h, p, v(3.0f,-1.35f,.6f), .62f, 23, .16f, .2f, .4f); else { broken(&h, p, v(3.45f,-1.05f,.6f), .95f, 23, .50f, .25f, .30f); static const float S[4][3] = {{2.5f,.30f,.17f},{4.6f,.35f,.20f},{3.4f,.42f,.15f},{4.95f,-.6f,.13f}}; for (int i = 0; i < 4; i++) put(&h, rock(p, v(S[i][0],S[i][1],.6f), S[i][2], 5+9*i), O_ROCK); } }
        if (KIND == 1) { for (int i = 0; i < 13; i++) { float x = -3.0f+.50f*i, t = (.55f+.75f*hash3(i,3,1))*(1.25f-.12f*fabsf(i-6)), zz = (i & 1) ? 1.7f : -1.6f; if (zz > 0) t *= .55f; put(&h, bez(p, v(x,-2.0f,zz), v(x+.42f,-1.7f+t*.9f,zz), v(x-.12f,-1.9f+t*2.6f,zz), .42f, .02f, .8f)*.75f, O_FLAME); } }
        if (KIND == 2) { V t = rotz(sub(p, v(2.25f,-.55f,.75f)), .0f); t = mul(t, 1/(CONCEPT == 6 ? 1.3f : 1.1f)); tub(&h, t, .98f, 1); float g = ell(t, v(0,.68f,0), v(.80f,.42f,.80f)); g = smin(g, drip(t, .2f,.92f,.7f,.7f,.15f), .14f); g = smin(g, drip(t, -.45f,.80f,.7f,.4f,.13f), .14f); put(&h, g*.8f, O_GREASE); } }
    return h; }
static V gold(V n, V rd, V p, float bright) {
    V k = norm(v(-.45f,.78f,.45f)), r = sub(rd, mul(n, 2*dot(n, rd))); float d = sat(dot(n, k)*.70f+.30f), s = powf(sat(dot(r, k)), 22), f = powf(1-sat(-dot(n, rd)), 3); (void)p;
    V c = mixv(v(.20f,.055f,.004f), v(1.0f,.72f,.06f), smooth(.10f,.70f,d)); return mul(add(add(c, mul(v(1,1,.8f), 1.3f*s)), mul(v(.6f,.22f,.02f), .4f*f)), bright); }
static V dull(V alb, V n, V rd, V p, float shine) {      /* paint under the same lamps */
    float sk = shadow(add(p, mul(n, .02f)), LKEY, 5), ao = occl(p, n), d = sat((dot(n, LKEY)+.15f)/1.15f); V L = mul(v(1,.98f,.93f), 1.25f*d*sk); L = add(L, mul(v(1,.5f,.14f), .55f*sat(dot(n, LUNDER)))); L = add(L, mul(v(.20f,.22f,.28f), ao));
    V r = sub(rd, mul(n, 2*dot(n, rd))); return add(mulv(alb, L), mul(v(1,1,.95f), shine*powf(sat(dot(r, LKEY)), 40)*sk)); }
static V paint(V p, V rd, Hit h) {
    if (h.m < O_ROCK) { V c = shade(p, rd, h); if (RED) { float k = sat((c.y-fmaxf(c.x, c.z)*.98f)/(c.y+1e-4f)); c = mixv(c, v(c.y*1.55f+.02f, c.x+.30f*(c.y-c.x), c.z+.34f*(c.y-c.z)), smooth(.02f,.22f,k)); }
        if (CONCEPT == 2 && KIND == 1) {      /* singed: soot, and a ring around one eye */
            V q = into(&F_head, p); if (h.m == M_SKIN || h.m == M_BONE) { float n = fbm(add(mul(q, 2.6f), v(4,1,7)), 4); float s = smooth(.22f,.34f, n + .25f*sat(q.y-.7f) + .10f*sat(-q.x)); if (h.m == M_BONE) s = smooth(.75f,1.05f,q.y); c = mul(c, 1-.90f*s); V e = sub(v(q.x,q.y,fabsf(q.z)), EYE_C); if (q.z*FLIP > 0) { float r = len(e); if (h.m == M_SKIN) c = mixv(c, v(.36f,.07f,.50f), .85f*smooth(.62f,.50f,r)); if (h.m == M_SKIN && r < .5f && fabsf(q.y-.42f-.35f*(q.z-.36f)*(q.z-.36f)) < .045f) c = v(0,0,0); } } }
        return c; }
    V n = normal(p, .005f); float ao = occl(p, n);
    switch (h.m) {
    case O_ROCK: { float ma = 1+.5f*fbm(mul(p, 3), 3); V c = dull(mul(CONCEPT == 2 || CONCEPT == 6 ? v(.56f,.27f,.07f) : v(.46f,.44f,.43f), ma), n, rd, p, .05f); if (CONCEPT == 1) c = add(c, mul(v(1,.40f,.06f), .55f*sat(dot(n, norm(v(p.x > 0 ? -1 : 1, 0, .1f))))*expf(-fabsf(p.x)*1.1f))); return c; }
    case O_HOT: { V c = CONCEPT == 1 ? v(0,0,0) : v(1.02f,-.44f,0); (void)c; float g = CONCEPT == 1 ? 1-fabsf(p.y)*.6f : .72f; return ramp(.34f + .30f*g + .42f*fbm(mul(p, 3), 3)); }
    case O_GREASE: return mixv(mul(gold(n, rd, p, 1.05f), .7f+.3f*ao), v(.95f,.75f,.08f), .35f);
    case O_ENAMEL: return dull(v(1.25f,1.25f,1.22f), n, rd, p, .9f);
    case O_RIM: return dull(v(.10f,.16f,.80f), n, rd, p, .8f);
    case O_HEART: { V c = dull(v(.95f,.045f,.05f), n, rd, p, 1.3f); return add(c, mul(v(.5f,.10f,.10f), powf(1-sat(-dot(n, rd)), 2))); }
    case O_PLASTER: return dull(v(1.0f,.72f,.42f), n, rd, p, .1f);
    case O_PAD: return dull(v(1.15f,1.10f,1.0f), n, rd, p, .1f);
    case O_GOLD: return mul(gold(n, rd, p, .95f), .35f+.65f*ao);
    case O_FLAME: return ramp(.74f - .26f*(p.y+1.9f) + .25f*fbm(mul(p, 3), 3));
    case O_STEEL: return dull(v(.55f,.62f,.75f), n, rd, p, 1.2f);
    case O_LINE: return v(.03f,0,0);
    case O_WOOD: return dull(v(.50f,.22f,.06f), n, rd, p, .2f); }
    return v(1,0,1); }
static float SCALE, OX, OY;
static V sample(float sx, float sy) {                    /* place in dots, 0,0 is the middle of the award */
    float x = (sx-OX)/SCALE, y = -(sy-OY)/SCALE; V ro = v(x,y,6), rd = v(0,0,-1); float t = 0; V c = v(0,0,0); int hit = 0;
    for (int i = 0; i < 300; i++) { V p = add(ro, mul(rd, t)); Hit h = world(p); if (h.d < .0025f) { c = paint(p, rd, h); hit = 1; break; } t += fmaxf(h.d*.75f, .002f); if (t > 11) break; }
    if (!hit) {
        if ((CONCEPT == 2) && KIND == 1) { float a = 0; for (int i = 0; i < 2; i++) { float x0 = i ? 11 : -14, k = sx-x0-4*sinf(sy*.20f+i*2), u = (-sy-15)/9; if (u > 0) a = fmaxf(a, (1-smooth(.8f, 2.4f+u, fabsf(k)))*sat(1.2f-u*.7f)); } c = mul(v(.30f,.30f,.32f), a); } }
    return tone(c); }
int main(int argc, char **argv) {
    CONCEPT = atoi(argv[2]); KIND = atoi(argv[3]); int S = argc > 4 ? atoi(argv[4]) : 4, A = argc > 5 ? atoi(argv[5]) : 2, W = 104*S, H = 48*S; unsigned char *im = malloc(W*H*3);
    static const float SC[7][3] = {{0},{22,25,21},{20.0f,24.0f,19.5f},{0},{10.4f,9.8f,10.4f},{0,8.6f,8.0f},{9.6f,9.4f,9.8f}}; SCALE = SC[CONCEPT][KIND]; KEYI = CONCEPT == 4 ? 1.6f : 1.7f; UNDER = .55f; DISKI = 1.1f;
    if (CONCEPT == 1) { OY = KIND == 1 ? 1 : KIND == 2 ? 1.5f : 1; }
    if (CONCEPT == 2) { OX = KIND == 0 ? -12 : KIND == 1 ? 0 : -6; OY = KIND == 0 ? 0 : KIND == 1 ? 2 : 8; if (KIND == 0) { OPEN = .60f; LID[0] = LID[1] = .02f; } if (KIND == 1) { GAP = 1; LID[1] = .0f; LID[0] = .75f; } if (KIND == 2) { EARS = 0; CHEEK = 1.16f; LID[0] = LID[1] = .10f; } }
    if (CONCEPT == 5) { OX = KIND == 1 ? 21 : 33; OY = KIND == 1 ? 0 : 8; }
    if (CONCEPT == 4 || CONCEPT == 6) { OX = KIND == 1 ? 0 : CONCEPT == 6 ? -12 : -8; OY = CONCEPT == 6 ? KIND == 1 ? 0 : -3 : KIND == 1 ? 1 : 0; }
    #pragma omp parallel for schedule(dynamic, 2)
    for (int j = 0; j < H; j++) { RED = (CONCEPT == 2 || CONCEPT == 6) && KIND == 1; LKEY = norm(v(-.38f,.72f,.60f)); LDISK = norm(v(.80f,-.45f,-.10f)); LDISK2 = norm(v(-.80f,-.45f,-.15f)); LFILL = norm(v(-.4f,-.7f,.5f)); LUNDER = norm(v(.15f,-.90f,.35f)); FLIP = 1;
        F_body = frame(v(0,0,0), CONCEPT >= 4 ? .35f : .80f, KIND == 1 && CONCEPT == 4 ? .30f : KIND == 1 && CONCEPT >= 5 ? .55f : .05f, -.10f); F_head = CONCEPT >= 4 ? child(&F_body, frame(v(1.18f,1.00f,.10f), .42f, -.10f, .10f)) : frame(v(0,0,0), KIND == 0 ? .52f : KIND == 1 ? 1.22f : .78f, KIND == 0 ? .02f : KIND == 1 ? .06f : -.04f, KIND == 2 ? .10f : .0f);
        if (CONCEPT >= 4) { Frame a = {{-.86f,.10f,.42f},{.0f,1,.10f},{0,0,1},{-.18f,.72f,.55f}}, b = {{-.80f,.10f,-.35f},{.25f,1,-.30f},{0,0,1},{.10f,.80f,-.50f}}; Frame *f[2] = {&a,&b}; for (int i = 0; i < 2; i++) { f[i]->x = norm(f[i]->x); f[i]->y = norm(sub(f[i]->y, mul(f[i]->x, dot(f[i]->x, f[i]->y)))); f[i]->z = cross(f[i]->x, f[i]->y); F_wing[i] = child(&F_body, *f[i]); } } else F_body = F_head;
        for (int i = 0; i < W; i++) { V c = v(0,0,0); for (int a = 0; a < A; a++) for (int b = 0; b < A; b++) { V q = sample((i+(a+.5f)/A)/S-52, (j+(b+.5f)/A)/S-24); c = add(c, v(sat(q.x), sat(q.y), sat(q.z))); }
            unsigned char *o = im+(j*W+i)*3; c = mul(c, 1.f/(A*A)); o[0] = enc(c.x); o[1] = enc(c.y); o[2] = enc(c.z); } }
    FILE *f = fopen(argv[1], "wb"); fprintf(f, "P6\n%d %d\n255\n", W, H); fwrite(im, 3, W*H, f); fclose(f); return 0; }
