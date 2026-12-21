/* randprog --seed S --out prog.hex [--dmem dmem.hex]
 * Writes 256 random instruction words and a random 256-word DMEM image.
 * If --dmem is omitted the image goes to <out minus .hex>.dmem.hex.
 * Opcode weights are biased so every opcode, every ALU funct and the stack
 * instructions all appear often; own PRNG so a seed is reproducible everywhere. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint64_t state;

static uint32_t rnd(void) { /* splitmix64 */
    uint64_t z = (state += 0x9E3779B97F4A7C15ULL);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return (uint32_t)((z ^ (z >> 31)) >> 16);
}

/* weight per opcode 0x0..0xF (R-type heavy, stack ops frequent, reserved rare) */
static const int weight[16] = {10, 6, 4, 4, 4, 4, 4, 4, 2, 2, 2, 6, 6, 4, 1, 1};

static uint16_t gen_word(void) {
    int total = 0, pick, op, i;
    uint16_t w = (uint16_t)rnd();
    for (i = 0; i < 16; i++) total += weight[i];
    pick = (int)(rnd() % (uint32_t)total);
    for (op = 0; pick >= weight[op]; op++) pick -= weight[op];
    w = (uint16_t)((op << 12) | (w & 0x0FFF));
    if ((op == 8 || op == 9) && rnd() % 10 < 7) w &= 0xF0FF; /* mostly jump inside IMEM */
    return w;
}

static int write_hex(const char *path, int program) {
    FILE *f = fopen(path, "w");
    int i;
    if (!f) { fprintf(stderr, "randprog: cannot write %s\n", path); return -1; }
    for (i = 0; i < 256; i++) fprintf(f, "%04x\n", program ? gen_word() : (uint16_t)rnd());
    fclose(f);
    return 0;
}

int main(int argc, char **argv) {
    const char *out = NULL, *dmem = NULL;
    char dbuf[1024];
    unsigned long seed = 0;
    int a, have_seed = 0;

    for (a = 1; a + 1 < argc; a += 2) {
        if (!strcmp(argv[a], "--seed")) { seed = strtoul(argv[a + 1], NULL, 0); have_seed = 1; }
        else if (!strcmp(argv[a], "--out")) out = argv[a + 1];
        else if (!strcmp(argv[a], "--dmem")) dmem = argv[a + 1];
        else break;
    }
    if (a < argc || !have_seed || !out) {
        fprintf(stderr, "usage: %s --seed S --out prog.hex [--dmem dmem.hex]\n", argv[0]);
        return 2;
    }
    if (!dmem) {
        size_t n = strlen(out);
        if (n > 4 && !strcmp(out + n - 4, ".hex")) n -= 4;
        if (n + 10 >= sizeof dbuf) return 2;
        memcpy(dbuf, out, n);
        strcpy(dbuf + n, ".dmem.hex");
        dmem = dbuf;
    }
    state = seed;
    return (write_hex(out, 1) || write_hex(dmem, 0)) ? 1 : 0;
}
