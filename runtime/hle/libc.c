// The SDK's C library routines (memcpy, memset, memcmp, strlen, ...) on the host's: the recompiled versions are the
// SDK's byte loops lifted to C, and they were ~3% of the game's CPU time (memcmp alone ~1.5% of the presenting
// thread in a busy overworld scene). The generator replaces each function listed in hle_symbols.txt with a call to
// hle_<name>. Guest pointers are host addresses. The comparisons return the difference of the first unequal bytes,
// as the SDK's do (not just the sign).
#include <stdint.h>
#include <string.h>

#include "../hle.h"

#define P(r) ((void *)(uintptr_t)c->x[r])
#define CP(r) ((const uint8_t *)(uintptr_t)c->x[r])

static int64_t byte_diff(const uint8_t *a, const uint8_t *b) {  // (a and b differ somewhere ahead)
    while (*a == *b) a++, b++;
    return (int64_t)*a - (int64_t)*b;
}

void hle_memcpy(Cpu *c) { memmove(P(0), P(1), c->x[2]); }  // (memmove: an overlapping copy behaves as the SDK's)
void hle_memmove(Cpu *c) { memmove(P(0), P(1), c->x[2]); }
void hle_memset(Cpu *c) { memset(P(0), (int)(uint8_t)c->x[1], c->x[2]); }
void hle_memcmp(Cpu *c) { c->x[0] = (uint64_t)(memcmp(P(0), P(1), c->x[2]) ? byte_diff(CP(0), CP(1)) : 0); }
void hle_bcmp(Cpu *c) { c->x[0] = memcmp(P(0), P(1), c->x[2]) != 0; }
void hle_strlen(Cpu *c) { c->x[0] = strlen((const char *)P(0)); }
void hle_strcmp(Cpu *c) {
    const uint8_t *a = CP(0), *b = CP(1);
    while (*a && *a == *b) a++, b++;
    c->x[0] = (uint64_t)((int64_t)*a - (int64_t)*b);
}
void hle_strncmp(Cpu *c) {
    const uint8_t *a = CP(0), *b = CP(1);
    uint64_t n = c->x[2];
    if (!n) { c->x[0] = 0; return; }
    while (--n && *a && *a == *b) a++, b++;
    c->x[0] = (uint64_t)((int64_t)*a - (int64_t)*b);
}
void hle_memchr(Cpu *c) { c->x[0] = (uint64_t)(uintptr_t)memchr(P(0), (int)(uint8_t)c->x[1], c->x[2]); }

// nn::diag::detail::VAbortImpl(condition, function, file, line, Result*, UserExceptionInfo*, format, va_list): where
// every SDK assertion and abort ends. Its text names the failed check; the SDK's own only reaches svcBreak.
// (Two manglings: `St9__va_list` in one SDK, `RSt9__va_list` in another - firmware 15's sdk is the RSt one.)
static void vabort_impl(Cpu *c) {
    const char *cond = c->x[0] ? (const char *)P(0) : "", *fn = c->x[1] ? (const char *)P(1) : "",
               *file = c->x[2] ? (const char *)P(2) : "", *fmt = c->x[6] ? (const char *)P(6) : "";
    uint32_t result = c->x[4] ? *(const uint32_t *)P(4) : 0;
    FATAL("game abort: %s in %s (%s:%d), result %#x (module %u, description %u), message \"%s\" (lr %llx)\n", cond, fn,
          file, (int)c->x[3], result, result & 0x1ff, (result >> 9) & 0x1fff, fmt, (unsigned long long)c->x[30]);
}
void hle__ZN2nn4diag6detail10VAbortImplEPKcS3_S3_iPKNS_6ResultEPKNS_2os17UserExceptionInfoES3_St9__va_list(Cpu *c) { vabort_impl(c); }
void hle__ZN2nn4diag6detail10VAbortImplEPKcS3_S3_iPKNS_6ResultEPKNS_2os17UserExceptionInfoES3_RSt9__va_list(Cpu *c) { vabort_impl(c); }

// The C / C++ runtime's own stops, named so a boot stop says what called them (an abort() with no message is
// usually std::terminate, or a throw whose type never got caught: __cxa_throw carries the type_info).
void hle_abort(Cpu *c) {
    uint64_t off = 0;
    const char *s = loader_symbol_at(c->x[30], &off);
    FATAL("abort() from %s+%llx (lr %llx)\n", s ? s : "?", (unsigned long long)off, (unsigned long long)c->x[30]);
}
static const char *gstr(Cpu *c, int r) {  // (a guest C string argument, if it points into guest memory)
    uint64_t p = c->x[r];
    if (p < GUEST_LO || p + 1 >= GUEST_HI) return "?";
    const unsigned char *s = (const unsigned char *)(uintptr_t)p;
    int n = 0;
    while (n < 256 && s[n]) n++;
    return (const char *)s;
}
void hle___assert_fail(Cpu *c) {  // (expr, file, line, func)
    FATAL("assert failed: %s\n    in %s (%s:%d)\n", gstr(c, 0), gstr(c, 3), gstr(c, 1), (int)c->x[2]);
}
void hle___assert_func(Cpu *c) {  // (file, line, func, expr)
    FATAL("assert failed: %s\n    in %s (%s:%d)\n", gstr(c, 3), gstr(c, 2), gstr(c, 0), (int)c->x[1]);
}
void hle___stack_chk_fail(Cpu *c) {
    uint64_t off = 0;
    const char *s = loader_symbol_at(c->x[30], &off);
    FATAL("stack protector: __stack_chk_fail from %s+%llx (lr %llx)\n", s ? s : "?", (unsigned long long)off,
          (unsigned long long)c->x[30]);
}
void hle__ZSt9terminatev(Cpu *c) {
    uint64_t off = 0;
    const char *s = loader_symbol_at(c->x[30], &off);
    FATAL("std::terminate from %s+%llx (lr %llx)\n", s ? s : "?", (unsigned long long)off, (unsigned long long)c->x[30]);
}
// (kept for a symbol table that names it; not in hle_symbols.txt: a thrown exception may be caught, so the real
// one has to run)
void hle___cxa_throw(Cpu *c) {
    const char *tn = NULL;
    uint64_t ti = c->x[1];
    if (ti >= GUEST_LO && ti + 16 <= GUEST_HI) {
        uint64_t np = *(const uint64_t *)(uintptr_t)(ti + 8);
        if (np >= GUEST_LO && np < GUEST_HI) tn = (const char *)(uintptr_t)np;
    }
    uint64_t off = 0;
    const char *s = loader_symbol_at(c->x[30], &off);
    FATAL("__cxa_throw: type \"%s\" from %s+%llx (lr %llx)\n", tn ? tn : "?", s ? s : "?", (unsigned long long)off,
          (unsigned long long)c->x[30]);
}
