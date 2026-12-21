// Metafas16 two-pass assembler (C++11).
// Usage: asm <in.asm> <out.hex> [out.lst]
//   out.hex: exactly 256 lines of 4 hex digits ($readmemh); out.lst defaults to out.hex with .lst
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <set>
#include <string>
#include <vector>

using std::string;
using std::vector;

namespace {

string g_file;
int g_errors = 0;

void err(int line, const string &msg) {
    std::fprintf(stderr, "%s:%d: error: %s\n", g_file.c_str(), line, msg.c_str());
    ++g_errors;
}

string trim(const string &s) {
    size_t a = 0, b = s.size();
    while (a < b && std::isspace((unsigned char)s[a])) ++a;
    while (b > a && std::isspace((unsigned char)s[b - 1])) --b;
    return s.substr(a, b - a);
}

string upper(string s) {
    for (size_t i = 0; i < s.size(); ++i) s[i] = (char)std::toupper((unsigned char)s[i]);
    return s;
}

// decimal or 0x hex, optional sign
bool parseNum(const string &t, long &v) {
    size_t i = 0;
    bool neg = false;
    if (i < t.size() && (t[i] == '-' || t[i] == '+')) neg = t[i++] == '-';
    if (i >= t.size()) return false;
    int base = 10;
    if (t.size() - i > 2 && t[i] == '0' && (t[i + 1] == 'x' || t[i + 1] == 'X')) { base = 16; i += 2; }
    long acc = 0;
    for (; i < t.size(); ++i) {
        char c = t[i];
        int d;
        if (c >= '0' && c <= '9') d = c - '0';
        else if (base == 16 && std::isxdigit((unsigned char)c)) d = std::tolower(c) - 'a' + 10;
        else return false;
        acc = acc * base + d;
        if (acc > 0xFFFFFFFFL) return false;
    }
    v = neg ? -acc : acc;
    return true;
}

bool parseReg(const string &t, int &r) {
    string u = upper(t);
    if (u == "SP") { r = 6; return true; }
    if (u == "LR") { r = 7; return true; }
    if (u.size() == 2 && u[0] == 'R' && u[1] >= '0' && u[1] <= '7') { r = u[1] - '0'; return true; }
    return false;
}

struct Stmt {
    int line;
    int addr;
    string mn;  // upper-case mnemonic or directive
    vector<string> ops;
    string src;
};

std::map<string, int> g_labels;
vector<Stmt> g_stmts;

const char *const kKnown[] = {
    ".WORD", "ADD", "SUB", "AND", "OR", "XOR", "SLT", "SLL", "SRL", "ADDI", "LW", "SW", "BEQ", "BNE",
    "LUI", "LLI", "J", "JAL", "JR", "PUSH", "POP", "ADDSP", "NOP", "MOV", "CLR", "LI", "INC", "DEC",
    "NEG", "B", "BLT", "BGE", "CALL", "RET", "HALT", "PEEK"};

int sizeOf(const Stmt &s) {
    if (s.mn == ".WORD") return (int)s.ops.size();
    if (s.mn == "LI" || s.mn == "BLT" || s.mn == "BGE") return 2;
    return 1;
}

bool isIdent(const string &s) {
    if (s.empty() || !(std::isalpha((unsigned char)s[0]) || s[0] == '_')) return false;
    for (size_t i = 1; i < s.size(); ++i)
        if (!(std::isalnum((unsigned char)s[i]) || s[i] == '_')) return false;
    return true;
}

void pass1(std::istream &in) {
    std::set<string> known(kKnown, kKnown + sizeof kKnown / sizeof kKnown[0]);
    string raw;
    int line = 0, addr = 0;
    while (std::getline(in, raw)) {
        ++line;
        string t = raw.substr(0, raw.find(';'));
        t = trim(t);
        // leading labels
        for (;;) {
            size_t c = t.find(':');
            if (c == string::npos || !isIdent(trim(t.substr(0, c)))) break;
            string name = trim(t.substr(0, c));
            if (g_labels.count(name)) err(line, "duplicate label '" + name + "'");
            else g_labels[name] = addr;
            t = trim(t.substr(c + 1));
        }
        if (t.empty()) continue;
        size_t sp = 0;
        while (sp < t.size() && !std::isspace((unsigned char)t[sp])) ++sp;
        Stmt s;
        s.line = line;
        s.addr = addr;
        s.mn = upper(t.substr(0, sp));
        s.src = trim(raw);
        string rest = trim(t.substr(sp));
        if (!rest.empty()) {
            size_t a = 0;
            for (;;) {
                size_t c = rest.find(',', a);
                string op = trim(rest.substr(a, c == string::npos ? string::npos : c - a));
                if (op.empty()) { err(line, "empty operand"); break; }
                s.ops.push_back(op);
                if (c == string::npos) break;
                a = c + 1;
            }
        }
        if (s.mn == ".ORG") {
            long v;
            if (s.ops.size() != 1 || !parseNum(s.ops[0], v) || v < 0 || v > 0xFFF) err(line, ".org needs one number 0..0xFFF");
            else addr = (int)v;
            continue;
        }
        if (!known.count(s.mn)) { err(line, "unknown mnemonic '" + s.mn + "'"); continue; }
        if (s.mn == ".WORD" && s.ops.empty()) { err(line, ".word needs a value"); continue; }
        addr += sizeOf(s);
        g_stmts.push_back(s);
    }
}

bool value(const Stmt &s, const string &t, long &v) {
    if (parseNum(t, v)) return true;
    if (t == ".") { v = s.addr; return true; }
    std::map<string, int>::const_iterator it = g_labels.find(t);
    if (it == g_labels.end()) { err(s.line, "undefined label or bad number '" + t + "'"); return false; }
    v = it->second;
    return true;
}

uint16_t encR(int rd, int rs, int rt, int f) { return (uint16_t)((rd << 9) | (rs << 6) | (rt << 3) | f); }
uint16_t encI(int op, int a, int b, long imm) { return (uint16_t)((op << 12) | (a << 9) | (b << 6) | (imm & 63)); }
uint16_t encU(int op, int rd, long imm) { return (uint16_t)((op << 12) | (rd << 9) | (imm & 0xFF)); }

bool encode(const Stmt &s, vector<uint16_t> &w) {
    const string &m = s.mn;
    const vector<string> &o = s.ops;
    const int L = s.line;

    auto need = [&](size_t n) {
        if (o.size() != n) { err(L, m + " expects " + std::to_string(n) + " operand(s)"); return false; }
        return true;
    };
    auto reg = [&](size_t i, int &r) {
        if (!parseReg(o[i], r)) { err(L, "bad register '" + o[i] + "'"); return false; }
        return true;
    };
    auto dest = [&](size_t i, int &r) {
        if (!reg(i, r)) return false;
        if (r < 1 || r > 5) { err(L, "destination must be R1-R5, got " + o[i]); return false; }
        return true;
    };
    auto imm = [&](const string &t, long lo, long hi, long &v) {
        if (!value(s, t, v)) return false;
        if (v < lo || v > hi) { err(L, "immediate " + t + " out of range " + std::to_string(lo) + ".." + std::to_string(hi)); return false; }
        return true;
    };
    // numeric operand = raw offset, label = label - (branchAddr + 1)
    auto branch = [&](const string &t, int branchAddr, long &off) {
        long v;
        if (parseNum(t, v)) off = v;
        else {
            if (!value(s, t, v)) return false;
            off = v - (branchAddr + 1);
        }
        if (off < -32 || off > 31) { err(L, "branch offset " + std::to_string(off) + " out of range -32..31"); return false; }
        return true;
    };
    // imm(rs) or (rs)
    auto mem = [&](const string &t, int &rs, long &off) {
        size_t p = t.find('('), q = t.rfind(')');
        if (p == string::npos || q != t.size() - 1 || q < p) { err(L, "expected imm(reg), got '" + t + "'"); return false; }
        string off_s = trim(t.substr(0, p)), reg_s = trim(t.substr(p + 1, q - p - 1));
        if (!parseReg(reg_s, rs)) { err(L, "bad register '" + reg_s + "'"); return false; }
        off = 0;
        return off_s.empty() || imm(off_s, -32, 31, off);
    };

    static const std::map<string, int> rfun = {{"ADD", 0}, {"SUB", 1}, {"AND", 2}, {"OR", 3},
                                               {"XOR", 4}, {"SLT", 5}, {"SLL", 6}, {"SRL", 7}};
    int rd, rs, rt;
    long v;

    std::map<string, int>::const_iterator rf = rfun.find(m);
    if (rf != rfun.end()) {
        if (!need(3) || !dest(0, rd) || !reg(1, rs) || !reg(2, rt)) return false;
        w.push_back(encR(rd, rs, rt, rf->second));
    } else if (m == "ADDI") {
        if (!need(3) || !dest(0, rd) || !reg(1, rs) || !imm(o[2], -32, 31, v)) return false;
        w.push_back(encI(1, rd, rs, v));
    } else if (m == "LW") {
        if (!need(2) || !dest(0, rd) || !mem(o[1], rs, v)) return false;
        w.push_back(encI(2, rd, rs, v));
    } else if (m == "SW") {
        if (!need(2) || !reg(0, rt) || !mem(o[1], rs, v)) return false;
        w.push_back(encI(3, rt, rs, v));
    } else if (m == "BEQ" || m == "BNE") {
        if (!need(3) || !reg(0, rd) || !reg(1, rs) || !branch(o[2], s.addr, v)) return false;
        w.push_back(encI(m == "BEQ" ? 4 : 5, rd, rs, v));
    } else if (m == "LUI" || m == "LLI") {
        if (!need(2) || !dest(0, rd) || !imm(o[1], -128, 255, v)) return false;
        w.push_back(encU(m == "LUI" ? 6 : 7, rd, v));
    } else if (m == "J" || m == "JAL" || m == "CALL") {
        if (!need(1) || !imm(o[0], 0, 0xFFF, v)) return false;
        w.push_back((uint16_t)((m == "J" ? 0x8000 : 0x9000) | v));
    } else if (m == "JR") {
        if (!need(1) || !reg(0, rs)) return false;
        w.push_back((uint16_t)(0xA000 | (rs << 6)));
    } else if (m == "RET") {
        if (!need(0)) return false;
        w.push_back((uint16_t)(0xA000 | (7 << 6)));
    } else if (m == "HALT") {
        if (!need(0)) return false;
        w.push_back((uint16_t)(0x8000 | s.addr));
    } else if (m == "PUSH") {
        if (!need(1) || !reg(0, rs)) return false;
        w.push_back((uint16_t)(0xB000 | (rs << 9)));
    } else if (m == "POP") {
        if (!need(1) || !reg(0, rd)) return false;
        if (!((rd >= 1 && rd <= 5) || rd == 7)) { err(L, "POP destination must be R1-R5 or R7, got " + o[0]); return false; }
        w.push_back((uint16_t)(0xC000 | (rd << 9)));
    } else if (m == "ADDSP") {
        if (!need(1) || !imm(o[0], -32, 31, v)) return false;
        w.push_back((uint16_t)(0xD000 | (v & 63)));
    } else if (m == "NOP") {
        if (!need(0)) return false;
        w.push_back(0);
    } else if (m == "MOV") {
        if (!need(2) || !dest(0, rd) || !reg(1, rs)) return false;
        w.push_back(encI(1, rd, rs, 0));
    } else if (m == "CLR") {
        if (!need(1) || !dest(0, rd)) return false;
        w.push_back(encR(rd, 0, 0, 0));
    } else if (m == "INC" || m == "DEC") {
        if (!need(1) || !dest(0, rd)) return false;
        w.push_back(encI(1, rd, rd, m == "INC" ? 1 : -1));
    } else if (m == "NEG") {
        if (!need(2) || !dest(0, rd) || !reg(1, rs)) return false;
        w.push_back(encR(rd, 0, rs, 1));
    } else if (m == "B") {
        if (!need(1) || !branch(o[0], s.addr, v)) return false;
        w.push_back(encI(4, 0, 0, v));
    } else if (m == "BLT" || m == "BGE") {
        // SLT t, ra, rb ; BNE/BEQ t, R0, label. Scratch register must be named: ", t=Rn"
        int t = 0;
        if (o.size() != 4 || upper(o[3]).compare(0, 2, "T=") != 0) {
            err(L, m + " expects: ra, rb, label, t=Rn (scratch register)");
            return false;
        }
        if (!reg(0, rd) || !reg(1, rs) || !branch(o[2], s.addr + 1, v)) return false;
        if (!parseReg(trim(o[3].substr(2)), t) || t < 1 || t > 5) { err(L, "scratch register t= must be R1-R5"); return false; }
        w.push_back(encR(t, rd, rs, 5));
        w.push_back(encI(m == "BLT" ? 5 : 4, t, 0, v));
    } else if (m == "PEEK") {
        if (!need(2) || !dest(0, rd) || !imm(o[1], -32, 31, v)) return false;
        w.push_back(encI(2, rd, 6, v));
    } else if (m == "LI") {
        if (!need(2) || !dest(0, rd) || !imm(o[1], -32768, 65535, v)) return false;
        w.push_back(encU(7, rd, v & 0xFF));
        w.push_back(encU(6, rd, (v & 0xFFFF) >> 8));
    } else if (m == ".WORD") {
        for (size_t i = 0; i < o.size(); ++i) {
            if (!imm(o[i], -32768, 65535, v)) return false;
            w.push_back((uint16_t)(v & 0xFFFF));
        }
    } else {
        err(L, "internal: no encoder for " + m);
        return false;
    }
    return true;
}

}  // namespace

