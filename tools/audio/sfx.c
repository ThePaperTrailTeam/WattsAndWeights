// Watts & Weights sound effects. GPL-3.0. Original work.
#include "dsp.h"

// One mode is one tone of a struck object: frequency, time to fall by 60 dB, level.
typedef struct { double hz, t60, g; } Mode;
#define COUNT(a) ((int)(sizeof(a) / sizeof *(a)))
static double sec(double s) { return s * SR; }

static void strike(Buf *b, double t, const Mode *m, int n, double tune, double v, double attack_ms, double pan) {
	for (int k = 0; k < n; k++) {
		double hz = m[k].hz * tune;
		if (hz > 18000) continue;
		for (int i = 0; i < (int)(m[k].t60 * 1.3 * SR); i++) {
			double s = (double)i / SR;
			put_pan(b, (long)sec(t) + i, v * m[k].g * sin(TAU * hz * s) * exp(-6.9 * s / m[k].t60) * smooth(s * 1000 / attack_ms), pan);
		}
	}
}
static void noise_hit(Buf *b, double t, double hz, double q, double t60, double v, double attack_ms, double pan, Rng *r) {
	Svf f = {0};
	for (int i = 0; i < (int)(t60 * 1.3 * SR); i++) {
		double s = (double)i / SR;
		svf(&f, bip(r), hz, q);
		put_pan(b, (long)sec(t) + i, v * f.bp * exp(-6.9 * s / t60) * smooth(s * 1000 / attack_ms), pan);
	}
}
static void thump(Buf *b, double t, double from, double to, double t60, double v) {
	double ph = 0;
	for (int i = 0; i < (int)(t60 * 1.3 * SR); i++) {
		double s = (double)i / SR;
		ph += (to + (from - to) * exp(-s / 0.02)) / SR;
		double x = v * tanh(1.6 * sin(TAU * ph)) * exp(-6.9 * s / t60) * smooth(s / 0.0015);
		put(b, (long)sec(t) + i, x, x);
	}
}
// A soft bell from FM. It has the color of the keys in the music.
static void bell(Buf *b, double t, double m, double t60, double v, double index, double pan) {
	double hz = midi_hz(m);
	for (int i = 0; i < (int)(t60 * 1.2 * SR); i++) {
		double s = (double)i / SR;
		double x = sin(TAU * hz * s + index * exp(-s / 0.25) * sin(TAU * hz * 1.001 * s)) + 0.10 * index * exp(-s / 0.07) * sin(TAU * hz * 5.02 * s);
		put_pan(b, (long)sec(t) + i, v * x * exp(-6.9 * s / t60) * smooth(s / 0.004), pan);
	}
}
static void soft_clip(Buf *b, double drive) {
	for (int i = 0; i < b->n; i++) { b->l[i] = tanh(b->l[i] * drive); b->r[i] = tanh(b->r[i] * drive); }
}
static void room(Buf *b, double size, double rt, double damp, double g) {
	Buf w = reverb(b, size, rt, damp, 200, 4);
	mix(b, &w, g); buf_free(&w);
}

// One fan. The speed curve is 1 at the normal speed. The blade tone is A2 at that speed.
#define BLADES 7
#define BLADE_HZ 110.0
typedef double (*Curve)(double t, double p);
static void fan(Buf *b, double t0, Curve speed, double p, double tune, double v, double pan, Rng *r) {
	double ph = rnd(r);
	Svf f = {0}, g = {0}, h = {0};
	long start = (long)sec(t0);
	int passes = b->loop ? 2 : 1;
	double *w = malloc(sizeof(double) * (size_t)b->n);
	for (int i = 0; i < b->n; i++) w[i] = bip(r);
	for (int pass = 0; pass < passes; pass++) for (long i = start; i < b->n; i++) {
		double s = (double)(i - start) / SR, sp = speed(s, p) * tune;
		if (!b->loop && sp <= 0) continue;
		ph += BLADE_HZ * sp / SR; if (ph >= BLADES) ph -= BLADES;
		double rot = TAU * ph / BLADES;
		// One blade is not equal to the others, so the sound beats one time in each turn.
		double blade = pow(0.5 + 0.5 * cos(TAU * ph), 3) * (1 + 0.25 * cos(rot));
		double x = w[i];
		svf(&f, x, 120 + 620 * sp, 0.55); svf(&g, x, 300 + 1900 * sp, 0.5); svf(&h, f.bp + 0.32 * g.bp, 60 + 3600 * sp, 0.6);
		double air = h.lp * (0.80 + 0.35 * blade);
		double tone = 0.10 * sin(TAU * ph) + 0.055 * sin(2 * TAU * ph + 1) + 0.022 * sin(3 * TAU * ph + 2) + 0.012 * sin(rot * 2);
		double out = v * (air * pow(sp, 1.5) + tone * pow(sp, 1.2)) * smooth(sp / 0.12);
		if (pass == passes - 1) put_pan(b, i, out, pan);
	}
	free(w);
}
static double one(double t, double p) { (void)t; (void)p; return 1; }
// p is the time in seconds until the fan stops.
static double run_down(double t, double p) { double x = 1 - t / p; return x <= 0 ? 0 : pow(x, 1.4); }
static double run_up(double t, double p) { return t < 0 ? 0 : 1.12 * (1 - exp(-t / p)) - 0.12 * smooth((t - 1.6) / 1.2); }

