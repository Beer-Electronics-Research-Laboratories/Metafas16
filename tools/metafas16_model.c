/* Metafas16 golden reference model + command-line wrapper (C99).
 *
 * Usage: metafas16_model <prog.hex> [--dmem init.hex] [--steps N]
 *                     [--set R1=0x0005 ... SP=0xFFFF PC=0x010] [--trace]
 *
 * Runs N steps (default 100000) or until HALT (an instruction that leaves PC
 * unchanged), then writes the state dump to stdout:
 *   PC=xxx / SP=xxxx / R1..R5=xxxx / R7=xxxx / 256 lines "M[xx]=xxxx"
 * (lower-case hex, the same text the testbench writes with $fdisplay %h).
 * --trace writes one line per instruction to stderr.
 */
#include <ctype.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ===== core: verbatim from the Metafas16 specification ===== */
typedef struct {
    uint16_t R[8];      /* R0 and R6 slots unused: R0 reads 0, index 6 reads SP */
    uint16_t SP;
    uint16_t pc;        /* 12-bit */
    uint16_t M[256];    /* data memory */
} metafas16_state;

static int sx6(uint16_t v) { v &= 63; return (v & 32) ? (int)v - 64 : (int)v; }

static uint16_t rreg(const metafas16_state *s, int r) {
    return r == 0 ? 0 : (r == 6 ? s->SP : s->R[r]);
}

/* write guard: R1-R5 always, R7 only for JAL/POP */
static void wreg(metafas16_state *s, int r, uint32_t v, int lr_ok) {
    if ((r >= 1 && r <= 5) || (r == 7 && lr_ok)) s->R[r] = (uint16_t)v;
}

void metafas16_step(metafas16_state *s, uint16_t ins) {
    int op = ins >> 12, a = (ins >> 9) & 7, b = (ins >> 6) & 7, c = (ins >> 3) & 7, f = ins & 7;
    int i6 = sx6(ins);
    uint16_t i8 = ins & 0xFF, i12 = ins & 0xFFF;
    uint16_t p1 = (uint16_t)((s->pc + 1) & 0xFFF), npc = p1, nsp = s->SP;

    switch (op) {
    case 0x0: {
        uint16_t x = rreg(s, b), y = rreg(s, c);
        uint32_t v = 0;
        switch (f) {
        case 0: v = (uint32_t)x + y; break;
        case 1: v = (uint32_t)x - y; break;
        case 2: v = x & y; break;
        case 3: v = x | y; break;
        case 4: v = x ^ y; break;
        case 5: v = ((int16_t)x < (int16_t)y) ? 1 : 0; break;
        case 6: v = (uint32_t)x << (y & 15); break;
        case 7: v = (uint32_t)x >> (y & 15); break;
        }
        wreg(s, a, v, 0);
        break;
    }
    case 0x1: wreg(s, a, (uint32_t)(rreg(s, b) + i6), 0); break;                       /* ADDI  */
    case 0x2: wreg(s, a, s->M[(rreg(s, b) + i6) & 0xFF], 0); break;                     /* LW    */
    case 0x3: s->M[(rreg(s, b) + i6) & 0xFF] = rreg(s, a); break;                       /* SW    */
    case 0x4: case 0x5: {                                                               /* BEQ/BNE */
        int z = (uint16_t)(rreg(s, b) - rreg(s, a)) == 0;
        if (z ^ (op == 0x5)) npc = (uint16_t)((p1 + i6) & 0xFFF);
        break;
    }
    case 0x6: wreg(s, a, ((uint32_t)i8 << 8) | (rreg(s, a) & 0xFF), 0); break;          /* LUI   */
    case 0x7: wreg(s, a, (rreg(s, a) & 0xFF00u) | i8, 0); break;                        /* LLI   */
    case 0x8: npc = i12; break;                                                         /* J     */
    case 0x9: wreg(s, 7, p1, 1); npc = i12; break;                                      /* JAL   */
    case 0xA: npc = rreg(s, b) & 0xFFF; break;                                          /* JR    */
    case 0xB: nsp = (uint16_t)(s->SP - 1); s->M[nsp & 0xFF] = rreg(s, a); break;        /* PUSH  */
    case 0xC: wreg(s, a, s->M[s->SP & 0xFF], 1); nsp = (uint16_t)(s->SP + 1); break;    /* POP   */
    case 0xD: nsp = (uint16_t)(s->SP + i6); break;                                      /* ADDSP */
    default: break;                                                                     /* 0xE-0xF: NOP */
    }
    s->pc = npc;
    s->SP = nsp;
}
/* ===== end of verbatim core ===== */

