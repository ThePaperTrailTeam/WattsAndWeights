// A small Ogg Vorbis encoder for loops. GPL-3.0. Written from the public Vorbis I specification.
// The "vorbis" encoder in FFmpeg damages the right channel of a wide sound, so this file replaces it.
// It uses one block size, no channel coupling, and code lengths that come from the sound itself.
// A loop buffer is a circle: the blocks at the loop point read past the end into the start.
#ifndef VORBIS_H
#define VORBIS_H
#include "dsp.h"
#include <complex.h>

typedef struct { uint8_t *d; size_t bits, cap; } Bits;
static void bit(Bits *b, int v) {
	if (b->bits / 8 >= b->cap) {
		size_t c = b->cap ? b->cap * 2 : 4096;
		b->d = realloc(b->d, c); memset(b->d + b->cap, 0, c - b->cap); b->cap = c;
	}
	if (v) b->d[b->bits / 8] |= (uint8_t)(1 << (b->bits % 8));
	b->bits++;
}
static void bits(Bits *b, uint64_t v, int n) { for (int i = 0; i < n; i++) bit(b, (int)(v >> i) & 1); }
static void bits_text(Bits *b, const char *s) { for (; *s; s++) bits(b, (uint8_t)*s, 8); }

// --- Ogg pages ---
typedef struct { FILE *f; uint32_t serial, seq; uint8_t seg[255], *body; int segs; size_t len, cap; } Ogg;
static void ogg_page(Ogg *o, int64_t granule, int flags) {
	uint8_t h[27 + 255] = "OggS";
	h[5] = (uint8_t)flags;
	for (int i = 0; i < 8; i++) h[6 + i] = (uint8_t)((uint64_t)granule >> (8 * i));
	for (int i = 0; i < 4; i++) { h[14 + i] = (uint8_t)(o->serial >> (8 * i)); h[18 + i] = (uint8_t)(o->seq >> (8 * i)); }
	h[26] = (uint8_t)o->segs; memcpy(h + 27, o->seg, (size_t)o->segs);
	uint32_t crc = 0;
	size_t hl = 27 + (size_t)o->segs;
	for (size_t i = 0; i < hl + o->len; i++) {
		crc ^= (uint32_t)(i < hl ? h[i] : o->body[i - hl]) << 24;
		for (int k = 0; k < 8; k++) crc = crc & 0x80000000u ? (crc << 1) ^ 0x04c11db7u : crc << 1;
	}
	for (int i = 0; i < 4; i++) h[22 + i] = (uint8_t)(crc >> (8 * i));
	fwrite(h, hl, 1, o->f); fwrite(o->body, o->len, 1, o->f);
	o->seq++; o->segs = 0; o->len = 0;
}
static int ogg_need(const Bits *p) { return (int)((p->bits + 7) / 8 / 255) + 1; }
static void ogg_packet(Ogg *o, Bits *p) {
	size_t n = (p->bits + 7) / 8;
	if (o->segs + ogg_need(p) > 255) { fprintf(stderr, "packet too large\n"); exit(1); }
	if (o->len + n > o->cap) { o->cap = (o->len + n) * 2; o->body = realloc(o->body, o->cap); }
	if (n) memcpy(o->body + o->len, p->d, n);
	o->len += n;
	for (size_t k = n; ; k -= 255) { o->seg[o->segs++] = (uint8_t)(k < 255 ? k : 255); if (k < 255) break; }
	memset(p->d, 0, p->cap); p->bits = 0;
}