static const Mode PLASTIC[] = {{310, .060, .5}, {742, .045, .7}, {1630, .028, .6}, {2710, .018, .45}, {4350, .011, .3}};
static const Mode LATCH[] = {{980, .030, .5}, {2240, .030, .8}, {3480, .022, .6}, {5900, .014, .4}};
static const Mode BOARD[] = {{148, .13, 1}, {231, .10, .6}, {402, .07, .3}};
static const Mode STEEL[] = {{212, .22, .8}, {523, .16, .6}, {1187, .11, .55}, {1963, .08, .5}, {3121, .055, .45}, {4817, .035, .35}, {7350, .02, .25}};
static const Mode WOOD[] = {{176, .11, 1}, {391, .07, .5}, {803, .03, .2}};

// --- The effects ---
static void part_place(Buf *b, int k, Rng *r) {
	static const double tune[3] = {1.0, 1.05, 0.955}, gap[3] = {.052, .046, .058};
	noise_hit(b, 0, 2600, .8, .03, .30, .4, 0, r);
	strike(b, 0, PLASTIC, COUNT(PLASTIC), tune[k], .28, .4, 0);
	// The latch closes, and the board under it answers.
	double t = gap[k];
	noise_hit(b, t, 3800, .9, .022, .5, .2, 0, r);
	strike(b, t, LATCH, COUNT(LATCH), tune[k] * 1.01, .42, .2, 0);
	strike(b, t, BOARD, COUNT(BOARD), tune[k], .60, 1, 0);
	room(b, .35, .22, 5000, .16);
}
static void part_refuse(Buf *b, int k, Rng *r) {
	(void)k;
	strike(b, 0, WOOD, COUNT(WOOD), 1.12, .7, 1.5, 0); noise_hit(b, 0, 700, .7, .04, .25, 1, 0, r);
	strike(b, .125, WOOD, COUNT(WOOD), .84, .8, 1.5, 0); noise_hit(b, .125, 520, .7, .05, .25, 1, 0, r);
	room(b, .35, .22, 2500, .14);
}
static void button(Buf *b, int k, Rng *r) {
	static const double tune[3] = {1.0, 1.06, .95};
	static const Mode key[] = {{420, .030, .6}, {1240, .020, .8}, {2650, .012, .4}};
	noise_hit(b, 0, 2300, .9, .014, .28, .4, 0, r);
	strike(b, 0, key, COUNT(key), tune[k], .5, .5, 0);
}
static void purchase(Buf *b, int k, Rng *r) {
	(void)k;
	bell(b, 0, 69, .45, .30, 1.1, -.15); bell(b, .095, 74, .75, .36, 1.1, .15);
	// A cardboard box lands on the bench.
	strike(b, .30, WOOD, COUNT(WOOD), .72, .55, 3, 0); noise_hit(b, .30, 480, .5, .12, .45, 3, 0, r); noise_hit(b, .345, 900, .6, .06, .16, 3, 0, r);
	room(b, .6, .5, 3500, .22);
}
static void pc_start(Buf *b, int k, Rng *r) {
	(void)k;
	strike(b, 0, PLASTIC, COUNT(PLASTIC), .9, .35, .3, 0); noise_hit(b, 0, 1900, .8, .02, .35, .3, 0, r);
	strike(b, .16, LATCH, COUNT(LATCH), .62, .28, .3, .1); thump(b, .16, 90, 62, .16, .22);
	fan(b, .22, run_up, .62, 1.0, .30, -.45, r); fan(b, .34, run_up, .75, .93, .26, .4, r); fan(b, .50, run_up, .5, 1.19, .16, .05, r);
	// The lights come on in order. The last note is the glow of the screen.
	static const double note[5] = {62, 69, 72, 76, 81};
	for (int i = 0; i < 5; i++) bell(b, 1.05 + .27 * i, note[i], 1.6 + .25 * i, .10 + .008 * i, .8, -.5 + .25 * i);
	for (int i = 0; i < 4; i++) {
		static const double pad[4] = {50, 57, 65, 72};
		for (int j = (int)sec(1.9); j < b->n; j++) {
			double s = (double)j / SR - 1.9, e = smooth(s / 1.1) * smooth((3.6 - s) / 2.0), hz = midi_hz(pad[i]);
			put(b, j, .045 * e * (sin(TAU * hz * .9985 * s) + .25 * sin(2 * TAU * hz * s)), .045 * e * (sin(TAU * hz * 1.0015 * s) + .25 * sin(2 * TAU * hz * 1.001 * s)));
		}
	}
	// The fans go down here, because the fan loop of the game takes their place.
	for (int i = 0; i < b->n; i++) { double e = smooth((5.6 - (double)i / SR) / 2.2); b->l[i] *= e; b->r[i] *= e; }
	room(b, .9, .8, 4000, .20);
}
static void fan_loop(Buf *b, int k, Rng *r) {
	(void)k;
	fan(b, 0, one, 0, 1, .5, 0, r);
	filter_buf(b, HP, 50, .707);
}
static void breaker_trip(Buf *b, int k, Rng *r) {
	(void)k;
	// The spring releases. The bar hits the case 7 ms later. The case sends the hit into the wall.
	noise_hit(b, 0, 4200, .7, .018, 1.3, .08, 0, r);
	strike(b, 0, LATCH, COUNT(LATCH), .8, .9, .1, 0);
	noise_hit(b, .007, 1500, .5, .05, 2.2, .1, 0, r);
	strike(b, .007, STEEL, COUNT(STEEL), .82, 1.25, .12, 0);
	strike(b, .007, BOARD, COUNT(BOARD), .8, 1.5, .5, 0); thump(b, .007, 150, 52, .20, 1.5);
	strike(b, .041, LATCH, COUNT(LATCH), .55, .35, .2, .1);
	soft_clip(b, .9);
	room(b, .55, .42, 3500, .30);
	// Four fans stop, each in its own time. The last one is slow enough to count its blades.
	static const double stop[4] = {1.5, 1.9, 2.3, 2.9}, tune[4] = {1.0, .93, 1.12, .86}, pan[4] = {-.6, .5, .15, -.2};
	Buf f = buf_new(b->n, 0);
	for (int i = 0; i < 4; i++) fan(&f, 0, run_down, stop[i], tune[i], .40, pan[i], r);
	for (int i = 0; i < b->n; i++) { double e = smooth(i / sec(.03)); f.l[i] *= e; f.r[i] *= e; }
	mix(b, &f, 1); buf_free(&f);
	// Then there is silence. Each sample after 3.1 seconds is zero.
	for (int i = 0; i < b->n; i++) { double e = smooth((3.1 - (double)i / SR) / .5); b->l[i] *= e; b->r[i] *= e; }
}
static void breaker_reset(Buf *b, int k, Rng *r) {
	(void)k;
	strike(b, 0, LATCH, COUNT(LATCH), .7, .25, .4, 0); noise_hit(b, 0, 1700, .7, .03, .3, .5, 0, r);
	double t = .13;
	noise_hit(b, t, 1300, .6, .045, 1.0, .2, 0, r); strike(b, t, STEEL, COUNT(STEEL), .7, .55, .3, 0);
	strike(b, t, BOARD, COUNT(BOARD), .9, .9, .8, 0); thump(b, t, 110, 58, .18, .8);
	soft_clip(b, .75);
	// The power comes back: a short mains hum.
	for (int i = 0; i < (int)sec(1.1); i++) {
		double s = (double)i / SR, e = smooth(s / .06) * exp(-s / .28) * smooth((1.1 - s) / .3);
		double x = .10 * e * (sin(TAU * 100 * s) + .5 * sin(TAU * 200 * s) + .25 * sin(TAU * 300 * s) + .1 * sin(TAU * 500 * s));
		put(b, (long)sec(t + .02) + i, x, x);
	}
	room(b, .55, .42, 3500, .24);
}
static void training_done(Buf *b, int k, Rng *r) {
	(void)k; (void)r;
	// Four notes that rise, and a warm chord under the last one. It ends on F, the bright side of D minor.
	bell(b, 0, 69, 1.4, .24, 1.0, -.35); bell(b, .20, 74, 1.4, .24, 1.0, -.1); bell(b, .40, 72, 1.6, .24, 1.0, .15); bell(b, .80, 77, 2.8, .30, .9, .1);
	bell(b, .80, 53, 2.8, .16, .5, 0); bell(b, .815, 60, 2.6, .12, .6, -.3); bell(b, .83, 64, 2.6, .11, .6, .3); bell(b, .845, 67, 2.4, .10, .6, 0);
	room(b, 1.1, 1.8, 4200, .38);
}
static void money(Buf *b, int k, Rng *r) {
	// A short grace note goes to D each time, so it agrees with the music.
	static const double grace[3] = {81, 84, 88};
	static const Mode bar[] = {{1, .20, 1}, {2.01, .09, .22}, {3.93, .05, .22}, {9.2, .02, .08}};
	strike(b, 0, bar, COUNT(bar), midi_hz(grace[k]), .28, 1.2, -.1);
	strike(b, .062, bar, COUNT(bar), midi_hz(86), .42, 1.2, .1);
	noise_hit(b, .062, 5200, 1.5, .02, .05, .5, 0, r);
	room(b, .5, .35, 5000, .16);
}

