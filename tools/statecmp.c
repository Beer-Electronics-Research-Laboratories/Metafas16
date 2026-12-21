/* statecmp a.txt b.txt: compare two state dumps (case-insensitive, CR/LF-insensitive).
 * Prints the first difference. Exit 0 = identical, 1 = differ, 2 = usage/IO error. */
#include <ctype.h>
#include <stdio.h>
#include <string.h>

static int next_line(FILE *f, char *buf, size_t n) {
    if (!fgets(buf, (int)n, f)) return 0;
    buf[strcspn(buf, "\r\n")] = '\0';
    return 1;
}

static int same(const char *a, const char *b) {
    for (; *a && *b; a++, b++)
        if (tolower((unsigned char)*a) != tolower((unsigned char)*b)) return 0;
    return *a == *b;
}

int main(int argc, char **argv) {
    FILE *fa, *fb;
    char la[256], lb[256];
    int n = 0, ha, hb;

    if (argc != 3) { fprintf(stderr, "usage: %s a.txt b.txt\n", argv[0]); return 2; }
    fa = fopen(argv[1], "r");
    fb = fopen(argv[2], "r");
    if (!fa || !fb) { fprintf(stderr, "statecmp: cannot open input\n"); return 2; }
    for (;;) {
        ha = next_line(fa, la, sizeof la);
        hb = next_line(fb, lb, sizeof lb);
        n++;
        if (!ha && !hb) { fclose(fa); fclose(fb); return 0; }
        if (!ha) strcpy(la, "<end of file>");
        if (!hb) strcpy(lb, "<end of file>");
        if (!ha || !hb || !same(la, lb)) {
            printf("MISMATCH line %d: %s: '%s'  %s: '%s'\n", n, argv[1], la, argv[2], lb);
            fclose(fa); fclose(fb);
            return 1;
        }
    }
}
