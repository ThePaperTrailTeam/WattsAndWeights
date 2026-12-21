// Watts & Weights garage music. GPL-3.0. Original work.
// D minor, 75 beats each minute, 64 bars, 204.8 seconds. Form: A, A2, B, A3.
#include "vorbis.h"

#define STEP 8820        // One sixteenth note in samples. It is a whole number.
#define BARS 64
#define N (STEP * 16 * BARS)
#define SWING 1000       // Each second sixteenth note is late by 23 ms.

typedef struct { int root; int v[4]; int top; } Chord;
enum { Dm9, Gm9, BbM9, Am11, EbM9, A9s, C69, F_A };
static const Chord CH[] = {
	{38, {53, 57, 60, 64}, 81}, {43, {53, 57, 58, 62}, 77}, {34, {53, 57, 60, 62}, 77},
	{33, {52, 55, 60, 62}, 76}, {39, {53, 55, 58, 62}, 79}, {33, {52, 55, 59, 62}, 74},
	{36, {52, 55, 57, 62}, 79}, {33, {52, 53, 57, 60}, 76},
};
// Each chord has two bars.
static const int FORM[32] = {
	Dm9, Gm9, BbM9, Am11, Dm9, Gm9, EbM9, A9s,
	Dm9, Gm9, BbM9, Am11, Dm9, Gm9, EbM9, A9s,
	BbM9, C69, Am11, Dm9, Gm9, F_A, EbM9, A9s,
	Dm9, Gm9, BbM9, Am11, Gm9, C69, EbM9, A9s,
};
static const Chord *chord_at(int bar) { return &CH[FORM[(bar % BARS) / 2]]; }

static long at(int bar, int step) { return ((long)bar * 16 + step) * STEP + (step & 1 ? SWING : 0); }
static double lfo(double hz, double phase, long i) {
	double cycles = round(hz * N / SR);
	return sin(TAU * (cycles * (double)(i % N) / N + phase));
}
// The pitch moves by 2 cents, as an old tape does.
static double wow(long i) { return 1 + 0.0012 * (0.7 * lfo(0.31, 0, i) + 0.3 * lfo(0.83, 0.3, i)); }

static double saw(double *ph, double dt) {
	*ph += dt; if (*ph >= 1) *ph -= 1;
	double t = *ph, y = 2 * t - 1;
	if (t < dt) { t /= dt; y -= t + t - t * t - 1; }
	else if (t > 1 - dt) { t = (t - 1) / dt; y -= t * t + t + t + 1; }
	return y;
}

// Make the sound clearer above a frequency.
static void presence(Buf *b, double hz, double g) {
	Buf c = buf_new(b->n, b->loop);
	mix(&c, b, 1); filter_buf(&c, HP, hz, 0.6); mix(b, &c, g);
	buf_free(&c);
}

