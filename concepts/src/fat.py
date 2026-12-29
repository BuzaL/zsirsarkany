# Makes the swollen dragon of the third ending from the program of the opening picture (run in the project folder):
# writes /tmp/fat.c; compile it with -DFAT=1.f -DGLOW=1.f and so on, then convert with tools/title.js.
s=open('gfx/title/title3d.c').read()
def r(a,b,n=1):
    global s
    assert s.count(a)>=1,a
    s=s.replace(a,b)
r('#define DR_X 97.f','#define DR_X XX'); r('#define DR_Y 133.f','#define DR_Y YY'); r('#define DR_S 30.f','#define DR_S SS')
r('ell(p, v(.22f,-.44f,0), v(1.32f,1.22f,1.34f))','ell(p, v(.22f+.25f*FAT,-.44f-.30f*FAT,0), v(1.32f+.80f*FAT,1.22f+.80f*FAT,1.34f+.75f*FAT))')
# arms ride on the belly
r('''V sh = v(.72f,.02f,1.06f*s), el = s > 0 ? v(1.12f,-.40f,1.42f) : v(1.55f,-.18f,-.95f),
          ha = s > 0 ? v(1.60f,-.32f,1.30f) : v(2.20f,-.30f,-.70f);''',
'''V sh = v(.72f,.02f+.2f*FAT,1.06f*s), el = s > 0 ? v(1.12f+.3f*FAT,-.40f+.45f*FAT,1.42f+.62f*FAT) : v(1.55f+.75f*FAT,-.18f+.45f*FAT,-.95f-.2f*FAT),
          ha = s > 0 ? v(1.60f+.62f*FAT,-.32f+.25f*FAT,1.30f+.50f*FAT) : v(2.20f+.55f*FAT,-.30f+.45f*FAT,-.70f);''')
r('r < 1.80f && fabsf(bp.z) < 1.30f','r < 3.8f && fabsf(bp.z) < 3.f')
r('float lim = .56f','float lim = .56f-.16f*FAT')
r('inr = bp.x > -.75f','inr = bp.x > -.95f')
r('v(.72f,.02f,1.06f), v(1.12f,-.40f,1.42f)','v(.72f,.02f+.2f*FAT,1.06f), v(1.12f+.3f*FAT,-.40f+.45f*FAT,1.42f+.62f*FAT)')
r('v(1.12f,-.40f,1.42f), v(1.8f,-.30f,1.26f)','v(1.12f+.3f*FAT,-.40f+.45f*FAT,1.42f+.62f*FAT), v(1.8f+.6f*FAT,-.30f+.25f*FAT,1.26f+.5f*FAT)')
r('float mid = -0.31f','float mid = MIDY')
r('open = 0.215f*','open = OPEN*'); r('#define MOUTH_A 1.32f','#define MOUTH_A MA')
r('dot(eq, cut) + .02f','dot(eq, cut) + LID')
r('far > 4.6f','far > 6.6f'); r('far - 4.0f','far - 6.0f')
# plain sky
i=s.index('static V sky(float sx, float sy) {'); j=s.index('/* ---- dragon ---')
s=s[:i]+'static V sky(float sx, float sy) { return v(0,0,0); }\n'+s[j:]
# the swallowed ring shines through the belly
r('    /* wet coat */','''    if (m == M_BELLY) { V c1 = norm(sub(bp, v(.22f+.25f*FAT,-.44f-.30f*FAT,0))); V ax = norm(v(.66f,-.22f,.72f)), rt = norm(cross(v(0,1,0),ax)), up2 = cross(ax,rt);
        float qx = dot(c1,rt), qy = dot(c1,up2); float a = qx*cosf(.25f)-qy*sinf(.25f), b = qx*sinf(.25f)+qy*cosf(.25f); float rr = hypotf(a,b), g = expf(-powf((rr-.40f)/.055f,2)) + (fabsf(a) < .78f ? expf(-powf((b+.02f)/.045f,2))*(1-smooth(.5f,.78f,fabsf(a))) : 0);
        g = sat(g)*GLOW; c = mixv(c, a < -.05f ? v(1.0f,.80f,.10f) : v(.80f,.24f,.03f), g); if (rr < .345f && fabsf(b+.02f) > .06f) c = mul(c, 1-.75f*GLOW); }
    /* wet coat */''')
open('/tmp/fat.c','w').write(s)
r('frame(v(1.18f,1.00f,.10f)','frame(v(1.18f+.12f*FAT,1.00f+.34f*FAT,.10f)')
r('cone(bp, v(.72f,.02f,-1.06f), v(1.55f,-.18f,-.95f), .27f, .19f), cone(bp, v(1.55f,-.18f,-.95f), v(2.4f,-.30f,-.65f), .185f, .2f)',
  'cone(bp, v(.72f,.02f+.2f*FAT,-1.06f), v(1.55f+.75f*FAT,-.18f+.45f*FAT,-.95f-.2f*FAT), .27f, .19f), cone(bp, v(1.55f+.75f*FAT,-.18f+.45f*FAT,-.95f-.2f*FAT), v(2.4f+.75f*FAT,-.30f+.5f*FAT,-.65f), .185f, .24f)')
r('if (rr < .345f && fabsf(b+.02f) > .06f) c = mul(c, 1-.75f*GLOW);','{ float in = (1-smooth(.33f,.36f,rr))*smooth(.05f,.075f,fabsf(b+.02f)); c = mixv(c, v(.0f,.0f,.0f), in*GLOW); float hal = smooth(.40f,.44f,rr)*(1-smooth(.50f,.62f,rr)); c = mixv(c, v(.42f,.12f,.012f), .75f*hal*GLOW); }')
r('v(1.0f,.80f,.10f) : v(.80f,.24f,.03f)','v(1.0f,.86f,.14f) : v(.85f,.30f,.04f)')
open('/tmp/fat.c','w').write(s)
# the ring goes over the wet coat, so that no glare lies on the dark
i=s.index('    if (m == M_BELLY) { V c1'); j=s.index('    /* wet coat */')
blk=s[i:j]; s=s[:i]+s[j:]
r('    if (m == M_EYE) { c = mixv(c, v(1.3f,1.3f,1.3f), catchl); }', blk+'    if (m == M_EYE) { c = mixv(c, v(1.3f,1.3f,1.3f), catchl); }')
r('v(.85f,.30f,.04f)','v(.58f,.17f,.012f)')
r('1.02f*powf(1 - powf(fabsf(tf)','TOOTH*1.02f*powf(1 - powf(fabsf(tf)'); r('0.66f*powf(1 - powf(fabsf(tg)','TOOTH*0.66f*powf(1 - powf(fabsf(tg)')
open('/tmp/fat.c','w').write(s)