// --- Codebooks ---
typedef struct { int dim, n, levels; double min, delta; long *count; int *len; uint32_t *code; } Book;
static Book book_new(int dim, int n, int levels, double min, double delta) {
	Book b = {dim, n, levels, min, delta, malloc(sizeof(long) * (size_t)n), calloc((size_t)n, sizeof(int)), calloc((size_t)n, 4)};
	for (int i = 0; i < n; i++) b.count[i] = 1;
	return b;
}
static void book_build(Book *b) {
	int n = b->n, *up = calloc((size_t)(2 * n), sizeof(int));
	long *w = calloc((size_t)(2 * n), sizeof(long));
	char *used = calloc((size_t)(2 * n), 1);
	for (int i = 0; i < n; i++) w[i] = b->count[i];
	for (int k = n; k < 2 * n - 1; k++) {
		int a[2] = {-1, -1};
		for (int h = 0; h < 2; h++) {
			for (int i = 0; i < k; i++) if (!used[i] && (a[h] < 0 || w[i] < w[a[h]])) a[h] = i;
			used[a[h]] = 1; up[a[h]] = k;
		}
		w[k] = w[a[0]] + w[a[1]];
	}
	for (int i = 0; i < n; i++) {
		for (int k = i; k != 2 * n - 2; k = up[k]) b->len[i]++;
		if (b->len[i] > 32) { fprintf(stderr, "code too long\n"); exit(1); }
	}
	// Give each entry the lowest free code, as the specification says.
	uint32_t avail[33] = {0};
	for (int i = 0; i < n; i++) {
		int L = b->len[i], z = L;
		if (i == 0) { b->code[0] = 0; for (int k = 1; k <= L; k++) avail[k] = 1u << (32 - k); continue; }
		while (z > 0 && !avail[z]) z--;
		if (!z) { fprintf(stderr, "bad code tree\n"); exit(1); }
		uint32_t c = avail[z]; avail[z] = 0; b->code[i] = c;
		for (int y = L; y > z; y--) avail[y] = c + (1u << (32 - y));
	}
	free(up); free(w); free(used);
}
static void book_put(Bits *p, const Book *b, int e) { for (int i = 0; i < b->len[e]; i++) bit(p, (b->code[e] >> (31 - i)) & 1); }
static uint32_t float32(double v) {
	uint32_t m = (uint32_t)fabs(v);  // Only whole numbers are necessary here.
	return (v < 0 ? 0x80000000u : 0) | (788u << 21) | m;
}
static void book_write(Bits *p, const Book *b) {
	bits(p, 0x564342, 24); bits(p, (uint64_t)b->dim, 16); bits(p, (uint64_t)b->n, 24); bits(p, 0, 2);
	for (int i = 0; i < b->n; i++) bits(p, (uint64_t)b->len[i] - 1, 5);
	if (!b->levels) { bits(p, 0, 4); return; }
	bits(p, 1, 4); bits(p, float32(b->min), 32); bits(p, float32(b->delta), 32);
	bits(p, 7, 4); bits(p, 0, 1);
	for (int i = 0; i < b->levels; i++) bits(p, (uint64_t)i, 8);
}

// --- Floor: a curve of straight lines in dB. Here it is the size of one quantizer step. ---
#define POSTS 30
#define FRANGE 128
static int rp(int x0, int x1, int y0, int y1, int x) {
	int dy = y1 - y0, off = abs(dy) * (x - x0) / (x1 - x0);
	return dy < 0 ? y0 - off : y0 + off;
}
static void neighbors(const int *X, int i, int *lo, int *hi) {
	*lo = 0; *hi = 1;
	for (int j = 0; j < i; j++) {
		if (X[j] < X[i] && X[j] > X[*lo]) *lo = j;
		if (X[j] > X[i] && X[j] < X[*hi]) *hi = j;
	}
}
static double step_db(int y) { return (y * 2 - 255) * 0.5468750; }
// Input: wanted values y. Output: coded values, and the curve that the decoder makes.
static void floor_code(const int *X, const int *y, int *val, double *curve, int half) {
	int fin[POSTS], on[POSTS] = {1, 1}, order[POSTS];
	val[0] = fin[0] = y[0]; val[1] = fin[1] = y[1];
	for (int i = 2; i < POSTS; i++) {
		int lo, hi; neighbors(X, i, &lo, &hi);
		int pred = rp(X[lo], X[hi], fin[lo], fin[hi], X[i]), d = y[i] - pred;
		int room = pred < FRANGE - pred ? pred : FRANGE - pred;
		if (abs(d) <= 1) { val[i] = 0; fin[i] = pred; on[i] = 0; continue; }
		val[i] = d < 0 ? (d < -room ? room - d - 1 : -1 - 2 * d) : (d >= room ? d + room : 2 * d);
		fin[i] = y[i]; on[lo] = on[hi] = on[i] = 1;
	}
	for (int i = 0; i < POSTS; i++) order[i] = i;
	for (int i = 0; i < POSTS; i++) for (int j = i + 1; j < POSTS; j++)
		if (X[order[j]] < X[order[i]]) { int t = order[i]; order[i] = order[j]; order[j] = t; }
	int lx = 0, ly = fin[0] * 2;
	for (int k = 1; k < POSTS; k++) {
		int i = order[k];
		if (!on[i]) continue;
		int hx = X[i], hy = fin[i] * 2, dy = hy - ly, adx = hx - lx, base = dy / adx;
		int sy = dy < 0 ? base - 1 : base + 1, ady = abs(dy) - abs(base) * adx, err = 0, v = ly;
		for (int x = lx; x < hx; x++) {
			if (x > lx) { err += ady; if (err >= adx) { err -= adx; v += sy; } else v += base; }
			if (x < half) curve[x] = pow(10, (v - 255) * 0.5468750 / 20);
		}
		lx = hx; ly = hy;
	}
}