// --- Pad ---
static void pad_note(Buf *b, long t0, int len, double m, double g, double pan, Rng *r) {
	int atk = (int)(1.9 * SR), rel = (int)(2.8 * SR), n = len + rel;
	double hz = midi_hz(m), ph[4], det[4] = {-5.5, 4.8, -1.6, 2.1};
	for (int k = 0; k < 4; k++) ph[k] = rnd(r);
	double off = rnd(r);
	Svf f[4] = {{0}};
	for (int i = 0; i < n; i++) {
		long t = t0 + i;
		double e = smooth((double)i / atk) * smooth((double)(n - i) / rel), w = wow(t), s[4];
		for (int k = 0; k < 4; k++) s[k] = saw(&ph[k], hz * w * pow(2, det[k] / 1200) / SR);
		double cut = 760 + 330 * lfo(0.049, 0.75, t) + 110 * lfo(0.13, off, t) + 1.1 * hz * e;
		svf(&f[0], s[0] + 0.7 * s[2], cut, 0.6); svf(&f[1], s[1] + 0.7 * s[3], cut, 0.6);
		svf(&f[2], f[0].lp, cut * 1.6, 0.6); svf(&f[3], f[1].lp, cut * 1.6, 0.6);
		double a = (pan + 1) * TAU / 8;
		put(b, t, g * e * f[2].lp * cos(a) * M_SQRT2, g * e * f[3].lp * sin(a) * M_SQRT2);
	}
}
static void soft_tone(Buf *b, long t0, int len, double m, double g, double h2, double atk_s, double rel_s, double pan) {
	int atk = (int)(atk_s * SR), rel = (int)(rel_s * SR), n = len + rel;
	double ph = 0;
	for (int i = 0; i < n; i++) {
		long t = t0 + i;
		double vib = 1 + 0.0022 * lfo(4.3, 0, t) * smooth((i - atk) / (1.5 * SR)) * (m > 60);
		ph += midi_hz(m) * wow(t) * vib / SR;
		double e = smooth((double)i / atk) * smooth((double)(n - i) / rel);
		put_pan(b, t, g * e * (sin(TAU * ph) + h2 * sin(2 * TAU * ph) + 0.3 * h2 * sin(3 * TAU * ph)), pan);
	}
}
static Buf make_pad(void) {
	Rng r = {1001};
	Buf dry = buf_new(N, 1), low = buf_new(N, 1);
	static const double pan[4] = {-0.45, 0.25, -0.2, 0.5};
	int two = 32 * STEP;
	for (int c = 0; c < 32; c++) {
		const Chord *k = &CH[FORM[c]];
		long t = (long)c * two - (long)(0.55 * SR);
		for (int v = 0; v < 4; v++) pad_note(&dry, t, two - SR / 2, k->v[v], 0.10, pan[v], &r);
		// Section B opens with a higher voice.
		if (c >= 16 && c < 24) pad_note(&dry, t, two - SR, k->v[1] + 12, 0.045, 0, &r);
		soft_tone(&low, t + SR / 4, two - SR / 2, k->root < 36 ? k->root + 12 : k->root, 0.075, 0.22, 0.9, 1.4, 0);
		// One slow, high tone in every second chord gives the pad its own line.
		if (c % 2 == 1 || (c >= 16 && c < 24))
			soft_tone(&dry, t + 6 * STEP, 18 * STEP, k->top, 0.016, 0.12, 1.6, 2.6, c & 2 ? 0.4 : -0.4);
	}
	Buf wet = reverb(&dry, 1.35, 4.2, 3800, 180, 25);
	mix(&dry, &wet, 0.55); presence(&dry, 1400, 1.8); mix(&dry, &low, 1);
	filter_buf(&dry, HP, 45, 0.707);
	buf_free(&wet); buf_free(&low);
	return dry;
}

// --- Bass ---
static void bass_note(Buf *b, long t0, int len, double m, double from, double v) {
	int rel = (int)(0.09 * SR), atk = (int)(0.012 * SR), n = len + rel;
	double ph = 0;
	Svf f = {0};
	for (int i = 0; i < n; i++) {
		double s = (double)i / SR, slide = (from - m) * exp(-s / 0.035);
		ph += midi_hz(m + slide) * wow(t0 + i) / SR;
		double e = smooth((double)i / atk) * smooth((double)(n - i) / rel) * (0.35 + 0.65 * exp(-s / 0.9));
		double p = TAU * ph;
		double x = sin(p) + 0.42 * sin(2 * p + 0.4) * (0.4 + 0.6 * exp(-s / 0.35)) + 0.2 * sin(3 * p) * exp(-s / 0.22)
			+ 0.08 * sin(5 * p) * exp(-s / 0.08);
		svf(&f, tanh(1.5 * v * x) / 1.5, 260 + 900 * v * exp(-s / 0.18), 0.65);
		put(b, t0 + i, e * f.lp, e * f.lp);
	}
}
static const int SCALE[7] = {0, 2, 3, 5, 7, 9, 10};
static int in_key(int m) {
	int p = ((m - 38) % 12 + 12) % 12;
	for (int i = 0; i < 7; i++) if (SCALE[i] == p) return 1;
	return p == 8;
}
static Buf make_bass(void) {
	Rng r = {2002};
	Buf b = buf_new(N, 1);
	for (int bar = 0; bar < BARS; bar += 2) {
		int root = chord_at(bar)->root, next = chord_at(bar + 2)->root, sec = bar / 16, c = bar / 2;
		int fifth = root + 7 > 45 ? root - 5 : root + 7;
		int step = next > root ? next - 1 : next + 1;
		while (!in_key(step) || step == root) step += next > root ? -1 : 1;
		if (abs(step - next) > 3) step = next + 2;
#define B(ba, st, ln, no, fr, ve) bass_note(&b, at(bar + (ba), st) + (long)(120 + 180 * rnd(&r)), (ln) * STEP - 900, no, fr, (ve) * (0.94 + 0.12 * rnd(&r)))
		if (sec == 2) {
			// Section B: long notes and much space.
			B(0, 0, 12, root, root, 0.95); B(0, 14, 2, fifth, fifth, 0.5);
			B(1, 0, 9, root, root, 0.8);
			if (c % 2) B(1, 12, 4, step, step, 0.6);
		} else {
			B(0, 0, 6, root, root, 1.0);
			if (c % 2 == 0) B(0, 7, 2, root, root, 0.45);
			B(0, 10, 4, root, root, 0.75);
			if (sec) B(0, 15, 1, fifth, fifth, 0.4);
			B(1, 0, 5, root, root, 0.9);
			if (sec && c % 2) { B(1, 6, 2, fifth, root, 0.6); B(1, 8, 3, root + 12 > 48 ? root : root + 12, fifth, 0.55); }
			else B(1, 7, 3, fifth, fifth, 0.6);
			B(1, 12, 2, c % 4 == 3 ? fifth : root, root, 0.55); B(1, 14, 2, step, step, 0.65);
		}
#undef B
	}
	filter_buf(&b, HP, 32, 0.707);
	return b;
}

