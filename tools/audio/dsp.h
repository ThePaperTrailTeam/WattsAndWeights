// Watts & Weights audio tools. GPL-3.0. Shared sound functions.
// Each random number comes from a fixed seed, so each build gives the same samples.
#ifndef DSP_H
#define DSP_H
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define SR 44100
#define TAU 6.283185307179586

// Random numbers (splitmix64).
typedef struct { uint64_t s; } Rng;
static inline uint64_t rng_next(Rng *r) {
	uint64_t z = (r->s += 0x9E3779B97F4A7C15ull);
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
	return z ^ (z >> 31);
}
static inline double rnd(Rng *r) { return (double)(rng_next(r) >> 11) / 9007199254740992.0; }
static inline double bip(Rng *r) { return 2.0 * rnd(r) - 1.0; }

static inline double midi_hz(double m) { return 440.0 * pow(2.0, (m - 69.0) / 12.0); }
static inline double db(double d) { return pow(10.0, d / 20.0); }
static inline double clampd(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
static inline double smooth(double x) { x = clampd(x, 0, 1); return x * x * (3 - 2 * x); }

// Stereo buffer. A loop buffer puts the tail of a note at its start again.
typedef struct { int n, loop; double *l, *r; } Buf;
static Buf buf_new(int n, int loop) {
	Buf b = {n, loop, calloc((size_t)n, sizeof(double)), calloc((size_t)n, sizeof(double))};
	if (!b.l || !b.r) { fprintf(stderr, "no memory\n"); exit(1); }
	return b;
}
static void buf_free(Buf *b) { free(b->l); free(b->r); }
static inline void put(Buf *b, long i, double l, double r) {
	if (b->loop) { i %= b->n; if (i < 0) i += b->n; }
	else if (i < 0 || i >= b->n) return;
	b->l[i] += l; b->r[i] += r;
}
// Equal-power pan. p is -1 (left) to 1 (right). The center has a gain of 1.
static inline void put_pan(Buf *b, long i, double x, double p) {
	double a = (p + 1) * TAU / 8;
	put(b, i, x * cos(a) * M_SQRT2, x * sin(a) * M_SQRT2);
}
static void mix(Buf *d, const Buf *s, double g) {
	for (int i = 0; i < d->n && i < s->n; i++) { d->l[i] += g * s->l[i]; d->r[i] += g * s->r[i]; }
}
static void gain(Buf *b, double g) { for (int i = 0; i < b->n; i++) { b->l[i] *= g; b->r[i] *= g; } }

// State variable filter. It stays stable when the cutoff moves.
typedef struct { double a, b, lp, bp, hp; } Svf;
static inline void svf(Svf *f, double x, double hz, double q) {
	double g = tan(M_PI * clampd(hz, 5, 20000) / SR), k = 1 / q;
	f->hp = (x - (g + k) * f->a - f->b) / (1 + g * (g + k));
	f->bp = g * f->hp + f->a; f->a = g * f->hp + f->bp;
	f->lp = g * f->bp + f->b; f->b = g * f->bp + f->lp;
}
enum { LP, BP, HP };
static inline double svf_out(const Svf *f, int m) { return m == LP ? f->lp : m == BP ? f->bp : f->hp; }

// Filter a full buffer. A loop buffer goes through two times, and the second pass is the result.
static void filter_buf(Buf *b, int mode, double hz, double q) {
	Svf l = {0}, r = {0};
	for (int pass = b->loop ? 0 : 1; pass < 2; pass++)
		for (int i = 0; i < b->n; i++) {
			svf(&l, b->l[i], hz, q); svf(&r, b->r[i], hz, q);
			if (pass) { b->l[i] = svf_out(&l, mode); b->r[i] = svf_out(&r, mode); }
		}
}

// Reverb: input diffusion, then eight delay lines with a Householder matrix.
typedef struct { double *d; int n, i; } Line;
static Line line_new(int n) { Line l = {calloc((size_t)n, sizeof(double)), n, 0}; return l; }
static inline double allpass(Line *l, double x, double g) {
	double y = l->d[l->i], v = x + g * y;
	l->d[l->i] = v; l->i = (l->i + 1) % l->n;
	return y - g * v;
}
static Buf reverb(const Buf *in, double size, double rt, double damp_hz, double low_hz, double pre_ms) {
	static const int len[8] = {1487, 1693, 1889, 2137, 2377, 2659, 2917, 3251};
	static const int dif[2][4] = {{142, 107, 379, 277}, {151, 113, 367, 293}};
	Buf out = buf_new(in->n, in->loop);
	Line d[8], a[2][4];
	double lp[8] = {0}, g[8], damp = exp(-TAU * damp_hz / SR);
	int n[8];
	Svf hp[2] = {{0}, {0}};
	for (int k = 0; k < 8; k++) {
		n[k] = (int)(len[k] * size) | 1;
		d[k] = line_new(n[k] + 32);
		g[k] = pow(10, -3.0 * n[k] / (rt * SR));
	}
	for (int c = 0; c < 2; c++) for (int k = 0; k < 4; k++) a[c][k] = line_new(dif[c][k]);
	int pre = (int)(pre_ms * SR / 1000);
	// A slow movement of the lines prevents a metal tone. It has full cycles in each loop.
	double secs = (double)in->n / SR;
	for (int pass = in->loop ? 0 : 1; pass < 2; pass++)
		for (int i = 0; i < in->n; i++) {
			int j = i - pre;
			double xl = 0, xr = 0;
			if (j < 0 && in->loop) j += in->n;
			if (j >= 0) { xl = in->l[j]; xr = in->r[j]; }
			svf(&hp[0], xl, low_hz, 0.707); svf(&hp[1], xr, low_hz, 0.707);
			xl = hp[0].hp; xr = hp[1].hp;
			for (int k = 0; k < 4; k++) { xl = allpass(&a[0][k], xl, 0.62); xr = allpass(&a[1][k], xr, 0.62); }
			double v[8], sum = 0;
			for (int k = 0; k < 8; k++) {
				double cyc = floor(secs * (0.31 + 0.07 * k)) + 1;
				double m = 8 + 6 * sin(TAU * (cyc * i / in->n + k / 8.0));
				int mi = (int)m; double mf = m - mi;
				int p = d[k].i - n[k] - mi + 2 * d[k].n;
				double y = d[k].d[p % d[k].n] * (1 - mf) + d[k].d[(p - 1) % d[k].n] * mf;
				lp[k] = y + damp * (lp[k] - y);
				v[k] = lp[k] * g[k]; sum += v[k];
			}
			for (int k = 0; k < 8; k++) {
				d[k].d[d[k].i] = v[k] - sum * 0.25 + (k & 1 ? xr : xl) * 0.5;
				d[k].i = (d[k].i + 1) % d[k].n;
			}
			if (pass) {
				out.l[i] = (v[0] - v[2] + v[4] - v[6] + 0.4 * (v[1] - v[5])) * 0.7;
				out.r[i] = (v[1] - v[3] + v[5] - v[7] + 0.4 * (v[2] - v[6])) * 0.7;
			}
		}
	for (int k = 0; k < 8; k++) free(d[k].d);
	for (int c = 0; c < 2; c++) for (int k = 0; k < 4; k++) free(a[c][k].d);
	return out;
}

// Echo that moves from side to side. Each repeat is darker.
static Buf echo(const Buf *in, int delay, double fb, double lp_hz) {
	Buf out = buf_new(in->n, in->loop);
	double *dl = calloc((size_t)delay, 8), *dr = calloc((size_t)delay, 8);
	Svf fl = {0}, fr = {0}, hl = {0}, hr = {0};
	int p = 0;
	for (int pass = in->loop ? 0 : 1; pass < 2; pass++)
		for (int i = 0; i < in->n; i++) {
			double yl = dl[p], yr = dr[p];
			if (pass) { out.l[i] = yl; out.r[i] = yr; }
			svf(&fl, yr, lp_hz, 0.6); svf(&fr, yl, lp_hz, 0.6);
			svf(&hl, fl.lp, 220, 0.6); svf(&hr, fr.lp, 220, 0.6);
			dl[p] = 0.8 * in->l[i] + 0.3 * in->r[i] + fb * hl.hp;
			dr[p] = 0.3 * in->l[i] + 0.4 * in->r[i] + fb * hr.hp;
			p = (p + 1) % delay;
		}
	free(dl); free(dr);
	return out;
}

// Loudness from ITU-R BS.1770. The result is the gated value, or the loudest 400 ms.
static double loudness(const Buf *b, int momentary) {
	double f0 = 1681.974450955533, G = 3.999843853973347, Q = 0.7071752369554196;
	double K = tan(M_PI * f0 / SR), Vh = pow(10, G / 20), Vb = pow(Vh, 0.4996667741545416);
	double a0 = 1 + K / Q + K * K;
	double b1[3] = {(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0};
	double a1[2] = {2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0};
	f0 = 38.13547087602444; Q = 0.5003270373238773; K = tan(M_PI * f0 / SR);
	double c0 = 1 + K / Q + K * K, a2[2] = {2 * (K * K - 1) / c0, (1 - K / Q + K * K) / c0};
	int win = SR * 4 / 10, hop = SR / 10, total = b->n + (momentary ? 2 * win : 0);
	double *e = calloc((size_t)total + 1, 8);
	for (int c = 0; c < 2; c++) {
		const double *x = c ? b->r : b->l;
		double z[4] = {0};
		for (int i = 0; i < total; i++) {
			int j = momentary ? i - win : i;
			double in = j >= 0 && j < b->n ? x[j] : 0;
			double y = b1[0] * in + z[0];
			z[0] = b1[1] * in - a1[0] * y + z[1]; z[1] = b1[2] * in - a1[1] * y;
			double w = y + z[2];
			z[2] = -2 * y - a2[0] * w + z[3]; z[3] = y - a2[1] * w;
			e[i + 1] += w * w;
		}
	}
	for (int i = 0; i < total; i++) e[i + 1] += e[i];
	double best = 1e-20, sum = 0, gate = pow(10, (-70 + 0.691) / 10), res = 1e-20;
	int cnt = 0;
	if (momentary) {
		for (int i = 0; i + win <= total; i += 64) best = fmax(best, (e[i + win] - e[i]) / win);
		res = best;
	} else {
		for (int pass = 0; pass < 2; pass++) {
			sum = 0; cnt = 0;
			for (int i = 0; i + win <= total; i += hop) {
				double p = (e[i + win] - e[i]) / win;
				if (p > gate) { sum += p; cnt++; }
			}
			if (cnt) { res = sum / cnt; gate = fmax(gate, res * 0.1); }
		}
	}
	free(e);
	return -0.691 + 10 * log10(res);
}
static double peak(const Buf *b) {
	double p = 0;
	for (int i = 0; i < b->n; i++) p = fmax(p, fmax(fabs(b->l[i]), fabs(b->r[i])));
	return p;
}

static void w32(FILE *f, uint32_t v) { fwrite(&v, 4, 1, f); }
static void w16(FILE *f, uint16_t v) { fwrite(&v, 2, 1, f); }
// Write 16-bit samples. A loop buffer gets a loop mark, which Godot reads.
static void write_wav(const char *path, const Buf *b, int ch) {
	FILE *f = fopen(path, "wb");
	if (!f) { perror(path); exit(1); }
	uint32_t bytes = (uint32_t)(b->n * ch * 2), mark = b->loop ? 68 : 0;
	fwrite("RIFF", 4, 1, f); w32(f, 36 + bytes + mark); fwrite("WAVEfmt ", 8, 1, f);
	w32(f, 16); w16(f, 1); w16(f, (uint16_t)ch); w32(f, SR);
	w32(f, (uint32_t)(SR * ch * 2)); w16(f, (uint16_t)(ch * 2)); w16(f, 16);
	fwrite("data", 4, 1, f); w32(f, bytes);
	for (int i = 0; i < b->n; i++)
		for (int c = 0; c < ch; c++) {
			double x = ch == 1 ? 0.5 * (b->l[i] + b->r[i]) : c ? b->r[i] : b->l[i];
			w16(f, (uint16_t)(int16_t)lrint(clampd(x, -1, 1) * 32767));
		}
	if (mark) {
		fwrite("smpl", 4, 1, f); w32(f, 60);
		uint32_t s[15] = {0, 0, 1000000000u / SR, 60, 0, 0, 0, 1, 0, 0, 0, 0, (uint32_t)b->n - 1, 0, 0};
		fwrite(s, 4, 15, f);
	}
	fclose(f);
}
#endif
