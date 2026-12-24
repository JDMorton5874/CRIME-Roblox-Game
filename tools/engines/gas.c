/*
 * gas.c: a combustion engine as a gas flow problem, to get its sound.
 *
 * Every cylinder is a volume with a piston, valves and combustion that is a little different every time. Every pipe of the
 * intake and the exhaust is solved as a one dimensional flow of a compressible gas (Euler equations, finite volumes, MUSCL
 * with HLLC fluxes), so pressure waves run, steepen into shocks, reflect at the ends and meet each other at the junctions
 * the way they do in a real one. The sound outside is what the mouth of the tailpipe pushes into the air: the change of the
 * mass flow over time, plus the hiss of the jet.
 *
 * Usage: gas < parameters > samples (32 bit floats: exhaust left, exhaust right, intake, block), at 44100 per second
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define G 1.35
#define R 287.0
#define P0 101325.0
#define T0 300.0
#define OVER 5
#define SR 44100
#define MAXN 900

typedef struct { int n; double dx, A, D, fric, Tw, heat, soft; float r[MAXN + 8], m[MAXN + 8], e[MAXN + 8], f0[MAXN + 8], f1[MAXN + 8], f2[MAXN + 8]; } Pipe;
typedef struct { double V, M, U; } Vol;
typedef struct { double r, u, p; } St;

static unsigned long long s_[2] = { 0x9E3779B97F4A7C15ULL, 0xD1B54A32D192ED03ULL };
static double rnd(void) { unsigned long long a = s_[0], b = s_[1]; s_[0] = b; a ^= a << 23; s_[1] = a ^ b ^ (a >> 17) ^ (b >> 26); return ((s_[1] + b) >> 11) * (1.0 / 9007199254740992.0); }
static double gauss(void) { double u = rnd(), v = rnd(); if (u < 1e-12) u = 1e-12; return sqrt(-2 * log(u)) * cos(6.283185307 * v); }

static inline St prim(const Pipe *p, int i) { St s; s.r = p->r[i]; s.u = p->m[i] / p->r[i]; s.p = (G - 1) * (p->e[i] - 0.5 * p->m[i] * s.u); if (s.p < 2000) s.p = 2000; return s; }
static inline double cs(St s) { return sqrt(G * s.p / s.r); }

static inline void hllc(St l, St r, double *f) {
	double cl = cs(l), cr = cs(r);
	double sl = fmin(l.u - cl, r.u - cr), sr = fmax(l.u + cl, r.u + cr);
	double el = l.p / (G - 1) + 0.5 * l.r * l.u * l.u, er = r.p / (G - 1) + 0.5 * r.r * r.u * r.u;
	if (sl >= 0) { f[0] = l.r * l.u; f[1] = l.r * l.u * l.u + l.p; f[2] = l.u * (el + l.p); return; }
	if (sr <= 0) { f[0] = r.r * r.u; f[1] = r.r * r.u * r.u + r.p; f[2] = r.u * (er + r.p); return; }
	double sm = (r.p - l.p + l.r * l.u * (sl - l.u) - r.r * r.u * (sr - r.u)) / (l.r * (sl - l.u) - r.r * (sr - r.u));
	if (sm >= 0) {
		double k = l.r * (sl - l.u) / (sl - sm);
		double es = k * (el / l.r + (sm - l.u) * (sm + l.p / (l.r * (sl - l.u))));
		f[0] = l.r * l.u + sl * (k - l.r); f[1] = l.r * l.u * l.u + l.p + sl * (k * sm - l.r * l.u); f[2] = l.u * (el + l.p) + sl * (es - el);
	} else {
		double k = r.r * (sr - r.u) / (sr - sm);
		double es = k * (er / r.r + (sm - r.u) * (sm + r.p / (r.r * (sr - r.u))));
		f[0] = r.r * r.u + sr * (k - r.r); f[1] = r.r * r.u * r.u + r.p + sr * (k * sm - r.r * r.u); f[2] = r.u * (er + r.p) + sr * (es - er);
	}
}

static void pipe_new(Pipe *p, double len, double D, double dx, double T, double Tw) {
	memset(p, 0, sizeof *p);
	p->n = (int)fmax(4, round(len / dx)); if (p->n > MAXN) p->n = MAXN;
	p->dx = len / p->n; p->D = D; p->A = M_PI * D * D / 4; p->fric = 0.022; p->Tw = Tw; p->heat = 1; p->soft = 0;
	for (int i = 0; i < p->n + 4; i++) { p->r[i] = P0 / (R * T); p->m[i] = 0; p->e[i] = P0 / (G - 1); }
}
/* The fluxes between the cells. The two at the ends are set by whatever the pipe is connected to. Without any branches, so
 * the compiler works out eight cells at a time */