// --- Keys: an electric piano from two FM pairs ---
static void key_note(Buf *b, long t0, int len, double m, double v, double pan) {
	double hz = midi_hz(m), body = 2.6 * pow(2, (60 - m) / 24), p1 = 0, p2 = 0, p3 = 0;
	int rel = (int)(0.28 * SR), n = len + rel, atk = 90;
	for (int i = 0; i < n; i++) {
		double s = (double)i / SR, w = wow(t0 + i);
		p1 += hz * w / SR; p2 += hz * w * 1.0009 / SR; p3 += hz * 14.0 * w / SR;
		double e = smooth((double)i / atk) * smooth((double)(n - i) / rel);
		double ix = (0.4 + 2.0 * v) * (0.3 + 0.7 * exp(-s / 0.45)) * clampd(1.4 - (m - 48) / 48, 0.4, 1.3);
		double x = (0.75 * exp(-s / body) + 0.25 * exp(-s / 0.25)) * sin(TAU * p1 + ix * sin(TAU * p2));
		if (hz * 14 < 16000) x += 0.11 * v * exp(-s / 0.13) * sin(TAU * p1 + 0.9 * sin(TAU * p3));
		x += 0.12 * exp(-s / (body * 0.5)) * sin(2 * TAU * p2);
		put_pan(b, t0 + i, v * e * x, pan);
	}
}
typedef struct { int bar, step, note, len; double v; } Note;
static const Note TUNE[] = {
	// A: a rising question of three notes, and a falling answer.
	{1, 6, 69, 2, .50}, {1, 8, 72, 2, .55}, {1, 10, 76, 9, .62},
	{3, 6, 69, 2, .45}, {3, 8, 74, 2, .55}, {3, 10, 72, 8, .52},
	{5, 6, 74, 2, .50}, {5, 8, 72, 2, .45}, {5, 10, 69, 9, .50},
	{7, 10, 67, 2, .40}, {7, 12, 69, 6, .45},
	{9, 6, 69, 2, .50}, {9, 8, 72, 2, .55}, {9, 10, 76, 4, .62}, {9, 14, 79, 2, .50}, {10, 0, 77, 7, .56}, {10, 8, 74, 8, .46},
	{12, 4, 70, 2, .42}, {12, 6, 74, 2, .50}, {12, 8, 79, 10, .58},
	{14, 0, 76, 5, .50}, {14, 6, 74, 4, .46}, {14, 10, 69, 8, .42},
	// A2: the same question, with small answers one octave down.
	{17, 6, 69, 2, .52}, {17, 8, 72, 2, .56}, {17, 10, 76, 6, .64}, {18, 6, 62, 2, .40}, {18, 8, 65, 6, .44},
	{19, 6, 69, 2, .46}, {19, 7, 70, 1, .36}, {19, 8, 74, 2, .56}, {19, 10, 77, 3, .58}, {19, 13, 74, 6, .46},
	{21, 4, 77, 3, .54}, {21, 7, 76, 1, .40}, {21, 8, 74, 2, .50}, {21, 10, 72, 7, .50},
	{23, 6, 64, 2, .40}, {23, 8, 67, 2, .44}, {23, 10, 72, 2, .50}, {23, 12, 71, 1, .30}, {23, 13, 69, 7, .46},
	{25, 6, 69, 2, .52}, {25, 8, 76, 2, .60}, {25, 10, 74, 2, .50}, {25, 12, 72, 7, .52},
	{27, 2, 70, 2, .42}, {27, 4, 72, 2, .46}, {27, 6, 74, 2, .52}, {27, 8, 77, 10, .58},
	{28, 10, 79, 3, .56}, {28, 13, 77, 1, .40}, {28, 14, 74, 8, .50},
	{30, 4, 71, 2, .40}, {30, 6, 74, 2, .46}, {30, 8, 76, 10, .54},
	// B: a longer and higher line.
	{32, 0, 74, 6, .52}, {32, 6, 77, 2, .50}, {32, 8, 81, 9, .64}, {33, 4, 79, 4, .50}, {33, 8, 77, 8, .52},
	{34, 2, 76, 6, .52}, {34, 8, 79, 4, .56}, {34, 12, 74, 10, .50},
	{36, 0, 72, 6, .48}, {36, 6, 76, 2, .48}, {36, 8, 79, 10, .60}, {37, 8, 76, 8, .44},
	{38, 0, 77, 4, .52}, {38, 4, 76, 4, .50}, {38, 8, 69, 14, .50},
	{40, 4, 70, 2, .42}, {40, 6, 72, 2, .46}, {40, 8, 74, 4, .52}, {40, 12, 77, 9, .58},
	{42, 0, 76, 6, .52}, {42, 6, 72, 12, .48},
	{44, 2, 74, 4, .48}, {44, 6, 77, 2, .50}, {44, 8, 79, 4, .56}, {44, 12, 81, 11, .60},
	{46, 4, 79, 4, .48}, {46, 8, 76, 4, .46}, {46, 12, 74, 10, .42},
	// A3: the question goes home. The last bars are almost empty.
	{49, 6, 69, 2, .50}, {49, 8, 72, 2, .54}, {49, 10, 76, 9, .60},
	{51, 10, 65, 2, .38}, {51, 12, 69, 8, .44},
	{53, 6, 81, 2, .46}, {53, 8, 77, 2, .50}, {53, 10, 74, 9, .54},
	{55, 6, 60, 2, .40}, {55, 8, 64, 2, .42}, {55, 10, 67, 8, .46},
	{57, 6, 70, 2, .48}, {57, 8, 74, 2, .52}, {57, 10, 77, 9, .58},
	{59, 6, 69, 2, .44}, {59, 8, 74, 2, .50}, {59, 10, 76, 8, .54},
	{61, 4, 74, 4, .44}, {61, 8, 70, 10, .42},
	{63, 4, 64, 4, .32}, {63, 8, 69, 6, .34},
};
static Buf make_keys(void) {
	Rng r = {3003};
	Buf dry = buf_new(N, 1), lead = buf_new(N, 1);
	// Chord rhythm: bar in the pair, step, length, velocity, first voice, last voice.
	static const double comp[4][4][6] = {
		{{0, 0, 11, .42, 0, 3}, {1, 0, 5, .26, 1, 3}, {-1}},
		{{0, 0, 7, .42, 0, 3}, {0, 10, 5, .28, 1, 3}, {1, 3, 6, .30, 0, 2}, {-1}},
		{{0, 0, 26, .40, 0, 3}, {-1}},
		{{0, 0, 6, .42, 0, 3}, {0, 7, 7, .30, 1, 3}, {1, 2, 3, .28, 0, 3}, {-1}},
	};
	for (int c = 0; c < 32; c++) {
		int sec = c / 8, p = sec == 2 ? 2 : sec == 0 ? 0 : c % 2 ? 3 : 1;
		if (c >= 30) p = 2;
		for (int h = 0; h < 4 && comp[p][h][0] >= 0; h++) {
			const double *q = comp[p][h];
			long t = at(c * 2 + (int)q[0], (int)q[1]) + (long)(500 * rnd(&r));
			for (int v = (int)q[4]; v <= (int)q[5]; v++) {
				t += (long)(280 + 380 * rnd(&r));
				key_note(&dry, t, (int)q[2] * STEP, CH[FORM[c]].v[v], q[3] * (0.85 + 0.3 * rnd(&r)), -0.3 + 0.2 * v);
			}
		}
	}
	for (size_t i = 0; i < sizeof TUNE / sizeof *TUNE; i++) {
		const Note *q = &TUNE[i];
		key_note(&lead, at(q->bar, q->step) + (long)(200 + 600 * rnd(&r)), q->len * STEP, q->note, q->v * (0.94 + 0.12 * rnd(&r)), 0.12);
	}
	for (int i = 0; i < N; i++) {
		double t = 0.16 * lfo(4.1, 0, i);
		dry.l[i] *= 1 + t; dry.r[i] *= 1 - t;
	}
	Buf e = echo(&lead, 3 * STEP, 0.36, 1900);
	mix(&dry, &lead, 1.0); mix(&dry, &e, 0.30);
	// The speaker of an old amplifier: no sharp edge above 7 kHz.
	presence(&dry, 1500, 1.8); filter_buf(&dry, LP, 7000, 0.6); filter_buf(&dry, HP, 110, 0.6);
	Buf wet = reverb(&dry, 1.1, 2.6, 4200, 220, 18);
	mix(&dry, &wet, 0.30);
	buf_free(&wet); buf_free(&e); buf_free(&lead);
	return dry;
}

