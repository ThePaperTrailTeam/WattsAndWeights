// Watts & Weights sound effects. GPL-3.0. Original work.
#include "vorbis.h"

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


// --- The roll-up door of the garage ---
// The door has 18 slats. Each slat makes one hit when it goes over the roller.
#define SLATS 18
#define DOOR_SECONDS 2.4
// The low tones of the sheet and the thumps are D and A, so the door agrees with the music.
// The high tones are not in tune, and each slat has its own tone, so the door is a noise and not a melody.
static const Mode SLAT[] = {{146.8, .11, .30}, {220.0, .09, .22}, {293.7, .07, .20}, {466, .05, .26}, {811, .04, .30},
	{1370, .032, .34}, {2290, .026, .42}, {3460, .020, .40}, {5120, .015, .30}, {7300, .011, .18}};
static const Mode SHEET[] = {{73.4, .50, 1}, {110.0, .42, .6}, {146.8, .36, .5}, {220.0, .26, .28}, {331, .18, .16}, {512, .12, .10}};
static const Mode BAR[] = {{98, .20, .8}, {196, .16, .6}, {417, .10, .5}, {905, .07, .45}, {1640, .05, .35}, {2870, .03, .25}};
// The speed of the door at a part of its motion, from 0 to 1. The area below each curve is 1.
// Up: a quick start and a slow, soft end. Down: the door falls faster and faster.
static double door_up(double x) { return 1.3184 * smooth(x / .16) * (1 - .85 * smooth((x - .62) / .38)); }
static double door_down(double x) { return .30 + 1.40 * x; }
// One slat hits the guide on the left and on the right. v2 is the high part of the hit.
static void slat(Buf *b, double t, double tune, double v, Rng *r) {
	double side = bip(r) * .003;
	for (int k = 0; k < 2; k++) {
		double at = t + (k ? fabs(side) : 0), pan = (k ? -1 : 1) * (side < 0 ? -.6 : .6), g = v * (k ? .7 : 1) * (.85 + .3 * rnd(r));
		strike(b, at, SLAT, COUNT(SLAT), tune * (1 + .012 * bip(r)), g, .5, pan);
		noise_hit(b, at, 3000 * tune, .7, .026, .8 * g, .4, pan, r);
	}
}
// The slats, the loose guides, and the roller. The result is the time of each slat.
static void door_motion(Buf *b, double t0, double secs, double (*speed)(double), int up, double *hits, Rng *r) {
	int n = (int)sec(secs), next = 0;
	double pos = 0, phase = 0;
	Svf low = {0}, rub = {0}, hi = {0}, hiss = {0}, ring = {0};
	for (int i = 0; i < n; i++) {
		double x = (double)i / n, v = speed(x);
		pos += v / n;
		// The part of the door that hangs is the part that sounds. A short part has a higher tone.
		double hang = up ? 1 - pos : pos, tune = 1.10 - .16 * hang;
		if (next < SLATS && pos >= (next + .5) / SLATS) {
			double t = t0 + (double)i / SR + .004 * bip(r);
			// A worn door: no two slats are equal, and two of them are bent.
			double g = (next == 5 || next == 12 ? 1.4 : 1) * (.8 + .4 * rnd(r)) * (.7 + .3 * fmin(v, 1.2));
			slat(b, t, tune * (1 + .03 * bip(r)), .30 * g, r);
			hits[next++] = t;
		}
		// The roller: a low rumble. The bearing rubs one time in each turn, 3.5 turns in all.
		svf(&low, bip(r), 95, .9); svf(&rub, bip(r), 540 * tune, 3.0);
		phase = 3.5 * pos;
		double turn = pow(.5 + .5 * cos(TAU * phase), 4);
		// The slats rub in the guides: a metal hiss that is always there while the door moves.
		svf(&hiss, bip(r), 2100 * tune, .55); svf(&ring, hiss.bp, 1250 * tune, 2.2);
		double y = v * (.50 * low.lp + .050 * rub.bp * (.4 + turn) + .055 * (hiss.bp + .8 * ring.bp) * (.7 + .3 * turn));
		// The guides: many small ticks between the slats, much weaker than a slat.
		svf(&hi, rnd(r) < 90.0 * v / SR ? bip(r) * 40 : 0, 2600, 1.2);
		double tick = .014 * hi.bp * v;
		put(b, (long)sec(t0) + i, y + tick * (.6 + .4 * sin(TAU * 3.1 * x)), y + tick * (.6 - .4 * sin(TAU * 3.1 * x)));
	}
}
static double DOOR_HITS[2][SLATS];
static void door_open(Buf *b, int k, Rng *r) {
	(void)k;
	// 0.00 s: the latch. The handle turns and the bolt comes out.
	strike(b, 0, LATCH, COUNT(LATCH), .62, .45, .2, .2); strike(b, 0, BAR, COUNT(BAR), 1.5, .30, .3, .2);
	noise_hit(b, 0, 2100, .8, .03, .5, .2, .2, r); noise_hit(b, .035, 1500, 1.5, .09, .10, 12, .2, r);
	strike(b, .105, LATCH, COUNT(LATCH), .5, .22, .3, .25);
	// 0.18 s: the door starts. It comes free with a low shake.
	strike(b, .18, SHEET, COUNT(SHEET), 1, .16, 4, 0); thump(b, .18, 95, 55, .14, .22);
	door_motion(b, .18, 1.4, door_up, 1, DOOR_HITS[0], r);
	// 1.58 s: the soft stop on the rubber at the top. The sheet shakes and three slats settle.
	thump(b, 1.58, 120, 73.4, .20, .30); noise_hit(b, 1.58, 260, .6, .09, .40, 3, 0, r);
	strike(b, 1.58, SHEET, COUNT(SHEET), 1.5, .17, 3, 0);
	static const double after[3] = {.075, .165, .285};
	for (int i = 0; i < 3; i++) slat(b, 1.58 + after[i], 1.12 + .02 * i, .10 / (i + 1), r);
	soft_clip(b, 1.4);
	room(b, .8, .55, 3200, .20);
}
static void door_close(Buf *b, int k, Rng *r) {
	(void)k;
	// 0.00 s: a hand pulls the door. 0.10 s: the door starts.
	strike(b, 0, BAR, COUNT(BAR), 1.5, .22, .5, -.2); noise_hit(b, 0, 1700, .8, .03, .28, .4, -.2, r);
	strike(b, .10, SHEET, COUNT(SHEET), 1.5, .12, 4, 0);
	door_motion(b, .10, 1.3, door_down, 0, DOOR_HITS[1], r);
	// 1.40 s: the bar at the bottom hits the ground. All slats close up.
	double t = 1.40;
	thump(b, t, 140, 55, .34, 1.5); noise_hit(b, t, 330, .5, .10, 1.6, .5, 0, r); noise_hit(b, t, 1400, .6, .04, .7, .2, 0, r);
	strike(b, t, BAR, COUNT(BAR), 1, .8, .3, 0); strike(b, t, SHEET, COUNT(SHEET), 1, .9, 1.5, 0);
	for (int i = 0; i < 9; i++) slat(b, t + .018 + .25 * pow((i + rnd(r)) / 9, 1.6), .95 + .02 * i, .22 * exp(-i / 3.0), r);
	// 1.72 s: the latch falls into its place.
	strike(b, t + .32, LATCH, COUNT(LATCH), .58, .32, .2, .2); noise_hit(b, t + .32, 1900, .8, .025, .3, .2, .2, r);
	soft_clip(b, 1.2);
	room(b, .8, .55, 3200, .22);
}

