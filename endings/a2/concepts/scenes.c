/* scenes.c - three pictures of a homecoming for ending A2, in the style of the opening picture. The dragon, the rocks and the
 * noise are those of gfx/title/title3d.c (pictures.py includes it with its settings made variable per thread).
 *   scenes OUT.ppm SCENE [WIDTH] [AA]     scene: cave, mouth, camp, orbit */
#include TITLE
#define W0 320
typedef struct { float x, y, z, s, yaw, pitch, roll, hyaw, hs; int red; Frame b, h, w[2]; } Dragon;   /* place and size in dots of the C64 */
static Dragon D[8]; static int ND;
typedef struct { V p, c; float r; } Lamp;             /* a glowing thing: place, colour, how far it shines */
static Lamp LAMP[4]; static int NL; static float KEY = 1, FILL = 1; static int SCENE;
static void pose(Dragon *d) {
    F_body = frame(v(0,0,0), d->yaw, d->pitch, d->roll);
    F_head = child(&F_body, frame(v(1.18f,1.00f,.10f), d->hyaw, -.10f, .10f));
    if (d->hs != 1) { F_head.x = mul(F_head.x, 1/d->hs); F_head.y = mul(F_head.y, 1/d->hs); F_head.z = mul(F_head.z, 1/d->hs); F_head.o = add(F_head.o, mul(F_body.y, .30f*(d->hs-1))); }
    Frame a = {{-.86f,.10f,.42f},{.0f,1,.10f},{0,0,1},{-.18f,.72f,.55f}}, b = {{-.80f,.10f,-.35f},{.25f,1,-.30f},{0,0,1},{.10f,.80f,-.50f}}; Frame *f[2] = {&a, &b};
    for (int i = 0; i < 2; i++) { f[i]->x = norm(f[i]->x); f[i]->y = norm(sub(f[i]->y, mul(f[i]->x, dot(f[i]->x, f[i]->y)))); f[i]->z = cross(f[i]->x, f[i]->y); F_wing[i] = child(&F_body, *f[i]); }
    d->b = F_body; d->h = F_head; d->w[0] = F_wing[0]; d->w[1] = F_wing[1]; }
static void put_dragon(float x, float y, float z, float s, float yaw, float pitch, float roll, float hyaw, float hs, int red) { Dragon d = {x,y,z,s,yaw,pitch,roll,hyaw,hs,red}; pose(&d); D[ND++] = d; }
static V glowlight(V p, V n, float rim) {             /* light of the lamps on something dull */
    V L = v(0,0,0); for (int i = 0; i < NL; i++) { V d = sub(LAMP[i].p, p); float l = len(d); L = add(L, mul(LAMP[i].c, sat((dot(n, mul(d, 1/l))+rim)/(1+rim))*LAMP[i].r*LAMP[i].r/(l*l+LAMP[i].r*LAMP[i].r))); }
    return L; }
/* ---- grey rock and golden grease ---- */
static float relief(V p, float s) { return fbm(mul(p, 1/s), 5); }
static V rockcolour(V p, V n) {
    float m = 1 + .5f*fbm(mul(p, .06f), 3); V L = mul(v(1,.98f,.95f), 1.9f*KEY*sat(dot(n, norm(v(-.70f,.66f,.40f))))); L = add(L, glowlight(p, n, .10f)); L = add(L, mul(v(.13f,.135f,.15f), FILL));
    return mul(mulv(v(.24f,.23f,.22f), L), m); }
static V goldcolour(V p, V n, V rd) {
    V k = norm(v(-.45f,.78f,.45f)), r = sub(rd, mul(n, 2*dot(n, rd))); float d = sat(dot(n, k)*.75f+.25f), s = powf(sat(dot(r, k)), 24), f = powf(1-sat(-dot(n, rd)), 3);
    V c = mixv(v(.16f,.045f,.004f), v(.98f,.62f,.05f), smooth(.12f,.80f,d)); (void)p; return add(add(c, mul(v(1,1,.8f), 1.1f*s)), mul(v(.6f,.22f,.02f), .5f*f)); }
