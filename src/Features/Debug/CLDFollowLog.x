// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.48 (owner: «когда подписываешься, сразу отписывается + у тебя в профиле не показывает подписку на него»): the journal
// notes every follow and unfollow TikTok sends and how the server answered, so the next report shows who took it back
// (the server's answer, or another call to unfollow right after). Nothing is changed in the calls.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDLogger.h"

// A block's own signature (when the compiler kept one): which of its first arguments are objects.
struct CLDBlockDesc { unsigned long reserved, size; void *rest[]; };
struct CLDBlockLayout { void *isa; int flags, reserved; void *invoke; struct CLDBlockDesc *desc; };
static NSMethodSignature *CLDBlockSig(id block) {
    struct CLDBlockLayout *b = (__bridge void *)block;
    if (!b || !(b->flags & (1 << 30))) return nil;   // BLOCK_HAS_SIGNATURE
    int i = (b->flags & (1 << 25)) ? 2 : 0;          // BLOCK_HAS_COPY_DISPOSE: copy + dispose come first
    const char *sig = b->desc->rest[i];
    if (!sig) return nil;
    @try { return [NSMethodSignature signatureWithObjCTypes:sig]; } @catch (__unused NSException *e) { return nil; }
}
static NSString *CLDFollowDescribeObj(id o) {
    if (!o) return @"nil";
    NSMutableString *d = [NSMutableString stringWithString:NSStringFromClass([o class])];
    if ([o isKindOfClass:NSError.class]) { [d appendFormat:@" %@ %ld %@", ((NSError *)o).domain, (long)((NSError *)o).code, ((NSError *)o).localizedDescription]; return d; }
    if ([o isKindOfClass:NSNumber.class]) return [o description];
    for (NSString *k in @[@"statusCode", @"status_code", @"statusMsg", @"status_msg", @"followStatus", @"follow_status"]) {
        @try {
            if (![o respondsToSelector:NSSelectorFromString(k)]) continue;
            id v = [o valueForKey:k];
            if (v) [d appendFormat:@" %@=%@", k, v];
        } @catch (__unused NSException *e) {}
    }
    return d;
}
static NSString *CLDFollowTarget(id who) {
    if (!who) return @"?";
    for (NSString *k in @[@"userID", @"uid", @"toUserID", @"secUserID"]) {
        @try { if ([who respondsToSelector:NSSelectorFromString(k)]) { id v = [who valueForKey:k]; if (v) return [v description]; } } @catch (__unused NSException *e) {}
    }
    return NSStringFromClass([who class]);
}
typedef void (^CLDAnyDone)(void *, void *, void *);
static id CLDWrapDone(id done, NSString *what, NSString *target) {
    if (!done) return done;
    NSMethodSignature *sig = CLDBlockSig(done);
    if (!sig) return done;   // no signature: the answer is not looked at
    NSUInteger n = sig.numberOfArguments;   // argument 0 is the block itself
    if (n > 4) return done;
    for (NSUInteger i = 1; i < n; i++) {   // only word-sized arguments pass through untouched
        char t = [sig getArgumentTypeAtIndex:i][0];
        if (!strchr("@^qQiIBcClLsS*#:", t)) return done;
    }
    unsigned objMask = 0;   // bit i: argument i+1 is an object (arrays cannot be captured by blocks)
    for (NSUInteger i = 1; i < n; i++) if ([sig getArgumentTypeAtIndex:i][0] == '@') objMask |= 1u << (i - 1);
    CLDAnyDone orig = done;
    CFTimeInterval t0 = CACurrentMediaTime();
    return [^(void *a, void *b, void *c) {
        void *args[3] = { a, b, c };
        NSMutableArray *parts = [NSMutableArray array];
        for (int i = 0; i < 3 && i + 1 < (int)n; i++)
            [parts addObject:(objMask >> i) & 1 ? CLDFollowDescribeObj((__bridge id)args[i]) : [NSString stringWithFormat:@"%ld", (long)(intptr_t)args[i] & 0xff]];
        CLDLog(@"follow: %@ %@ answered in %.1f s: %@", what, target, CACurrentMediaTime() - t0, [parts componentsJoinedByString:@" | "]);
        orig(a, b, c);
    } copy];
}

%hook AWEUserRelationServiceImpl
+ (void)follow:(id)who isForceOnlyOneRequestInAir:(BOOL)one completion:(id)done {
    NSString *t = CLDFollowTarget(who);
    CLDLog(@"follow: follow %@ sent (%@)", t, NSStringFromClass([who class]));
    %orig(who, one, CLDWrapDone(done, @"follow", t));
}
+ (void)unfollow:(id)who isForceOnlyOneRequestInAir:(BOOL)one completion:(id)done {
    NSString *t = CLDFollowTarget(who);
    CLDLog(@"follow: unfollow %@ sent (%@)", t, [NSThread callStackSymbols].count > 3 ? [[NSThread callStackSymbols][2] substringFromIndex:MIN((NSUInteger)40, [[NSThread callStackSymbols][2] length])] : @"");
    %orig(who, one, CLDWrapDone(done, @"unfollow", t));
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class c = objc_getClass("AWEUserRelationServiceImpl");
    if (!c) return;
    // the shape written against: a class method taking (id, BOOL, block)
    Method f = class_getClassMethod(c, @selector(follow:isForceOnlyOneRequestInAir:completion:));
    Method u = class_getClassMethod(c, @selector(unfollow:isForceOnlyOneRequestInAir:completion:));
    if (!f || !u || method_getNumberOfArguments(f) != 5 || method_getNumberOfArguments(u) != 5) return;
    %init;
}