// --- The night outside the garage: weak wind, a far road, and the hum of the lamp ---
#define NIGHT_SECONDS 40
// A slow curve from -1 to 1 that has full cycles in the loop.
static double slow(const double *phase, int count, int first, double x) {
	double y = 0, sum = 0;
	for (int k = 0; k < count; k++) { y += sin(TAU * ((first + k) * x + phase[k])) / (k + 1); sum += 1.0 / (k + 1); }
	return y / sum;
}
static void night_loop(Buf *b, int k, Rng *r) {
	(void)k;
	int n = b->n;
	double ph[4][6];
	for (int a = 0; a < 4; a++) for (int c = 0; c < 6; c++) ph[a][c] = rnd(r);
	// Three cars go by on the far road: time, length, level, and direction.
	static const double car[3][4] = {{5.5, 2.6, 1.0, 1}, {19.0, 3.4, .65, -1}, {31.5, 2.2, .8, 1}};
	Svf wl = {0}, wr = {0}, al = {0}, ar = {0}, rl = {0}, rr = {0}, r2l = {0}, r2r = {0}, cl = {0}, cr = {0}, c2l = {0}, c2r = {0}, bz = {0};
	Rng start = *r;
	// The filters go around the loop two times, with the same noise. The second time is the result.
	for (int pass = 0; pass < 2; pass++) {
		*r = start;
		for (int i = 0; i < n; i++) {
			double x = (double)i / n, s = (double)i / SR;
			double both = bip(r), nl = .6 * both + .8 * bip(r), nr = .6 * both + .8 * bip(r);
			// Wind: the gusts are slow, and the tone of the air goes up with them.
			double gust = .5 + .5 * slow(ph[0], 6, 1, x), g = .25 + .75 * gust * gust;
			double hz = 210 + 330 * gust + 60 * slow(ph[1], 5, 3, x);
			svf(&wl, nl, hz, .75); svf(&wr, nr, hz * 1.07, .75);
			svf(&al, nl, 1700 + 900 * gust, .6); svf(&ar, nr, 1800 + 900 * gust, .6);
			double left = g * (.36 * wl.bp + .026 * g * al.bp), right = g * (.36 * wr.bp + .026 * g * ar.bp);
			// Road: a low sound that is always there.
			double m1 = bip(r), m2 = bip(r), far = .8 + .2 * slow(ph[2], 4, 2, x);
			svf(&rl, m1, 120, .6); svf(&r2l, rl.lp, 170, .6); svf(&rr, m2, 120, .6); svf(&r2r, rr.lp, 170, .6);
			left += 1.5 * far * r2l.lp; right += 1.5 * far * r2r.lp;
			// Cars: each one is a slow rise and fall of a soft noise that moves across.
			double level = 0, pan = 0, tone = 0;
			for (int c = 0; c < 3; c++) {
				double d = s - car[c][0];
				d -= NIGHT_SECONDS * round(d / NIGHT_SECONDS);
				double e = car[c][2] * exp(-.5 * d * d / (car[c][1] * car[c][1]));
				level += e; pan += e * car[c][3] * tanh(d / car[c][1]) * .6; tone += e * (1 - .25 * tanh(d / car[c][1]));
			}
			double c1 = bip(r), c2 = bip(r), chz = 230 + 260 * tone;
			svf(&cl, c1, chz, .5); svf(&c2l, cl.lp, chz * 1.4, .6); svf(&cr, c2, chz, .5); svf(&c2r, cr.lp, chz * 1.4, .6);
			double p = level > 1e-9 ? clampd(pan / level, -1, 1) : 0;
			left += .55 * level * c2l.lp * (1 - .5 * p); right += .55 * level * c2r.lp * (1 + .5 * p);
			// Lamp: a hum on G, which has D as its third tone, and a weak buzz. It is a little to the right.
			double flick = 1 + .06 * slow(ph[3], 6, 9, x), hum = 0;
			static const double part[6] = {1, .55, .40, .16, .10, .05};
			for (int h = 0; h < 6; h++) hum += part[h] * sin(TAU * 98.0 * (h + 1) * s + h * 1.3);
			svf(&bz, bip(r), 3100, 2.5);
			double lamp = flick * (.038 * hum + .007 * bz.bp * pow(fabs(sin(M_PI * 98.0 * s)), 6));
			left += .75 * lamp; right += 1.25 * lamp;
			if (pass) { b->l[i] = left; b->r[i] = right; }
		}
	}
	filter_buf(b, HP, 38, .707);
}

