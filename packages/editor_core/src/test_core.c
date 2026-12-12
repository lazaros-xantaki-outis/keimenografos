#include "editor_core.h"
#include <assert.h>
#include <string.h>
static void valid(const char *s, uint32_t c, uint32_t w, uint32_t l) {
    uint32_t nc,nw,nl;
    assert(editor_analyze((const uint8_t *)s,strlen(s),&nc,&nw,&nl));
    assert(nc==c && nw==w && nl==l);
}
int main(void) {
    valid("",0,0,1);
    valid("hello world",11,2,1);
    valid("Γεια σου 🙂",10,3,1);
    valid("a\r\nb\rc\nd",8,4,4);
    valid("α\xc2\xa0β\xe3\x80\x80γ",5,3,1);
    const uint8_t bad[][5] = {{0xc0,0x80},{0xed,0xa0,0x80},{0xf4,0x90,0x80,0x80},{0xe2,0x82},{0xff},{0}};
    const size_t lengths[] = {2,3,4,2,1,1};
    for(size_t i=0;i<6;i++) {
        uint32_t c=99,w=99,l=99;
        assert(!editor_analyze(bad[i],lengths[i],&c,&w,&l));
        assert(c==0 && w==0 && l==0);
    }
    return 0;
}
