#include "editor_core.h"

static int whitespace(uint32_t c) {
    return (c >= 9 && c <= 13) || c == 32 || c == 0x85 || c == 0xa0 ||
           c == 0x1680 || (c >= 0x2000 && c <= 0x200a) || c == 0x2028 ||
           c == 0x2029 || c == 0x202f || c == 0x205f || c == 0x3000 || c == 0xfeff;
}
int editor_analyze(const uint8_t *text, size_t length,
                   uint32_t *characters, uint32_t *words, uint32_t *lines) {
    if (!characters || !words || !lines) return 0;
    *characters = *words = *lines = 0;
    if (!text && length) return 0;
    uint32_t nc = 0, nw = 0, nl = 1, previous = 0;
    int in_word = 0;
    for (size_t i = 0; i < length;) {
        uint32_t c = text[i++], minimum = 0;
        unsigned int following = 0;
        if (c == 0) return 0; /* Binary data is not an editable text document. */
        if (c >= 0x80) {
            if (c >= 0xc2 && c <= 0xdf) { c &= 0x1f; following = 1; minimum = 0x80; }
            else if (c >= 0xe0 && c <= 0xef) { c &= 0x0f; following = 2; minimum = 0x800; }
            else if (c >= 0xf0 && c <= 0xf4) { c &= 0x07; following = 3; minimum = 0x10000; }
            else return 0;
            if (length - i < following) return 0;
            for (unsigned int j = 0; j < following; j++) {
                uint32_t next = text[i++];
                if ((next & 0xc0) != 0x80) return 0;
                c = (c << 6) | (next & 0x3f);
            }
            if (c < minimum || c > 0x10ffff || (c >= 0xd800 && c <= 0xdfff)) return 0;
        }
        if (nc == UINT32_MAX) return 0;
        nc++;
        if (c == '\r' || (c == '\n' && previous != '\r') || c == 0x2028 || c == 0x2029) {
            if (nl == UINT32_MAX) return 0;
            nl++;
        }
        if (whitespace(c)) in_word = 0;
        else if (!in_word) { nw++; in_word = 1; }
        previous = c;
    }
    *characters = nc; *words = nw; *lines = nl;
    return 1;
}