/* ---- scenes as distances: material 1 rock, 2 grease ---- */
static V HEAP[24]; static float HR[24][2]; static int NH;
static float mouthd(V p) { return ell(p, v(28,-6,58), v(37,27,60)) - 6*relief(p, 14); }
static Hit world(V p) {
    Hit h = {1e9f, 0, 0, 0};
    if (SCENE == 0) {          /* the cave: a hollow in the rock, open to space at the upper left; a heap of grease */
        V q = v((p.x-160)/170, (p.y+104)/104, (p.z+40)/120); float r = len(q), d = (1-r)*92; d -= 15*relief(add(p, v(0,0,300)), 46); 
        if (p.z < 20) { float hole = hypotf(p.x-46, p.y+100) - 31 - 9*relief(v(p.x,p.y,40), 17) + sat((p.z+90)/60)*30; d = smax(d, -hole, 10); }
        d = smax(d, p.z + 14 + 4*relief(p, 12), 16);                   /* cut open towards us */
        for (int i = 0; i < 9; i++) { static const float S[9][4] = {{16,40,-30,9},{44,30,20,6},{104,22,-60,7},{205,26,-60,8},{236,46,-30,7},{268,38,10,9},{296,62,20,8},{306,30,30,10},{128,14,-40,5}};
            V a = v(S[i][0], 6, S[i][2]), b = v(S[i][0]+3, -34-S[i][1], S[i][2]); d = smin(d, cone(p, a, b, S[i][3]*1.5f, 1.2f) - 1.6f*relief(p, 9), 9); }
        put(&h, d*.55f, 1);
        float g = p.y + 190 + 2.2f*sinf(p.x*.11f+p.z*.07f) + 1.6f*sinf(p.x*.05f-p.z*.12f);
        for (int i = 0; i < NH; i++) g = smin(g, ell(p, HEAP[i], v(HR[i][0], HR[i][1], HR[i][0]*.8f)), 14);
        put(&h, g*.7f, 2); }
    if (SCENE == 1) {          /* the asteroid from outside, its mouth glows */
        static const Rock R = {0,0,92,19,.86f,{.21f,.20f,.19f}}; V q = v(p.x-186, p.y+112, p.z); float c = cosf(.5f), n = sinf(.5f); V l = v(q.x*c+q.z*n, q.y, -q.x*n+q.z*c); float d = rockd(&R, mul(l, 1/92.f), 1)*92; float m = mouthd(q); if (m < 12) d = smax(d, -m, 6); put(&h, d*.8f, m < 3 ? 3 : 1); }
    if (SCENE == 2) {          /* the camp: flat rocks around the fire */
        static const float R[5][5] = {{64,-196,-6,92,34},{262,-198,-10,96,34},{160,-216,26,74,30},{18,-150,-60,22,20},{306,-150,-64,24,20}};
        for (int i = 0; i < 5; i++) { V q = v((p.x-R[i][0])/R[i][3], (p.y-R[i][1])/R[i][4], (p.z-R[i][2])/60); float r = len(q), d = (r-1)*R[i][4]; V n = mul(q, 1/(r+1e-6f));
            for (int k = 0; k < 22; k++) { float z = 1-2*(k+.5f)/22, a = k*2.39996f + i*3; float t = sqrtf(1-z*z); V c = v(t*cosf(a), t*sinf(a), z); float cr = .10f+.26f*powf(hash3(k,i,7),2), x = len(sub(n, c))/cr; if (x < 1.6f) d -= cr*20*(x < 1 ? -.34f*(1-x*x)+.10f : .10f*expf(-(x-1)*(x-1)*16)); }
            d -= 7*relief(add(p, v(i*70,0,0)), 26); put(&h, d*.55f, 1); } }
    return h; }
static V wnormal(V p) { V n = v(0,0,0); static const V k[4] = {{1,-1,-1},{-1,-1,1},{-1,1,-1},{1,1,1}}; for (int i = 0; i < 4; i++) n = add(n, mul(k[i], world(add(p, mul(k[i], .35f))).d)); return norm(n); }
static float wdark(V p, V n) { float o = 0, s = 1; for (int i = 1; i <= 5; i++) { float t = 3.f*i; o += (t - world(add(p, mul(n, t))).d/.6f)*s/18; s *= .7f; } return sat(1-1.1f*o); }
/* ---- things that shine ---- */
static int COLD;
static V fire(float x, float y) {                      /* a small star of burning grease */
    float dx = x-160, dy = y-(COLD ? 128 : 112), r = hypotf(dx, dy), a = atan2f(dy, dx), R = COLD ? 11 : 25;
    if (COLD) { if (r < R) { float z = sqrtf(1-r*r/(R*R)); return ramp(.20f + .16f*z + .30f*fbm(v(dx*.3f, dy*.3f, z*3), 4)); } return mul(ramp(.22f), 1.2f*powf(sat(1-(r-R)/26), 2.4f)); }
    V c = v(0,0,0); float n = fbm(v(cosf(a)*2.2f+9, sinf(a)*2.2f, r*.045f), 4), up = .5f-.5f*sinf(a);
    if (r < R) { float z = sqrtf(1-r*r/(R*R)); V q = v(dx/R, dy/R, z); float b = fbm(mul(q, 3.4f), 4); return ramp(.74f + .30f*z + .75f*b); }
    float reach = 7 + 22*up*(.7f+1.6f*n) + 9*n, t = (r-R)/fmaxf(reach, 3); c = ramp(sat(1-t)*.86f); c = add(c, mul(ramp(.33f), 1.1f*powf(sat(1-(r-R)/70), 2.6f)*smooth(55, 84, y))); return c; }