static void fft(double complex *x, int n) {
	for (int i = 1, j = 0; i < n; i++) {
		int b = n >> 1;
		for (; j & b; b >>= 1) j ^= b;
		j ^= b;
		if (i < j) { double complex t = x[i]; x[i] = x[j]; x[j] = t; }
	}
	for (int len = 2; len <= n; len <<= 1) {
		double complex w = cexp(-I * TAU / len);
		for (int i = 0; i < n; i += len) {
			double complex c = 1;
			for (int k = 0; k < len / 2; k++, c *= w) {
				double complex u = x[i + k], v = x[i + k + len / 2] * c;
				x[i + k] = u + v; x[i + k + len / 2] = u - v;
			}
		}
	}
}

#define PART 16
#define CLASSES 7
static int res_class(const int *q) {
	int m = 0;
	for (int i = 0; i < PART; i++) if (abs(q[i]) > m) m = abs(q[i]);
	return m == 0 ? 0 : m <= 1 ? 1 : m <= 2 ? 2 : m <= 4 ? 3 : m <= 10 ? 4 : m <= 30 ? 5 : 6;
}
// Book numbers: 0 floor, 1 classes, 2 to 6 for classes 1 to 5, 7 and 8 for class 6 (large and small part).
// p is null in the first pass, which only counts.
static void res_part(Bits *p, Book *bk, const int *q, int cls, int stage) {
	static const int num[CLASSES] = {0, 2, 3, 4, 5, 6, 7};
	if (!cls || (stage && cls != 6)) return;
	Book *b = &bk[num[cls] + stage];
	for (int i = 0; i < PART; i += b->dim) {
		int e = 0, mul = 1;
		for (int d = 0; d < b->dim; d++) {
			int v = q[i + d];
			if (cls == 6) { int big = (int)lrint(v / 61.0); v = stage ? v - 61 * big : big; }
			e += (v + b->levels / 2) * mul; mul *= b->levels;
		}
		if (p) book_put(p, b, e); else b->count[e]++;
	}
}