static void inner(Pipe *restrict p, double dt) {
	int n = p->n;
	static __thread float q0[MAXN + 8] __attribute__((aligned(64))), q1[MAXN + 8] __attribute__((aligned(64))), q2[MAXN + 8] __attribute__((aligned(64)));
	static __thread float Lr[MAXN + 8] __attribute__((aligned(64))), Lu[MAXN + 8] __attribute__((aligned(64))), Lp[MAXN + 8] __attribute__((aligned(64))), Rr[MAXN + 8] __attribute__((aligned(64))), Ru[MAXN + 8] __attribute__((aligned(64))), Rp[MAXN + 8] __attribute__((aligned(64)));
	const float *restrict r_ = p->r + 2, *restrict m_ = p->m + 2, *restrict e_ = p->e + 2;
	const float g1 = G - 1, g = G, h = (float)(0.5 * dt / p->dx);
#pragma GCC ivdep
	for (int i = 0; i < n; i++) { float ir = 1 / r_[i], u = m_[i] * ir, pr = g1 * (e_[i] - 0.5f * m_[i] * u); q0[i + 1] = r_[i]; q1[i + 1] = u; q2[i + 1] = pr > 2000 ? pr : 2000; }
	q0[0] = q0[1]; q1[0] = q1[1]; q2[0] = q2[1]; q0[n + 1] = q0[n]; q1[n + 1] = q1[n]; q2[n + 1] = q2[n];
#pragma GCC ivdep
	for (int i = 0; i < n; i++) {
		float r = q0[i + 1], u = q1[i + 1], pr = q2[i + 1];
		float a1 = r - q0[i], a2 = q0[i + 2] - r, b1 = u - q1[i], b2 = q1[i + 2] - u, c1 = pr - q2[i], c2 = q2[i + 2] - pr;
		float a = a1 * a2 > 0 ? 2 * a1 * a2 / (a1 + a2 + (a1 > 0 ? 1e-20f : -1e-20f)) : 0, b = b1 * b2 > 0 ? 2 * b1 * b2 / (b1 + b2 + (b1 > 0 ? 1e-20f : -1e-20f)) : 0, c = c1 * c2 > 0 ? 2 * c1 * c2 / (c1 + c2 + (c1 > 0 ? 1e-20f : -1e-20f)) : 0;
		float nr = r - h * (u * a + r * b), nu = u - h * (u * b + c / r), np = pr - h * (u * c + g * pr * b);
		nr = nr > 0.02f ? nr : 0.02f; np = np > 2000 ? np : 2000;
		float x = nr - a / 2, y = np - c / 2; Lr[i] = x > 0.02f ? x : 0.02f; Lu[i] = nu - b / 2; Lp[i] = y > 2000 ? y : 2000;
		x = nr + a / 2; y = np + c / 2; Rr[i] = x > 0.02f ? x : 0.02f; Ru[i] = nu + b / 2; Rp[i] = y > 2000 ? y : 2000;
	}
	float *restrict F0 = p->f0, *restrict F1 = p->f1, *restrict F2 = p->f2;
#pragma GCC ivdep
	for (int i = 1; i < n; i++) {
		float lr = Rr[i - 1], lu = Ru[i - 1], lp = Rp[i - 1], rr = Lr[i], ru = Lu[i], rp = Lp[i];
		float cl = sqrtf(g * lp / lr), cr = sqrtf(g * rp / rr);
		float s1 = lu - cl, s2 = ru - cr, sl = s1 < s2 ? s1 : s2, s3 = lu + cl, s4 = ru + cr, sr = s3 > s4 ? s3 : s4;
		sl = sl < -1e-3f ? sl : -1e-3f; sr = sr > 1e-3f ? sr : 1e-3f; /* flow faster than sound is rare in there, and this is good enough for it */
		float el = lp / g1 + 0.5f * lr * lu * lu, er = rp / g1 + 0.5f * rr * ru * ru;
		float wl = lr * (sl - lu), wr = rr * (sr - ru), sm = (rp - lp + lu * wl - ru * wr) / (wl - wr);
		float kl = wl / (sl - sm), kr = wr / (sr - sm);
		float esl = kl * (el / lr + (sm - lu) * (sm + lp / wl)), esr = kr * (er / rr + (sm - ru) * (sm + rp / wr));
		float A0 = lr * lu + sl * (kl - lr), A1 = lr * lu * lu + lp + sl * (kl * sm - lr * lu), A2 = lu * (el + lp) + sl * (esl - el);
		float B0 = rr * ru + sr * (kr - rr), B1 = rr * ru * ru + rp + sr * (kr * sm - rr * ru), B2 = ru * (er + rp) + sr * (esr - er);
		F0[i] = sm >= 0 ? A0 : B0; F1[i] = sm >= 0 ? A1 : B1; F2[i] = sm >= 0 ? A2 : B2;
	}
}
static void apply(Pipe *restrict p, double dt_) {
	int n = p->n; float dt = dt_, k = dt / p->dx, fr = p->fric / (2 * p->D) * dt, ht = p->heat * p->fric / 2 * 1005 / p->D * dt, Tw = p->Tw, g1 = G - 1;
	float *restrict r = p->r + 2, *restrict m = p->m + 2, *restrict e = p->e + 2; const float *restrict F0 = p->f0, *restrict F1 = p->f1, *restrict F2 = p->f2;
#pragma GCC ivdep
	for (int i = 0; i < n; i++) {
		float nr = r[i] - k * (F0[i + 1] - F0[i]), nm = m[i] - k * (F1[i + 1] - F1[i]), ne = e[i] - k * (F2[i + 1] - F2[i]);
		nr = nr > 0.02f ? nr : 0.02f;
		float u = nm / nr, au = u > 0 ? u : -u, T = g1 * (ne - 0.5f * nm * u) / (nr * (float)R); T = T > 150 ? T : 150;
		/* friction on the wall, and heat that leaves through it */
		m[i] = nm / (1 + fr * au); r[i] = nr; e[i] = ne - ht * nr * (au + 8) * (T - Tw);
	}
	if (p->soft > 0) { /* wool in a muffler swallows what is high */
		static __thread float t[MAXN + 8]; float s = p->soft; memcpy(t, m, n * sizeof(float));
		for (int i = 1; i < n - 1; i++) m[i] += s * (t[i - 1] - 2 * t[i] + t[i + 1]);
	}
}
static inline St vol_state(const Vol *v) { St s; s.r = v->M / v->V; s.p = fmax((G - 1) * v->U / v->V, 2000); s.u = 0; return s; }
/* end: 0 the start of the pipe, 1 its end. Returns the flux through the face, seen along the pipe */
static inline St end_state(const Pipe *p, int end) { return prim(p, end ? p->n + 1 : 2); }
static inline void set_face(Pipe *p, int end, const double *f) { int i = end ? p->n : 0; p->f0[i] = f[0]; p->f1[i] = f[1]; p->f2[i] = f[2]; }
static void join_vol(Pipe *p, int end, Vol *v, double dt) {
	St a = end_state(p, end), b = vol_state(v); double f[3];
	if (end) hllc(a, b, f); else hllc(b, a, f);
	set_face(p, end, f);
	double s = end ? 1 : -1; v->M += s * f[0] * p->A * dt; v->U += s * f[2] * p->A * dt;
}
/* two pipes end to end, thin into wide or the other way round: a leads into b */
static void join_pipe(Pipe *a, Pipe *b) {
	St l = end_state(a, 1), r = end_state(b, 0); double f[3]; hllc(l, r, f);
	double A = fmin(a->A, b->A);
	double wl[3], wr[3]; St ml = l, mr = r; ml.u = -l.u; mr.u = -r.u; hllc(l, ml, wl); hllc(mr, r, wr);
	double fa[3], fb[3], ka = A / a->A, kb = A / b->A;
	for (int k = 0; k < 3; k++) { fa[k] = ka * f[k] + (1 - ka) * wl[k]; fb[k] = kb * f[k] + (1 - kb) * wr[k]; }
	set_face(a, 1, fa); set_face(b, 0, fb);
}
/* the mouth of a pipe in the open. Returns the mass flow out of it in kg/s */
static double open_end(Pipe *p, int end) {
	St a = end_state(p, end), g; double out = end ? a.u : -a.u;
	g.p = P0; g.u = a.u; g.r = out > 0 ? a.r * pow(P0 / a.p, 1 / G) : P0 / (R * T0);
	double f[3]; if (end) hllc(a, g, f); else hllc(g, a, f);
	set_face(p, end, f); return (end ? f[0] : -f[0]) * p->A;
}
/* flow through an opening from state a to state b: mass flow per second, positive from a to b */
static double orifice(double pa, double Ta, double pb, double Tb, double A) {
	double s = 1; if (pb > pa) { double t = pa; pa = pb; pb = t; Ta = Tb; s = -1; }
	double pr = pb / pa, crit = pow(2 / (G + 1), G / (G - 1)); if (pr < crit) pr = crit;
	return s * A * pa / sqrt(R * Ta) * sqrt(fmax(2 * G / (G - 1) * (pow(pr, 2 / G) - pow(pr, (G + 1) / G)), 0));
}
static double lift(double th, double open, double close) { /* 0..1, angles in degrees of a 720 cycle */
	double d = fmod(close - open + 720, 720), x = fmod(th - open + 1440, 720); if (x >= d) return 0; double s = sin(M_PI * x / d); return pow(s, 1.35);
}