static V blackstars(float x, float y) { V c = v(0,0,0); for (int i = 0; i < 46; i++) { float sx = floorf(hash3(i,3,SCENE+5)*160)*2+1, sy = floorf(hash3(i,8,SCENE+5)*200)+.5f, b = hash3(i,1,2); float dx = fabsf(x-sx), dy = fabsf(y-sy); if (dx < 1 && dy < .5f) return b > .75f ? v(1,1,1) : b > .4f ? v(.42f,.42f,.42f) : v(.06f,.06f,.06f); if (b > .93f && ((dy < .5f && dx < 3) || (dx < 1 && dy < 1.5f))) c = v(.19f,.19f,.19f); } return c; }
static V back(float x, float y) {
    if (SCENE == 0) return hypotf(x-46, y-100) < 60 ? sky(222+(x-46)*2.6f, 106+(y-100)*2.6f) : v(0,0,0);   /* the hole they have left, far away */
    if (SCENE == 2) { V f = fire(x, y); return hypotf(x-160, y-(COLD ? 128 : 112)) < (COLD ? 24 : 58) ? f : add(f, blackstars(x, y)); }
    return blackstars(x, y); }
static V sample(float x, float y, float *depth) {
    float best = -1e9f; V col = back(x, y); *depth = -400;
    if (SCENE < 3) { V ro = v(x, -y, 130), rd = v(0,0,-1); float t = 0; for (int i = 0; i < 260; i++) { V p = add(ro, mul(rd, t)); Hit h = world(p); if (h.d < .05f) { V n = wnormal(p); float ao = wdark(p, n);
                if (h.m == 3) { float g = sat(1.25f - (p.z > 0 ? p.z : 0)/95)*(.75f+.4f*sat(n.y+.3f)) + .25f*relief(p, 9); col = ramp(.18f+.62f*g); } else
                col = h.m == 1 ? mul(rockcolour(p, n), .25f+.75f*ao) : mul(goldcolour(p, n, rd), .45f+.55f*ao); if (h.m == 1 && SCENE == 0) { col = mul(col, smooth(-9, -30, p.z)*(.35f+.65f*smooth(170, 60, -p.z))); } best = p.z; break; } t += fmaxf(h.d, .04f); if (t > 420) break; } }
    for (int i = 0; i < ND; i++) { Dragon *d = &D[i]; float u = (x-d->x)/d->s, w = -(y-d->y)/d->s; if (u*u+w*w > 13) continue;
        F_body = d->b; F_head = d->h; F_wing[0] = d->w[0]; F_wing[1] = d->w[1]; V ro = v(u, w, 5), rd = v(0,0,-1); float t = 0;
        V at = v(d->x, -d->y, d->z), l0 = NL ? sub(LAMP[0].p, at) : v(1,0,0); FLIP = cosf(d->yaw) < 0 ? -1 : 1; LDISK = norm(l0); LDISK2 = norm(NL > 1 ? sub(LAMP[1].p, at) : v(-.80f,-.30f,-.40f));
        for (int k = 0; k < 240; k++) { V p = add(ro, mul(rd, t)); float z = d->z + p.z*d->s; if (z < best) break; Hit h = dragon(p); if (h.d < .0025f) { V c = shade(p, rd, h);
                if (d->red) { float k2 = sat((c.y - fmaxf(c.x, c.z)*.98f)/(c.y+1e-4f)); V r = v(c.y*1.55f+.02f, c.x+.30f*(c.y-c.x), c.z+.34f*(c.y-c.z)); c = mixv(c, r, smooth(.02f, .22f, k2)); }
                col = c; best = z; break; } t += h.d*.8f; if (t > 10) break; } }
    *depth = best > -1e8f ? best : -400;
    if (SCENE == 0) { float dy = y - 9*fbm(v(x*.045f, 3, 7), 3) - 5*fbm(v(x*.16f, 9, 2), 2); if (y < 104 && best < 0) col = mul(col, smooth(64, 84, dy)); col = mul(col, smooth(55, 57, y)); }
    return tone(col); }