static int load_hex(const char *path, uint16_t *dst) {
    FILE *f = fopen(path, "r");
    unsigned v;
    int n = 0, rc;
    if (!f) { fprintf(stderr, "metafas16_model: cannot open %s\n", path); return -1; }
    while ((rc = fscanf(f, "%x", &v)) == 1) {
        if (n >= 256 || v > 0xFFFF) {
            fprintf(stderr, "metafas16_model: %s: more than 256 words or value > 0xFFFF\n", path);
            fclose(f);
            return -1;
        }
        dst[n++] = (uint16_t)v;
    }
    fclose(f);
    if (rc != EOF) { fprintf(stderr, "metafas16_model: %s: bad hex token\n", path); return -1; }
    return 0;
}

static int apply_set(metafas16_state *s, const char *arg) {
    char name[8], *end;
    const char *eq = strchr(arg, '=');
    unsigned long v;
    size_t n;
    if (!eq || eq == arg || eq[1] == '\0') return -1;
    n = (size_t)(eq - arg);
    if (n >= sizeof name) return -1;
    memcpy(name, arg, n);
    name[n] = '\0';
    for (n = 0; name[n]; n++) name[n] = (char)toupper((unsigned char)name[n]);
    v = strtoul(eq + 1, &end, 0);
    if (*end || v > 0xFFFF) return -1;
    if (!strcmp(name, "SP")) s->SP = (uint16_t)v;
    else if (!strcmp(name, "PC")) { if (v > 0xFFF) return -1; s->pc = (uint16_t)v; }
    else if (name[0] == 'R' && !name[2] && name[1] >= '1' && name[1] <= '7' && name[1] != '6')
        s->R[name[1] - '0'] = (uint16_t)v;
    else return -1; /* R0 and R6 are not settable */
    return 0;
}

static void dump(const metafas16_state *s, FILE *f) {
    int i;
    fprintf(f, "PC=%03x\nSP=%04x\n", s->pc & 0xFFF, s->SP);
    for (i = 1; i <= 7; i++)
        if (i != 6) fprintf(f, "R%d=%04x\n", i, s->R[i]);
    for (i = 0; i < 256; i++) fprintf(f, "M[%02x]=%04x\n", i, s->M[i]);
}

static void trace_line(const metafas16_state *o, const metafas16_state *n, uint16_t ins) {
    int i;
    fprintf(stderr, "%03x: %04x", o->pc, ins);
    for (i = 1; i <= 7; i++)
        if (i != 6 && o->R[i] != n->R[i]) fprintf(stderr, " R%d=%04x", i, n->R[i]);
    if (o->SP != n->SP) fprintf(stderr, " SP=%04x", n->SP);
    for (i = 0; i < 256; i++)
        if (o->M[i] != n->M[i]) fprintf(stderr, " M[%02x]=%04x", i, n->M[i]);
    fprintf(stderr, " -> PC=%03x\n", n->pc);
}

int main(int argc, char **argv) {
    static metafas16_state st, old;
    uint16_t prog[256] = {0};
    const char *prog_path = NULL, *dmem_path = NULL;
    unsigned long steps = 100000, i;
    int trace = 0, a;

    for (a = 1; a < argc; a++) {
        if (!strcmp(argv[a], "--trace")) trace = 1;
        else if (!strcmp(argv[a], "--dmem") && a + 1 < argc) dmem_path = argv[++a];
        else if (!strcmp(argv[a], "--steps") && a + 1 < argc) steps = strtoul(argv[++a], NULL, 0);
        else if (!strcmp(argv[a], "--set")) {
            /* consume NAME=VALUE arguments up to the next option; applied after loading */
            while (a + 1 < argc && strncmp(argv[a + 1], "--", 2) != 0) {
                if (apply_set(&st, argv[++a])) {
                    fprintf(stderr, "metafas16_model: bad --set argument '%s'\n", argv[a]);
                    return 2;
                }
            }
        } else if (argv[a][0] != '-' && !prog_path) prog_path = argv[a];
        else {
            fprintf(stderr, "usage: %s <prog.hex> [--dmem f] [--steps N] [--set NAME=VAL ...] [--trace]\n", argv[0]);
            return 2;
        }
    }
    if (!prog_path) { fprintf(stderr, "metafas16_model: no program given\n"); return 2; }
    if (load_hex(prog_path, prog)) return 2;
    if (dmem_path && load_hex(dmem_path, st.M)) return 2;

    for (i = 0; i < steps; i++) {
        uint16_t ins = prog[st.pc & 0xFF]; /* IMEM is addressed by PC[7:0] */
        old = st;
        metafas16_step(&st, ins);
        if (trace) trace_line(&old, &st, ins);
        if (st.pc == old.pc) break; /* HALT */
    }
    dump(&st, stdout);
    return 0;
}
