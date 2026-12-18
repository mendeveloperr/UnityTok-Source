// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.62 (owner: «добавь детект логов странного отображения интерфейса»): every 20 s while the app is in front, the screen
// on top is looked over for what a person would call «drawn wrong», and what is found goes to the server as a report
// (once per screen and kind in a run, through CLDAutoReport.m):
//   • overlap: a view of the mod lying over a piece of TikTok's text or a button (more than a third of the smaller one);
//   • bad frame: a view of the mod with a NaN, endless or huge frame;
//   • dead cover: a visible view nearly the size of the window, in front of the screen, that takes no touch and is not
//     see-through (the «nothing can be pressed» case).
// Cheap: one walk of at most 2500 views, only of the key window, only while the app is active.
#import <UIKit/UIKit.h>
#import "CLDLogger.h"
#import "CLDSettings.h"

void CLDAutoReportUI(NSString *kind, NSString *text);   // CLDAutoReport.m
BOOL CLDModDisabled(void);

static BOOL CLDUIOurs(UIView *v) {
    for (UIView *x = v; x; x = x.superview) if ([NSStringFromClass(x.class) hasPrefix:@"CLD"]) return YES;
    return NO;
}
static BOOL CLDUIShown(UIView *v, UIWindow *w) {
    for (UIView *x = v; x && x != w; x = x.superview) if (x.hidden || x.alpha < 0.05) return NO;
    return YES;
}
static NSString *CLDUIDesc(UIView *v, UIWindow *w) {
    CGRect r = [v convertRect:v.bounds toView:w];
    NSString *text = [v isKindOfClass:UILabel.class] ? ((UILabel *)v).text : [v isKindOfClass:UIButton.class] ? [(UIButton *)v titleForState:UIControlStateNormal] : nil;
    return [NSString stringWithFormat:@"%@ %@%@ in %@", NSStringFromClass(v.class), NSStringFromCGRect(r),
            text.length ? [NSString stringWithFormat:@" «%@»", text.length > 30 ? [text substringToIndex:30] : text] : @"",
            v.superview ? NSStringFromClass(v.superview.class) : @"-"];
}

static void CLDUICheckNow(void) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    UIWindow *w = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class] || sc.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *x in ((UIWindowScene *)sc).windows) if (x.isKeyWindow) w = x;
    }
    if (!w) return;
    UIViewController *top = w.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    NSString *screen = top ? NSStringFromClass(top.class) : @"?";
    static NSMutableSet<NSString *> *told;
    if (!told) told = [NSMutableSet set];

    NSMutableArray<UIView *> *ours = [NSMutableArray array], *theirs = [NSMutableArray array];
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:w];
    NSUInteger seen = 0;
    CGRect wb = w.bounds;
    UIView *cover = nil;
    while (q.count && seen < 2500) {
        UIView *v = q.lastObject; [q removeLastObject];
        seen++;
        if (v.hidden || v.alpha < 0.05) continue;
        CGRect f = v.frame;
        BOOL mine = [NSStringFromClass(v.class) hasPrefix:@"CLD"];
        if (mine && (isnan(f.origin.x) || isnan(f.origin.y) || isnan(f.size.width) || isnan(f.size.height) || isinf(f.size.width) ||
                     f.size.width > 20000 || f.size.height > 20000)) {
            NSString *k = [@"frame|" stringByAppendingString:NSStringFromClass(v.class)];
            if (![told containsObject:k]) { [told addObject:k]; CLDAutoReportUI(@"bad frame", [NSString stringWithFormat:@"%@ on %@", CLDUIDesc(v, w), screen]); }
            continue;
        }
        if (mine && (v.bounds.size.width >= 12 && v.bounds.size.height >= 12)) [ours addObject:v];
        else if (!CLDUIOurs(v) && ([v isKindOfClass:UILabel.class] || [v isKindOfClass:UIButton.class]) && v.bounds.size.width >= 16 && v.bounds.size.height >= 10) [theirs addObject:v];
        // a big, opaque, touch-less view in front of everything that came before it
        if (v != w && !v.userInteractionEnabled && v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.9) {
            CGRect r = [v convertRect:v.bounds toView:w];
            if (r.size.width >= wb.size.width * 0.95 && r.size.height >= wb.size.height * 0.9 && CLDUIShown(v, w)) cover = v;
        }
        [q addObjectsFromArray:v.subviews];
    }
    if (cover) {
        NSString *k = [@"cover|" stringByAppendingString:screen];
        if (![told containsObject:k]) { [told addObject:k]; CLDAutoReportUI(@"dead cover", [NSString stringWithFormat:@"%@ on %@", CLDUIDesc(cover, w), screen]); }
    }
    // overlaps: a piece of the mod over TikTok's text or buttons
    for (UIView *m in ours) {
        if (!CLDUIShown(m, w) || m.bounds.size.width * m.bounds.size.height > wb.size.width * wb.size.height * 0.3) continue;   // full-screen layers of ours are meant to cover
        CGRect a = [m convertRect:m.bounds toView:w];
        for (UIView *t in theirs) {
            if ([t isDescendantOfView:m] || [m isDescendantOfView:t] || !CLDUIShown(t, w)) continue;
            CGRect b = [t convertRect:t.bounds toView:w];
            CGRect x = CGRectIntersection(a, b);
            if (CGRectIsNull(x)) continue;
            CGFloat small = MIN(a.size.width * a.size.height, b.size.width * b.size.height);
            if (small <= 0 || x.size.width * x.size.height < small / 3) continue;
            NSString *k = [NSString stringWithFormat:@"overlap|%@|%@|%@", screen, NSStringFromClass(m.class), NSStringFromClass(t.class)];
            if ([told containsObject:k]) continue;
            [told addObject:k];
            CLDAutoReportUI(@"overlap", [NSString stringWithFormat:@"%@\n  over %@\n  on %@", CLDUIDesc(m, w), CLDUIDesc(t, w), screen]);
        }
    }
}

__attribute__((constructor)) static void CLDUICheckStart(void) {
    if (CLDModDisabled()) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSTimer *t = [NSTimer scheduledTimerWithTimeInterval:20 repeats:YES block:^(__unused NSTimer *x) {
            @try { CLDUICheckNow(); } @catch (__unused NSException *e) {}
        }];
        t.tolerance = 5;
    });
}