#define MC 12
int main(void) {
	/* parameters, one "name value..." per line */
	int N = 8, banks = 2; double rpm = 3000, load = 1, secs = 3, warm = 1;
	double bore = .1, stroke = .09, cr = 10.5, order[MC] = { 0 }, bankof[MC] = { 0 };
	double ivo = 350, ivc = 590, evo = 130, evc = 375, dv = .036, di = .042, vl = .011;
	double plen[MC], pd = .042, colv = 4e-4, len1 = 1.4, d1 = .063, mufl = .5, mufd = .16, mufs = .12, len2 = .7, d2 = .06, xp = 0, two = 0;
	double cov = .03, jit = 1.2, wall = 700, idle_gas = 0, diesel = 0, boost = 1, turbine = 0, runl = .32, rund = .042, plv = .004, thr = .07, duct = .5, bpv = 0;
	double hiss = 1, wob = 0, loop = 0, turb = .3; int seed = 1; double cutd[MC];
	for (int i = 0; i < MC; i++) { plen[i] = .75; cutd[i] = 1; }
	char k[64]; double v;
	while (scanf("%63s", k) == 1) {
#define P(x) else if (!strcmp(k, #x)) { if (scanf("%lf", &v) != 1) return 2; x = v; }
#define L(x) else if (!strcmp(k, #x)) { for (int i = 0; i < N; i++) if (scanf("%lf", &x[i]) != 1) return 2; }
		if (0) ; P(N) P(banks) P(rpm) P(load) P(secs) P(warm) P(bore) P(stroke) P(cr) P(ivo) P(ivc) P(evo) P(evc) P(dv) P(di) P(vl) P(pd) P(colv) P(len1) P(d1) P(mufl) P(mufd) P(mufs) P(len2) P(d2) P(xp) P(two)
		P(cov) P(jit) P(wall) P(idle_gas) P(diesel) P(boost) P(turbine) P(runl) P(rund) P(plv) P(thr) P(duct) P(bpv) P(hiss) P(wob) P(loop) P(turb) P(seed) L(order) L(bankof) L(plen) L(cutd)
		else { fprintf(stderr, "what is %s?\n", k); return 2; }
	}
	for (int i = 0; i < seed * 7; i++) rnd();
	double dt = 1.0 / (SR * OVER), dx = .0105, w = rpm / 60 * 360; /* degrees per second */
	static Pipe prim_[MC], main1[2], muf[2], tail[2], run[MC], snork; static Vol col[2], cross, plen_, tur[2];
	double Ap = M_PI * bore * bore / 4, Vd = Ap * stroke, Vc = Vd / (cr - 1), rod = stroke * 1.75, cr_ = stroke / 2;
	double Mc[MC], Uc[MC], qk[MC], sk[MC], Vold[MC]; int burnt[MC];
	for (int i = 0; i < N; i++) {
		pipe_new(&prim_[i], plen[i], pd, dx, 900, wall + 150); pipe_new(&run[i], runl, rund, dx, 320, 330); run[i].heat = .3;
		Mc[i] = P0 * Vd / (R * 400); Uc[i] = P0 * Vd / (G - 1); qk[i] = 1; sk[i] = 0; burnt[i] = 0; Vold[i] = Vd + Vc;
	}
	for (int b = 0; b < banks; b++) {
		pipe_new(&main1[b], len1, d1, dx, 750, wall); pipe_new(&muf[b], mufl, mufd, dx, 650, wall - 80); muf[b].soft = mufs; muf[b].fric = .06; pipe_new(&tail[b], len2, d2, dx, 600, wall - 120);
		col[b].V = colv; col[b].M = P0 * colv / (R * 850); col[b].U = P0 * colv / (G - 1); tur[b] = col[b]; tur[b].V = 1.2e-3; tur[b].M = P0 * 1.2e-3 / (R * 800); tur[b].U = P0 * 1.2e-3 / (G - 1);
	}
	cross.V = 5e-4; cross.M = P0 * 5e-4 / (R * 750); cross.U = P0 * 5e-4 / (G - 1);
	plen_.V = plv; plen_.M = P0 * plv / (R * T0); plen_.U = P0 * plv / (G - 1);
	pipe_new(&snork, duct, thr, dx, T0, T0); snork.heat = 0;
	double At = M_PI * thr * thr / 4 * (load < .02 ? .012 : .012 + .988 * pow(load, 1.6));
	long total = (long)((secs + warm) * SR); double th = 0;
	/* smooth decimation: a windowed sinc over a few input samples */
	enum { TAP = 41 }; double fir[TAP], sum = 0; for (int i = 0; i < TAP; i++) { double x = (i - TAP / 2) / (double)OVER * .92; double s_ = fabs(x) < 1e-9 ? 1 : sin(M_PI * x) / (M_PI * x); fir[i] = s_ * (.42 + .5 * cos(2 * M_PI * (i - TAP / 2) / (TAP + 1)) + .08 * cos(4 * M_PI * (i - TAP / 2) / (TAP + 1))); sum += fir[i]; } for (int i = 0; i < TAP; i++) fir[i] /= sum;
	static double hist[4][TAP]; int hp = 0;
	double tn[MC][2] = { { 0 } };
	double last[3] = { 0 }, nz[4] = { 0 }, blk[6][2] = { { 0 } }; double bf[6] = { 780, 1180, 1640, 2250, 3100, 4200 }, bg[6] = { 1, .9, .8, .55, .4, .25 };
	double meanT = 0;
	for (long s = 0; s < total; s++) {
		for (int o = 0; o < OVER; o++) {
			{ double t = (s + (double)o / OVER) / SR - warm, l = loop > 0 ? loop : 1; th += w * dt * (1 + wob * (sin(2 * M_PI * t / l + 1) + .7 * sin(2 * M_PI * 3 * t / l + 2.2) + .5 * sin(2 * M_PI * 7 * t / l))); }
			if (th >= 720) th -= 720;
			double knock = 0;
			for (int i = 0; i < N; i++) inner(&prim_[i], dt);
			for (int i = 0; i < N; i++) inner(&run[i], dt);
			for (int b = 0; b < banks; b++) { inner(&main1[b], dt); inner(&muf[b], dt); inner(&tail[b], dt); }
			inner(&snork, dt);
			for (int i = 0; i < N; i++) {
				double a = fmod(th - order[i] + 1440, 720); /* 0 is top dead center with combustion */
				double rad = a * M_PI / 180, x = cr_ * (1 - cos(rad)) + rod - sqrt(rod * rod - cr_ * cr_ * sin(rad) * sin(rad));
				double V = Vc + Ap * x, p = fmax((G - 1) * Uc[i] / Vold[i], 3000), T = fmax(p * Vold[i] / (Mc[i] * R), 200);
				Uc[i] -= p * (V - Vold[i]); Vold[i] = V;
				/* combustion: how good this one gets is decided when the intake valve closes */
				if (a > 600 && !burnt[i]) { burnt[i] = 1; qk[i] = fmax(1 + cov * gauss(), .05) * cutd[i]; sk[i] = jit * gauss(); }
				if (a > 180 && a < 300) burnt[i] = 0;
				double s0 = (diesel ? -4 : -18) + sk[i], du = diesel ? 42 : 52, ph = a > 600 ? a - 720 : a;
				if (ph > s0 && ph < s0 + du) {
					double y = (ph - s0) / du, wb = diesel ? 1.1 : 2.2, rate = 6.9 * (wb + 1) * pow(y, wb) * exp(-6.9 * pow(y, wb + 1)) / du * w;
					double air = Mc[i], Q = air * (diesel ? .55 : .82) * 2.9e6 * .93 * qk[i] * (load < .02 ? idle_gas : diesel ? .12 + .88 * load : 1); Uc[i] += Q * rate * dt;
					if (diesel && y < .12) knock += (Q / 900) * rate / w * 60 * exp(-y * 30) * (.6 + .4 * rnd());
					else if (!diesel) knock += Q * rate * 1.2e-7;
				}
				/* heat into the walls */
				Uc[i] -= (V > 0 ? (2 * Ap + M_PI * bore * x) : 0) * (120 + 60 * p / 1e5 / 3) * (T - 480) * dt * .5;
				p = fmax((G - 1) * Uc[i] / V, 3000); T = fmin(fmax(p * V / (Mc[i] * R), 200), 3200);
				/* exhaust valve */
				double le = lift(a, evo, evc), Ae = fmin(M_PI * dv * vl * le, .82 * M_PI * dv * dv / 4) * .68; St c0 = end_state(&prim_[i], 0); double f[3];
				if (Ae > 1e-8) {
					/* the gas tears itself apart in the gap of the valve: noise that comes and goes with every pulse */
					tn[i][0] += (gauss() - tn[i][0]) * .30; tn[i][1] += (tn[i][0] - tn[i][1]) * .02;
					double Tp = c0.p / (c0.r * R), md = orifice(p, T, c0.p, Tp, Ae) * (1 + turb * 2.4 * (tn[i][0] - tn[i][1])), h = (md > 0 ? T : Tp) * R * G / (G - 1);
					if (md * dt > .2 * Mc[i]) md = .2 * Mc[i] / dt;
					Mc[i] -= md * dt; Uc[i] -= md * h * dt; f[0] = md / prim_[i].A; f[1] = c0.p + f[0] * f[0] / c0.r * .5; f[2] = md * h / prim_[i].A;
				} else { St g = c0; g.u = -c0.u; hllc(g, c0, f); f[0] = f[2] = 0; }
				set_face(&prim_[i], 0, f);
				/* intake valve */
				double li = lift(a, ivo, ivc), Ai = fmin(M_PI * di * vl * li, .85 * M_PI * di * di / 4) * .66; St r0 = end_state(&run[i], 1);
				if (Ai > 1e-8) {
					double Tr = r0.p / (r0.r * R), md = orifice(r0.p, Tr, p, T, Ai), h = (md > 0 ? Tr : T) * R * G / (G - 1);
					Mc[i] += md * dt; Uc[i] += md * h * dt; f[0] = md / run[i].A; f[1] = r0.p + f[0] * f[0] / r0.r * .5; f[2] = md * h / run[i].A;
				} else { St g = r0; g.u = -r0.u; hllc(r0, g, f); f[0] = f[2] = 0; }
				set_face(&run[i], 1, f);
				if (Mc[i] < 1e-6) Mc[i] = 1e-6;
				join_vol(&run[i], 0, &plen_, dt); join_vol(&prim_[i], 1, &col[(int)bankof[i]], dt);
				knock += 0;
				/* a valve closing is a small tick */
				if (fabs(a - fmod(evc, 720)) < w * dt || fabs(a - ivc) < w * dt) knock += .0025 * rpm / 3000 * (.6 + .8 * rnd()) * OVER;
			}
			for (int b = 0; b < banks; b++) {
				if (turbine > 0) { /* the wheel of a turbo is a narrow place that evens out the pulses */
					St a = vol_state(&col[b]), c = vol_state(&tur[b]); double Ta = a.p / (a.r * R), Tc = c.p / (c.r * R), md = orifice(a.p, Ta, c.p, Tc, turbine), h = (md > 0 ? Ta * .93 : Tc) * R * G / (G - 1);
					col[b].M -= md * dt; col[b].U -= md * h * dt; tur[b].M += md * dt; tur[b].U += md * h * dt; join_vol(&main1[b], 0, &tur[b], dt);
				} else join_vol(&main1[b], 0, &col[b], dt);
				join_pipe(&main1[b], &muf[b]); join_pipe(&muf[b], &tail[b]);
			}
			if (xp > 0 && banks == 2) { /* a cross pipe between the two sides, in the middle of the main pipes */
				for (int b = 0; b < 2; b++) {
					int j = main1[b].n / 3 + 2; St a = prim(&main1[b], j), c = vol_state(&cross); double Ta = a.p / (a.r * R), Tc = c.p / (c.r * R), md = orifice(a.p, Ta, c.p, Tc, xp), h = (md > 0 ? Ta : Tc) * R * G / (G - 1), vol = main1[b].A * main1[b].dx;
					if (fabs(md) * dt > .1 * a.r * vol) md = (md > 0 ? .1 : -.1) * a.r * vol / dt;
					main1[b].r[j] -= md * dt / vol; main1[b].m[j] -= md > 0 ? md * dt / vol * a.u : 0; main1[b].e[j] -= md * h * dt / vol; cross.M += md * dt; cross.U += md * h * dt;
				}
			}
			/* throttle: air from the intake duct into the plenum. A turbo or a blower pushes */
			St d1_ = end_state(&snork, 1), pl = vol_state(&plen_);
			if (boost > 1) { /* cooled air under pressure, the way out through the intake is shut for sound */
				double pup = P0 * (1 + (boost - 1) * load), Tpl = pl.p / (pl.r * R), md = orifice(pup, 325, pl.p, Tpl, At), h = (md > 0 ? 325 : Tpl) * R * G / (G - 1); plen_.M += md * dt; plen_.U += md * h * dt;
				St g = d1_; double f[3]; g.u = -d1_.u; hllc(d1_, g, f); set_face(&snork, 1, f);
			} else {
				double ka = fmin(At / snork.A, 1), f[3], wl[3]; St g = d1_; g.u = -d1_.u; hllc(d1_, pl, f); hllc(d1_, g, wl);
				plen_.M += ka * f[0] * snork.A * dt; plen_.U += ka * f[2] * snork.A * dt; for (int q = 0; q < 3; q++) f[q] = ka * f[q] + (1 - ka) * wl[q]; set_face(&snork, 1, f);
			}
			double mout[2] = { 0, 0 }, ujet[2] = { 0, 0 };
			for (int b = 0; b < banks; b++) { mout[b] = open_end(&tail[b], 1); ujet[b] = end_state(&tail[b], 1).u; }
			double min_ = open_end(&snork, 0);
			for (int i = 0; i < N; i++) { apply(&prim_[i], dt); apply(&run[i], dt); }
			for (int b = 0; b < banks; b++) { apply(&main1[b], dt); apply(&muf[b], dt); apply(&tail[b], dt); }
			apply(&snork, dt);
			/* what the air outside gets of it */
			double y[4];
			for (int b = 0; b < 2; b++) {
				double d = (mout[b] - last[b]) / dt; last[b] = mout[b];
				double un = fabs(ujet[b]) / 100; nz[b] += (gauss() - nz[b]) * .16; /* the jet is noise around 2 to 5 kHz */
				y[b] = d * 1e-2 + hiss * nz[b] * un * un * un * tail[b].A / .0028 * 2.2;
			}
			{ double d = (min_ - last[2]) / dt; last[2] = min_; double un = fabs(end_state(&snork, 0).u) / 60; nz[2] += (gauss() - nz[2]) * .12; y[2] = d * 1e-2 + hiss * nz[2] * un * un * .25; }
			/* the block rings when it is hit */
			double ring = 0; for (int q = 0; q < 6; q++) { double wq = 2 * M_PI * bf[q] * dt, dec = exp(-dt * (160 + bf[q] * .16)); double a1 = 2 * dec * cos(wq), n0 = a1 * blk[q][0] - dec * dec * blk[q][1] + knock * bg[q] * wq; blk[q][1] = blk[q][0]; blk[q][0] = n0; ring += n0; }
			y[3] = ring;
			for (int c = 0; c < 4; c++) hist[c][hp] = y[c]; hp = (hp + 1) % TAP;
		}
		if (s >= warm * SR) {
			float out[4]; for (int c = 0; c < 4; c++) { double a = 0; for (int i = 0; i < TAP; i++) a += fir[i] * hist[c][(hp + i) % TAP]; out[c] = (float)a; }
			fwrite(out, sizeof(float), 4, stdout);
		}
		meanT += end_state(&tail[0], 1).p;
	}
	return 0;
}