int main(int argc, char **argv) {
    const char *name = argv[2]; int W = argc > 3 ? atoi(argv[3]) : 640, A = argc > 4 ? atoi(argv[4]) : 2, H = W*200/320; SCENE = !strcmp(name, "cave") ? 0 : !strcmp(name, "mouth") ? 1 : 2; COLD = !strcmp(name, "cold");
    LKEY = norm(v(-.30f,.78f,.62f)); LUNDER = norm(v(.2f,-.9f,.30f)); LFILL = norm(v(-.4f,-.7f,.5f));
    if (SCENE == 0) { KEY = .10f; FILL = .55f; KEYI = 1.7f; UNDER = 1.1f; DISKI = 1.0f;
        LAMP[NL++] = (Lamp){v(190,-190,40), v(3.4f,1.75f,.30f), 70}; LAMP[NL++] = (Lamp){v(70,-196,20), v(2.6f,1.2f,.20f), 60}; LAMP[NL++] = (Lamp){v(290,-190,20), v(2.2f,1.0f,.16f), 50};
        float B[][5] = {{176,-192,10,70,22},{128,-196,30,44,20},{232,-190,30,46,24},{60,-196,30,46,18},{288,-196,20,42,20},{100,-206,70,40,22},{160,-206,76,38,20},{214,-206,76,34,20},{262,-208,70,34,20},{40,-208,70,34,20},{312,-204,60,30,24},{8,-200,60,26,26}};
        for (int i = 0; i < 12; i++) { HEAP[NH] = v(B[i][0],B[i][1],B[i][2]); HR[NH][0] = B[i][3]; HR[NH++][1] = B[i][4]; }
        put_dragon(156, 126, 20, 25, .58f, .16f, -.16f, .42f, 1, 0); put_dragon(242, 136, 6, 19, 3.14159f-.62f, .16f, -.16f, -.58f, 1, 1);
        put_dragon(76, 160, 60, 9.5f, .50f, .22f, -.1f, .42f, 1.45f, 0); put_dragon(288, 164, 66, 9.f, 3.14159f-.5f, .2f, -.1f, -.36f, 1.45f, 1); put_dragon(200, 176, 110, 8.5f, .9f, .3f, -.1f, .3f, 1.5f, 0); }
    if (SCENE == 1) { KEY = 1.1f; FILL = .8f; }
    if (SCENE == 2 && COLD) { KEY = .42f; FILL = .7f; KEYI = .8f; UNDER = .1f; DISKI = .8f; LAMP[NL++] = (Lamp){v(160,-128,30), v(1.5f,.45f,.06f), 34};
        put_dragon(118, 166, 60, 9.5f, .55f, .10f, -.1f, .42f, 1.45f, 1); put_dragon(202, 167, 60, 9.f, 3.14159f-.5f, .10f, -.1f, -.36f, 1.45f, 0); }
    else if (SCENE == 2) { KEY = .30f; FILL = .8f; KEYI = .75f; UNDER = .4f; DISKI = 3.6f;
        LAMP[NL++] = (Lamp){v(160,-112,30), v(4.6f,2.1f,.36f), 62};
        put_dragon(66, 128, 0, 25, .55f, .18f, -.16f, .42f, 1, 0); put_dragon(256, 130, -4, 24, 3.14159f-.55f, .18f, -.16f, -.58f, 1, 1);
        put_dragon(126, 170, 60, 9.5f, .55f, .26f, -.1f, .42f, 1.45f, 1); put_dragon(196, 171, 60, 9.f, 3.14159f-.5f, .22f, -.1f, -.36f, 1.45f, 0); }
    unsigned char *im = malloc(W*H*3); V *pic = malloc(W*H*sizeof(V)); float *dep = malloc(W*H*sizeof(float));
    #pragma omp parallel for schedule(dynamic, 4)
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { LKEY = norm(v(-.30f,.78f,.62f)); LUNDER = norm(v(.2f,-.9f,.30f)); LFILL = norm(v(-.4f,-.7f,.5f)); V c = v(0,0,0); float zm = -1e9f;
        for (int j = 0; j < A; j++) for (int i = 0; i < A; i++) { float z; V p = sample((x+(i+.5f)/A)*320/W, (y+(j+.5f)/A)*200/H, &z); zm = fmaxf(zm, z); c = add(c, v(sat(p.x), sat(p.y), sat(p.z))); }
        pic[y*W+x] = mul(c, 1.f/(A*A)); dep[y*W+x] = zm; }
    int rad = 4*W/320;
    #pragma omp parallel for schedule(dynamic, 8)
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { float z = dep[y*W+x], s = 0, n = 0; V c = pic[y*W+x];
        for (int j = -rad; j <= rad; j += 2) for (int i = -rad; i <= rad; i += 2) { if (i*i+j*j > rad*rad || y+j < 0 || y+j >= H || x+i < 0 || x+i >= W) continue; float o = dep[(y+j)*W+x+i], w = expf(-2.2f*(i*i+j*j)/(float)(rad*rad)); n += w; s += w*sat((o-z-5)/9); }
        if (!(SCENE == 2 && z < -300)) c = mul(c, 1 - .93f*smooth(.10f, .46f, s/n));
        unsigned char *q = im + (y*W+x)*3; q[0] = enc(c.x); q[1] = enc(c.y); q[2] = enc(c.z); }
    FILE *f = fopen(argv[1], "wb"); fprintf(f, "P6\n%d %d\n255\n", W, H); fwrite(im, 3, W*H, f); fclose(f); return 0; }