int main(int argc, char **argv) {
    if (argc < 3 || argc > 4) {
        std::fprintf(stderr, "usage: %s <in.asm> <out.hex> [out.lst]\n", argv[0]);
        return 2;
    }
    g_file = argv[1];
    string hexPath = argv[2], lstPath;
    if (argc == 4) lstPath = argv[3];
    else {
        lstPath = hexPath;
        if (lstPath.size() > 4 && lstPath.compare(lstPath.size() - 4, 4, ".hex") == 0) lstPath.resize(lstPath.size() - 4);
        lstPath += ".lst";
    }
    std::ifstream in(argv[1]);
    if (!in) { std::fprintf(stderr, "asm: cannot open %s\n", argv[1]); return 2; }
    pass1(in);

    uint16_t image[256] = {0};
    bool used[256] = {false};
    string listing;
    char buf[64];
    for (size_t k = 0; k < g_stmts.size(); ++k) {
        const Stmt &s = g_stmts[k];
        vector<uint16_t> w;
        if (!encode(s, w)) continue;
        for (size_t i = 0; i < w.size(); ++i) {
            int a = s.addr + (int)i;
            if (a > 255) { err(s.line, "address beyond IMEM (256 words)"); break; }
            if (used[a]) { err(s.line, "address overlaps earlier code/data"); break; }
            used[a] = true;
            image[a] = w[i];
            std::snprintf(buf, sizeof buf, "%03x: %04x  ", a, w[i]);
            listing += buf + (i == 0 ? s.src : string()) + "\n";
        }
    }
    if (g_errors) return 1;

    std::ofstream hex(hexPath.c_str()), lst(lstPath.c_str());
    if (!hex || !lst) { std::fprintf(stderr, "asm: cannot write output\n"); return 2; }
    for (int i = 0; i < 256; ++i) {
        std::snprintf(buf, sizeof buf, "%04x\n", image[i]);
        hex << buf;
    }
    lst << listing;
    return 0;
}
