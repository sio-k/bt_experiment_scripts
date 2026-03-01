#include <assert.h>
#include <stdio.h>

#define DEF_STUB(name)  \
  void name (void) {    \
    puts(__FUNCTION__); \
    assert(0);          \
  }

// FIXME: these are LLVM builtins. How do I get clang to actually use these LLVM builtins?

DEF_STUB(__subtf3);
DEF_STUB(__lttf2);
DEF_STUB(__gttf2);
DEF_STUB(__floatuntitf);
DEF_STUB(__netf2);
DEF_STUB(__extenddfxf2);
DEF_STUB(__subxf3);
DEF_STUB(__fabsx);
DEF_STUB(__mulxf3);
DEF_STUB(__addxf3);
DEF_STUB(__fmaxx);
DEF_STUB(roundq);
DEF_STUB(__fixtfti);
DEF_STUB(__floattitf);
DEF_STUB(__divtf3);
DEF_STUB(__multf3);
DEF_STUB(__divxf3);
DEF_STUB(__extendsfxf2);
DEF_STUB(__gtxf2);
DEF_STUB(__truncxfdf2);
DEF_STUB(__floatunsixf);
DEF_STUB(__fminx);