// --- Drums ---
static void kick(Buf *b, long t, double v) {
	double ph = 0; Svf f = {0};
	Rng r = {77};
	for (int i = 0; i < SR / 2; i++) {
		double s = (double)i / SR;
		ph += (49 + 70 * exp(-s / 0.028)) / SR;
		svf(&f, bip(&r) * exp(-s / 0.004), 1400, 0.6);
		double x = tanh(1.5 * sin(TAU * ph) * exp(-s / 0.13)) * smooth(s / 0.0025) + 0.22 * f.lp;
		put(b, t + i, v * x, v * x);
	}
}
static void snare(Buf *b, Buf *send, long t, double v, Rng *r) {
	Svf a = {0}, c = {0};
	for (int i = 0; i < SR / 3; i++) {
		double s = (double)i / SR;
		svf(&a, bip(r), 1900, 0.7); svf(&c, a.bp, 6000, 0.6);
		double x = 0.95 * c.lp * exp(-s / 0.055) * smooth(s / 0.003) + 0.38 * sin(TAU * 187 * s) * exp(-s / 0.045)
			+ 0.22 * sin(TAU * 823 * s) * exp(-s / 0.014) + 0.12 * sin(TAU * 1710 * s) * exp(-s / 0.008);
		put_pan(b, t + i, v * x, 0.06); put_pan(send, t + i, v * x, 0.06);
	}
}
static void hat(Buf *b, long t, double v, double dec, double pan, Rng *r) {
	Svf a = {0}, c = {0};
	for (int i = 0; i < (int)(dec * 8 * SR); i++) {
		double s = (double)i / SR;
		svf(&a, bip(r), 7200, 0.8); svf(&c, a.hp, 10500, 0.6);
		put_pan(b, t + i, v * 0.85 * c.lp * exp(-s / dec) * smooth(s / 0.0012), pan);
	}
}
static void shaker(Buf *b, long t, double v, Rng *r) {
	Svf a = {0};
	for (int i = 0; i < SR / 8; i++) {
		double s = (double)i / SR;
		svf(&a, bip(r), 5200, 1.1);
		put_pan(b, t + i, v * 0.8 * a.bp * smooth(s / 0.028) * exp(-s / 0.024), -0.35);
	}
}
// A relay in the garage. It is the percussion that belongs to this game.
static void relay(Buf *b, Buf *send, long t, double v, double pan, Rng *r) {
	double k = 1 + 0.06 * bip(r);
	for (int hit = 0; hit < 2; hit++)
		for (int i = 0; i < SR / 20; i++) {
			double s = (double)i / SR, g = hit ? 0.5 : 1;
			double x = sin(TAU * 1240 * k * s) * exp(-s / 0.0045) + 0.6 * sin(TAU * 2890 * k * s) * exp(-s / 0.0025)
				+ 0.5 * sin(TAU * 410 * k * s) * exp(-s / 0.008);
			long p = t + hit * 700 + i;
			put_pan(b, p, v * g * x * smooth(s / 0.0006), pan); put_pan(send, p, v * g * x, pan);
		}
}
static Buf make_drums(void) {
	Rng r = {4004};
	Buf b = buf_new(N, 1), send = buf_new(N, 1);
	for (int bar = 0; bar < BARS; bar++) {
		int sec = bar / 16, last = bar % 16 == 15, end = bar == BARS - 1;
#define T(st, late) (at(bar, st) + (long)(late) + (long)(160 * bip(&r)))
#define V(x) ((x) * (0.9 + 0.2 * rnd(&r)))
		kick(&b, at(bar, 0), V(0.80));
		if (sec != 2 && !end) kick(&b, T(10, 60), V(0.62));
		if ((sec == 1 || sec == 3) && bar % 2 && !last) kick(&b, T(7, 0), V(0.36));
		if (sec == 2 && bar % 4 == 3) kick(&b, T(11, 60), V(0.42));
		if (sec != 2) snare(&b, &send, T(4, 420), V(0.40), &r);
		if (!end) snare(&b, &send, T(12, 420), V(0.44), &r);
		if (sec == 1 && bar % 4 == 1) snare(&b, &send, T(9, 200), V(0.12), &r);
		if (last && !end) { snare(&b, &send, T(14, 200), V(0.16), &r); snare(&b, &send, T(15, 200), V(0.22), &r); }
		for (int s = 0; s < 16; s++) {
			double acc = s % 4 == 2 ? 0.34 : s % 4 == 0 ? 0.22 : 0.11;
			int off = s & 1;
			if (sec == 2 ? s % 4 == 2 : !off || (sec && rnd(&r) < 0.55)) hat(&b, T(s, 90), V(acc), s % 4 == 2 ? 0.034 : 0.020, 0.3, &r);
			if (sec) shaker(&b, T(s, 0), V(s % 4 == 2 ? 0.20 : off ? 0.07 : 0.12), &r);
		}
		if (bar % 8 == 7 && !end) hat(&b, T(14, 90), 0.20, 0.11, 0.3, &r);
		static const int spot[4] = {3, 6, 11, 13};
		for (int k = 0; k < 4; k++)
			if (rnd(&r) < (sec == 2 ? 0.40 : 0.26)) relay(&b, &send, T(spot[k], 0), V(0.15), k & 1 ? -0.55 : 0.6, &r);
		if (last) for (int k = 0; k < 3; k++) relay(&b, &send, T(8 + k, 0), 0.08 + 0.03 * k, -0.5 + 0.5 * k, &r);
	}
	Buf wet = reverb(&send, 0.7, 0.9, 4000, 300, 8);
	mix(&b, &wet, 0.35);
	filter_buf(&b, HP, 32, 0.707);
	buf_free(&wet); buf_free(&send);
	return b;
}