typedef struct { const char *name; void (*make)(Buf *, int, Rng *); double secs; int ch, takes, loop; double lufs; } Fx;
// lufs is the loudest 400 ms from two speakers. A meter shows a mono file 3 dB lower.
// A short sound is measured with silence around it. The night is the loudness of the full loop.
static const Fx FX[] = {
	{"part_place", part_place, .40, 1, 3, 0, -25}, {"part_refuse", part_refuse, .50, 1, 1, 0, -24},
	{"button", button, .08, 1, 3, 0, -33}, {"purchase", purchase, 1.4, 2, 1, 0, -22},
	{"pc_start", pc_start, 6.0, 2, 1, 0, -21}, {"fan_loop", fan_loop, 14.0, 1, 1, 1, -30},
	{"breaker_trip", breaker_trip, 4.0, 2, 1, 0, -14}, {"breaker_reset", breaker_reset, 1.6, 2, 1, 0, -20},
	{"training_done", training_done, 4.8, 2, 1, 0, -21}, {"money", money, .45, 1, 3, 0, -27},
	{"door_open", door_open, DOOR_SECONDS, 2, 1, 0, -19}, {"door_close", door_close, DOOR_SECONDS, 2, 1, 0, -18},
	{"night_loop", night_loop, NIGHT_SECONDS, 2, 1, 1, -32},
};
int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: sfx OUTPUT_DIRECTORY [FILE_FOR_THE_SLAT_TIMES]\n"); return 2; }
	for (int k = 0; k < COUNT(FX); k++) for (int t = 0; t < FX[k].takes; t++) {
		const Fx *x = &FX[k];
		Rng r = {9000 + (uint64_t)(k * 16 + t)};
		Buf b = buf_new((int)lrint(sec(x->secs)), x->loop);
		x->make(&b, t, &r);
		if (x->ch == 1) for (int i = 0; i < b.n; i++) b.l[i] = b.r[i] = .5 * (b.l[i] + b.r[i]);
		if (!x->loop) for (int i = 0; i < b.n; i++) { double e = smooth((b.n - 1 - i) / (.15 * b.n)); b.l[i] *= e; b.r[i] *= e; }
		int night = x->make == night_loop;
		gain(&b, db(x->lufs - loudness(&b, !night)));
		if (peak(&b) > db(-1.5)) fprintf(stderr, "note: %s peak %.2f dB\n", x->name, 20 * log10(peak(&b)));
		char path[2048];
		if (x->takes > 1) snprintf(path, sizeof path, "%s/%s_%d.wav", argv[1], x->name, t + 1);
		else snprintf(path, sizeof path, "%s/%s.wav", argv[1], x->name);
		if (night) {
			// The night is long, so it is an Ogg file. The encoder writes the loop as a circle.
			snprintf(path, sizeof path, "%s/%s.ogg", argv[1], x->name);
			write_ogg(path, &b, 11, 22, 12, 105, "Night outside the garage");
		} else write_wav(path, &b, x->ch);
		buf_free(&b);
	}
	if (argc > 2) {
		// The time of each slat, for the check.
		FILE *f = fopen(argv[2], "w");
		if (!f) { perror(argv[2]); return 1; }
		for (int d = 0; d < 2; d++) {
			fprintf(f, d ? "door_close" : "door_open");
			for (int i = 0; i < SLATS; i++) fprintf(f, " %.4f", DOOR_HITS[d][i]);
			fprintf(f, "\n");
		}
		fclose(f);
	}
	return 0;
}