typedef struct { const char *name; void (*make)(Buf *, int, Rng *); double secs; int ch, takes, loop; double lufs; } Fx;
// lufs is the loudest 400 ms from two speakers. A meter shows a mono file 3 dB lower.
// A short sound is measured with silence around it.
static const Fx FX[] = {
	{"part_place", part_place, .40, 1, 3, 0, -25}, {"part_refuse", part_refuse, .50, 1, 1, 0, -24},
	{"button", button, .08, 1, 3, 0, -33}, {"purchase", purchase, 1.4, 2, 1, 0, -22},
	{"pc_start", pc_start, 6.0, 2, 1, 0, -21}, {"fan_loop", fan_loop, 14.0, 1, 1, 1, -30},
	{"breaker_trip", breaker_trip, 4.0, 2, 1, 0, -14}, {"breaker_reset", breaker_reset, 1.6, 2, 1, 0, -20},
	{"training_done", training_done, 4.8, 2, 1, 0, -21}, {"money", money, .45, 1, 3, 0, -27},
};
int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: sfx OUTPUT_DIRECTORY\n"); return 2; }
	for (int k = 0; k < COUNT(FX); k++) for (int t = 0; t < FX[k].takes; t++) {
		const Fx *x = &FX[k];
		Rng r = {9000 + (uint64_t)(k * 16 + t)};
		Buf b = buf_new((int)lrint(sec(x->secs)), x->loop);
		x->make(&b, t, &r);
		if (x->ch == 1) for (int i = 0; i < b.n; i++) b.l[i] = b.r[i] = .5 * (b.l[i] + b.r[i]);
		if (!x->loop) for (int i = 0; i < b.n; i++) { double e = smooth((b.n - 1 - i) / (.15 * b.n)); b.l[i] *= e; b.r[i] *= e; }
		gain(&b, db(x->lufs - loudness(&b, 1)));
		if (peak(&b) > db(-1.5)) fprintf(stderr, "note: %s peak %.2f dB\n", x->name, 20 * log10(peak(&b)));
		char path[2048];
		if (x->takes > 1) snprintf(path, sizeof path, "%s/%s_%d.wav", argv[1], x->name, t + 1);
		else snprintf(path, sizeof path, "%s/%s.wav", argv[1], x->name);
		write_wav(path, &b, x->ch);
		buf_free(&b);
	}
	return 0;
}
