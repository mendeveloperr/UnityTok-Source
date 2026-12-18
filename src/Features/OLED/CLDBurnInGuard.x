// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// Антивыгорание OLED (feature.oledShift).
// 2.1.48 (owner: «при свайпах экран дёргается очень»; «улучши антивыгорание, пусть оно двигает элементы, но без багов, а
// также приглушает их свет»). Until 2.1.47 every app window was stretched and slid every 20 s: a swipe that met the 2.5 s
// glide saw its finger move inside the window, and every scroll jumped. Now the windows stay put. Only the elements that
// sit still over a playing video move: the feed's buttons and caption (TTKFeedInteractionMainView) and the tab bar
// (TTKTabBar). The list under them does not move, so swipes never feel it.
//   • Shift: a 4-point diamond around the centre, 2 pt, one step every 20 s, gliding 2.5 s.
//   • Dim: after 4 s without a touch these elements fade to 72 %; any touch brings them back in 0.15 s.
// TikTok's own transform / alpha on these views is kept: ours is applied on top of what TikTok last asked for.
#import "CLDBurnInGuard.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString * const kFlag = @"feature.oledShift";
static const NSTimeInterval kPeriod = 20.0;
static const CGFloat kStep = 2;          // pt
static const CGFloat kDim = 0.72;        // alpha factor while nothing is touched
static const NSTimeInterval kIdle = 4.0; // s without a touch before dimming

static BOOL gOn;
static CGPoint gOffset;
static CGFloat gDim = 1;
static CFTimeInterval gLastTouch;
static NSHashTable<UIView *> *gTargets;            // weak
static const void *kWantTKey = &kWantTKey;          // TikTok's own transform (NSValue)
static const void *kWantAKey = &kWantAKey;          // TikTok's own alpha (NSNumber)

static void CLDNoteTarget(UIView *v) {
    if (!gTargets) gTargets = [NSHashTable weakObjectsHashTable];
    [gTargets addObject:v];
}
static CGAffineTransform CLDTheirT(UIView *v) {
    NSValue *t = objc_getAssociatedObject(v, kWantTKey);
    return t ? t.CGAffineTransformValue : CGAffineTransformIdentity;
}
static CGFloat CLDTheirA(UIView *v) {
    NSNumber *a = objc_getAssociatedObject(v, kWantAKey);
    return a ? a.doubleValue : 1;
}
static BOOL gApplying;
static void CLDApplyTo(UIView *v) {
    gApplying = YES;
    CGAffineTransform t = CLDTheirT(v);
    v.transform = gOn ? CGAffineTransformTranslate(t, gOffset.x, gOffset.y) : t;
    // 2.1.54: the alpha is TikTok's own again (no dimming); written back only where it was changed before
    if (objc_getAssociatedObject(v, kWantAKey) && fabs(v.alpha - CLDTheirA(v)) > 0.001) v.alpha = CLDTheirA(v);
    gApplying = NO;
}
static void CLDApplyAll(NSTimeInterval duration) {
    NSArray *views = gTargets.allObjects;
    if (!views.count) return;
    void (^go)(void) = ^{ for (UIView *v in views) CLDApplyTo(v); };
    if (duration <= 0) { go(); return; }
    [UIView animateWithDuration:duration delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut
                     animations:go completion:nil];
}

void CLDBurnInTouched(void) {
    if (!gOn) return;
    gLastTouch = CACurrentMediaTime();
    if (gDim < 1) { gDim = 1; CLDApplyAll(0.15); }
}

@implementation CLDBurnInGuard {
    NSTimer *_shift, *_idle;
    NSInteger _step;
}
+ (instancetype)shared {
    static CLDBurnInGuard *s; static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CLDBurnInGuard new]; });
    return s;
}
- (instancetype)init {
    if ((self = [super init]))
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:CLDSettingsDidChangeNotification object:nil];
    return self;
}
- (void)refresh {
    BOOL on = [CLDSettings.shared boolForKey:kFlag];
    if (on == gOn) return;
    gOn = on;
    [_shift invalidate]; [_idle invalidate]; _shift = _idle = nil;
    if (on) {
        gLastTouch = CACurrentMediaTime();
        _shift = [NSTimer scheduledTimerWithTimeInterval:kPeriod target:self selector:@selector(tick) userInfo:nil repeats:YES];
        _shift.tolerance = 2;
        _idle = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(idleCheck) userInfo:nil repeats:YES];
        _idle.tolerance = 0.3;
        CLDLog(@"OLED anti burn-in: on (elements ±%.0f pt every %.0f s, dim %.0f%% after %.0f s)", kStep, kPeriod, kDim * 100, kIdle);
    } else {
        gOffset = CGPointZero; gDim = 1;
        CLDLog(@"OLED anti burn-in: off");
    }
    CLDApplyAll(on ? 0 : 0.3);
}
- (void)tick {
    static const CGPoint kCycle[4] = {{-1, 0}, {0, 1}, {1, 0}, {0, -1}};
    CGPoint u = kCycle[_step++ & 3];
    CGFloat px = UIScreen.mainScreen.scale ?: 2;
    gOffset = CGPointMake(round(kStep * u.x * px) / px, round(kStep * u.y * px) / px);
    CLDApplyAll(2.5);
}
// 2.1.54 (owner: «при листании интерфейс иногда становится прозрачным, как будто не долистнул видео»): the dimming after
// 4 s without a touch missed the feed's own swipes, so the feed's buttons and words stayed at 72 %. No dimming any more.
- (void)idleCheck {
    if (YES) return;
    if (gDim < 1 || CACurrentMediaTime() - gLastTouch < kIdle) return;
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    gDim = kDim;
    CLDApplyAll(1.0);
}
- (void)holdForSheet {}
@end

%hook TTKFeedInteractionMainView
- (void)didMoveToWindow { %orig; if (((UIView *)self).window) { CLDNoteTarget((UIView *)self); if (gOn) CLDApplyTo((UIView *)self); } }
- (void)setTransform:(CGAffineTransform)t {
    if (gApplying) { %orig; return; }
    objc_setAssociatedObject(self, kWantTKey, [NSValue valueWithCGAffineTransform:t], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(gOn ? CGAffineTransformTranslate(t, gOffset.x, gOffset.y) : t);
}
- (void)setAlpha:(CGFloat)a {
    if (gApplying) { %orig; return; }
    objc_setAssociatedObject(self, kWantAKey, @(a), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(a);
}
%end
%hook TTKTabBar
- (void)didMoveToWindow { %orig; if (((UIView *)self).window) { CLDNoteTarget((UIView *)self); if (gOn) CLDApplyTo((UIView *)self); } }
- (void)setTransform:(CGAffineTransform)t {
    if (gApplying) { %orig; return; }
    objc_setAssociatedObject(self, kWantTKey, [NSValue valueWithCGAffineTransform:t], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(gOn ? CGAffineTransformTranslate(t, gOffset.x, gOffset.y) : t);
}
- (void)setAlpha:(CGFloat)a {
    if (gApplying) { %orig; return; }
    objc_setAssociatedObject(self, kWantAKey, @(a), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(a);
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