// snr_low and snr_high set the quality: signal to noise in dB in low and high bands.
static void write_ogg(const char *path, const Buf *b, int log2_block, double snr_low, double snr_high, uint32_t serial, const char *title) {
	int n = 1 << log2_block, half = n / 2, blocks = (b->n + half - 1) / half + 1, parts = half / PART;
	int X[POSTS] = {0, half}, sorted[POSTS + 1];
	// Posts are near each other in low bands and far apart in high bands.
	for (int i = 1; i <= POSTS - 2; i++) {
		int prev = i == 1 ? 0 : X[i], x = (int)(half * (pow(2, 8.0 * i / (POSTS - 1)) - 1) / 255);
		X[i + 1] = x <= prev ? prev + 1 : x;
	}
	sorted[0] = 0; for (int i = 2; i < POSTS; i++) sorted[i - 1] = X[i]; sorted[POSTS - 1] = half;
	Book bk[9] = {
		book_new(1, FRANGE, 0, 0, 0), book_new(2, CLASSES * CLASSES, 0, 0, 0),
		book_new(4, 81, 3, -1, 1), book_new(4, 625, 5, -2, 1), book_new(2, 81, 9, -4, 1), book_new(2, 441, 21, -10, 1),
		book_new(1, 61, 61, -30, 1), book_new(1, 61, 61, -1830, 61), book_new(1, 61, 61, -30, 1),
	};
	double *win = malloc(sizeof(double) * (size_t)n), *co = malloc(sizeof(double) * (size_t)half), *curve = malloc(sizeof(double) * (size_t)half);
	double complex *z = malloc(sizeof(*z) * (size_t)n);
	int *Q = malloc(sizeof(int) * (size_t)half * 2 * (size_t)blocks), *Y = malloc(sizeof(int) * POSTS * 2 * (size_t)blocks);
	for (int i = 0; i < n; i++) { double s = sin(M_PI * (i + 0.5) / n); win[i] = sin(M_PI / 2 * s * s); }
	long clip = 0;
	for (int k = 0; k < blocks; k++) for (int c = 0; c < 2; c++) {
		const double *x = c ? b->r : b->l;
		int *q = Q + (size_t)(k * 2 + c) * (size_t)half, *y = Y + (size_t)(k * 2 + c) * POSTS, want[POSTS];
		for (int i = 0; i < n; i++) {
			long t = (long)(k - 1) * half + i;
			if (b->loop) t = ((t % b->n) + b->n) % b->n;
			double v = t >= 0 && t < b->n ? x[t] * win[i] : 0;
			z[i] = v * cexp(-I * M_PI * i / n);
		}
		fft(z, n);
		for (int i = 0; i < half; i++) co[i] = 4.0 / n * creal(z[i] * cexp(-I * TAU / n * (0.5 + n / 4.0) * (i + 0.5)));
		for (int i = 0; i < POSTS; i++) {
			int s = i == 0 ? 0 : i == 1 ? POSTS - 1 : i - 1;
			int a = s ? sorted[s - 1] : 0, e = s < POSTS - 1 ? sorted[s + 1] : half;
			double p = 1e-20;
			for (int j = a; j < e; j++) p += co[j] * co[j];
			double hz = (double)X[i] / half * SR / 2, mixv = smooth(log2(fmax(hz, 500) / 500) / 4.5);
			double snr = snr_low + (snr_high - snr_low) * mixv;
			// The noise of a quantizer is 10.8 dB below its step.
			double d = 10 * log10(p / (e - a)) - snr + 10.8;
			d = fmax(d, -112);
			want[i] = (int)clampd(lrint((d / 0.5468750 + 255) / 2), 0, FRANGE - 1);
		}
		floor_code(X, want, y, curve, half);
		for (int i = 0; i < half; i++) {
			q[i] = (int)lrint(co[i] / curve[i]);
			if (abs(q[i]) > 1860) { q[i] = q[i] < 0 ? -1860 : 1860; clip++; }
		}
	}
	if (clip) { fprintf(stderr, "%s: %ld values out of range\n", path, clip); exit(1); }

	Ogg o = {fopen(path, "wb"), serial, 0, {0}, NULL, 0, 0, 0};
	if (!o.f) { perror(path); exit(1); }
	Bits p = {0};
	for (int pass = 0; pass < 2; pass++) {
		if (pass) {
			for (int i = 0; i < 9; i++) book_build(&bk[i]);
			bits(&p, 1, 8); bits_text(&p, "vorbis"); bits(&p, 0, 32); bits(&p, 2, 8); bits(&p, SR, 32);
			bits(&p, 0, 32); bits(&p, 0, 32); bits(&p, 0, 32); bits(&p, (uint64_t)log2_block, 4); bits(&p, (uint64_t)log2_block, 4); bits(&p, 1, 8);
			ogg_packet(&o, &p); ogg_page(&o, 0, 2);
			char tt[256]; snprintf(tt, sizeof tt, "TITLE=%s", title);
			const char *tag[3] = {tt, "ARTIST=Watts & Weights", "LICENSE=GPL-3.0"}, *vendor = "Watts & Weights tools/audio";
			bits(&p, 3, 8); bits_text(&p, "vorbis"); bits(&p, strlen(vendor), 32); bits_text(&p, vendor); bits(&p, 3, 32);
			for (int i = 0; i < 3; i++) { bits(&p, strlen(tag[i]), 32); bits_text(&p, tag[i]); }
			bits(&p, 1, 8); ogg_packet(&o, &p);
			bits(&p, 5, 8); bits_text(&p, "vorbis"); bits(&p, 8, 8);
			for (int i = 0; i < 9; i++) book_write(&p, &bk[i]);
			bits(&p, 0, 6); bits(&p, 0, 16);
			// Floor type 1: 7 partitions of 4 posts, one class, one book.
			bits(&p, 0, 6); bits(&p, 1, 16); bits(&p, 7, 5);
			for (int i = 0; i < 7; i++) bits(&p, 0, 4);
			bits(&p, 3, 3); bits(&p, 0, 2); bits(&p, 1, 8); bits(&p, 1, 2); bits(&p, (uint64_t)log2_block - 1, 4);
			for (int i = 2; i < POSTS; i++) bits(&p, (uint64_t)X[i], log2_block - 1);
			// Residue type 1.
			bits(&p, 0, 6); bits(&p, 1, 16); bits(&p, 0, 24); bits(&p, (uint64_t)half, 24); bits(&p, PART - 1, 24);
			bits(&p, CLASSES - 1, 6); bits(&p, 1, 8);
			for (int i = 0; i < CLASSES; i++) { bits(&p, i == 0 ? 0 : i == 6 ? 3 : 1, 3); bits(&p, 0, 1); }
			for (int i = 2; i < 9; i++) bits(&p, (uint64_t)i, 8);
			// One mapping and one mode.
			bits(&p, 0, 6); bits(&p, 0, 16); bits(&p, 0, 4); bits(&p, 0, 24);
			bits(&p, 0, 6); bits(&p, 0, 1); bits(&p, 0, 32); bits(&p, 0, 8); bits(&p, 1, 1);
			ogg_packet(&o, &p); ogg_page(&o, 0, 0);
		}
		int64_t gran = 0;
		for (int k = 0; k < blocks; k++) {
			Bits *w = pass ? &p : NULL;
			const int *q[2] = {Q + (size_t)(k * 2) * (size_t)half, Q + (size_t)(k * 2 + 1) * (size_t)half};
			if (w) bits(w, 0, 1);
			for (int c = 0; c < 2; c++) {
				const int *y = Y + (size_t)(k * 2 + c) * POSTS;
				if (w) { bits(w, 1, 1); bits(w, (uint64_t)y[0], 7); bits(w, (uint64_t)y[1], 7); }
				for (int i = 2; i < POSTS; i++) { if (w) book_put(w, &bk[0], y[i]); else bk[0].count[y[i]]++; }
			}
			for (int stage = 0; stage < 2; stage++)
				for (int s = 0; s < parts; s += 2) {
					int cl[2][2];
					for (int c = 0; c < 2; c++) {
						for (int h = 0; h < 2; h++) cl[c][h] = res_class(q[c] + (s + h) * PART);
						int e = cl[c][0] * CLASSES + cl[c][1];
						if (!stage) { if (w) book_put(w, &bk[1], e); else bk[1].count[e]++; }
					}
					for (int h = 0; h < 2; h++) for (int c = 0; c < 2; c++) res_part(w, bk, q[c] + (s + h) * PART, cl[c][h], stage);
				}
			if (!pass) continue;
			if (o.segs + ogg_need(&p) > 255 || o.len > 8000) ogg_page(&o, gran, 0);
			gran = (int64_t)k * half < b->n ? (int64_t)k * half : b->n;
			ogg_packet(&o, &p);
		}
		if (pass) ogg_page(&o, gran, 4);
	}
	fclose(o.f);
	free(o.body); free(p.d); free(win); free(co); free(curve); free(z); free(Q); free(Y);
	for (int i = 0; i < 9; i++) { free(bk[i].count); free(bk[i].len); free(bk[i].code); }
}
#endif