int main(int argc, char **argv) {
	if (argc < 3) { fprintf(stderr, "usage: music MUSIC_DIRECTORY PREVIEW_DIRECTORY\n"); return 2; }
	static const struct {
		const char *file, *title;
		Buf (*make)(void);
		double lufs;   // The game plays all layers with a gain of 1.
		int block;     // log2 of the block size. Short blocks keep a drum sharp.
		double snr;    // Quality of the Ogg file in low bands, in dB.
	} L[4] = {
		{"garage_pad", "Garage, pad", make_pad, -23.0, 11, 30},
		{"garage_bass", "Garage, bass", make_bass, -25.5, 11, 30},
		{"garage_keys", "Garage, keys", make_keys, -23.5, 11, 30},
		{"garage_drums", "Garage, drums", make_drums, -24.5, 10, 25},
	};
	Buf full = buf_new(N, 1);
	char path[2048];
	for (uint32_t k = 0; k < 4; k++) {
		Buf b = L[k].make();
		gain(&b, db(L[k].lufs - loudness(&b, 0)));
		snprintf(path, sizeof path, "%s/%s.ogg", argv[1], L[k].file);
		write_ogg(path, &b, L[k].block, L[k].snr, 13, 100 + k, L[k].title);
		mix(&full, &b, 1);
		buf_free(&b);
	}
	snprintf(path, sizeof path, "%s/garage_full_mix.ogg", argv[2]);
	write_ogg(path, &full, 10, 27, 12, 104, "Garage, full mix");
	return 0;
}
