// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "CLDBrandLock.h"
#import "CLDLogger.h"

// Authorship watermark. The features only run while this exact line is intact in the
// binary; rebranding means editing it, which changes the hash and turns everything off.
static const char kBrand[] =
    "UnityTok — modified TikTok client. Based on a third-party mod. Credit belongs to its original authors. "
    "Do not rebrand or pass this off as your own work.";

// FNV-1a (64-bit) over the bytes of kBrand (without the trailing NUL).
static uint64_t CLDFNV1a(const char *p, size_t n) {
    uint64_t h = 1469598103934665603ULL;
    for (size_t i = 0; i < n; i++) { h ^= (uint8_t)p[i]; h *= 1099511628211ULL; }
    return h;
}

// Hash of kBrand as published. Regenerate with tools when kBrand changes.
#define CLD_BRAND_HASH 0x866085F158ABEE5FULL

BOOL CLDBrandOK(void) {
    static BOOL ok;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        ok = (CLDFNV1a(kBrand, sizeof(kBrand) - 1) == CLD_BRAND_HASH);
        if (!ok) CLDLog(@"brand: authorship line changed — features off");
    });
    return ok;
}
