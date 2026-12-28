// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "UTScrollEffect.h"

static NSInteger CLDScrollMode(void) {
    return (CLDPerfMode() || UIAccessibilityIsReduceMotionEnabled()) ? 0 : UTScrollStyle(UTOption(@"feed.themeScroll", 0, 9));
}

static char utOriginalAlpha,kDotsKey, kNativeTransformKey, kAnimatedPages;
static void CLDRestorePageAlpha(UIView *cell) {
    NSNumber *alpha=objc_getAssociatedObject(cell,&utOriginalAlpha);
    if(!alpha)return;
    cell.layer.opacity=alpha.floatValue;
    objc_setAssociatedObject(cell,&utOriginalAlpha,nil,OBJC_ASSOCIATION_ASSIGN);
}
static void CLDFlat(UIView *cell) {
    NSValue *transform = objc_getAssociatedObject(cell, &kNativeTransformKey);
    if (!transform) return;
    CLDRestorePageAlpha(cell);
    cell.layer.transform = transform.CATransform3DValue;
    objc_setAssociatedObject(cell, &kNativeTransformKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CAShapeLayer *dots = objc_getAssociatedObject(cell, &kDotsKey);
    [dots removeFromSuperlayer];
}

// A display link can change owners before the previous pager settles.
static void CLDResetPages(UIScrollView *pager) {
    NSHashTable *active=objc_getAssociatedObject(pager,&kAnimatedPages);
    if(!active.count)return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    @try {
        for(UIView *cell in active.allObjects)CLDFlat(cell);
        [active removeAllObjects];
    } @finally { [CATransaction commit]; }
}

// The pages on screen: a table's / collection's visible cells, or a plain pager's page-tall children.
static NSArray<UIView *> *CLDPages(UIScrollView *sv) {
    if ([sv isKindOfClass:UITableView.class]) return ((UITableView *)sv).visibleCells;
    if ([sv isKindOfClass:UICollectionView.class]) return ((UICollectionView *)sv).visibleCells;
    NSMutableArray *out = [NSMutableArray array];
    CGFloat H = sv.bounds.size.height;
    for (UIView *v in sv.subviews) if (!v.hidden && v.bounds.size.height > H * 0.72 && v.bounds.size.height < H * 1.15 && v.bounds.size.width > sv.bounds.size.width * 0.85) [out addObject:v];
    return out;
}
static const void *kFeedKey = &kFeedKey;   // on a scroll view: @YES / @NO once known
void UTRegisterFeedPager(UIScrollView *pager) {
    if (pager) objc_setAssociatedObject(pager, kFeedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static BOOL CLDIsFeed(UIScrollView *sv) {
    NSNumber *known = objc_getAssociatedObject(sv, kFeedKey);
    if (known) return known.boolValue;
    CGSize b = sv.bounds.size;
    if (!sv.window || b.height < 100) return NO;   // not decided yet
    BOOL feed = NO;
    // until it is page-tall with more than one page loaded it is not judged (a feed opens with no videos yet)
    if (b.height < UIScreen.mainScreen.bounds.size.height * 0.6 || sv.contentSize.width > b.width + 1 || sv.contentSize.height < b.height * 1.5) return NO;
    {
        NSString *cn = NSStringFromClass(sv.class);
        if ([cn containsString:@"Feed"] && ([cn containsString:@"Table"] || [cn containsString:@"Collection"] || [cn containsString:@"Scroll"])) feed = YES;
        else if (sv.isPagingEnabled) {
            for (UIResponder *r = sv.nextResponder; r; r = r.nextResponder)
                if ([r isKindOfClass:UIViewController.class]) { feed = [NSStringFromClass(r.class) containsString:@"Feed"]; break; }
        }
        // never the comments, a profile grid or a horizontal pager inside a video
        if ([cn containsString:@"Comment"] || [cn containsString:@"Profile"] || [cn containsString:@"Live"]) feed = NO;
        // 2.1.45 (owner's video 2: «при анимации «Стопка» видео багается», a photo post with a tall screenshot): a post's own
        // vertical scroller (a long picture paged inside its page) was taken for the feed, and its slices were stacked.
        // The feed is never inside another vertical, screen-tall scroller (the feed itself); a horizontal pager around
        // it (TikTok's «Подписки / Рекомендации») is fine.
        CGFloat screenH = UIScreen.mainScreen.bounds.size.height;
        for (UIView *up = sv.superview; up && feed; up = up.superview) {
            if (![up isKindOfClass:UIScrollView.class]) continue;
            UIScrollView *o = (UIScrollView *)up;
            if (o.bounds.size.height >= screenH * 0.6 && o.contentSize.height > o.bounds.size.height * 1.5) feed = NO;
        }
    }
    objc_setAssociatedObject(sv, kFeedKey, @(feed), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return feed;
}

// 2.1.64 (owner's video: «анимация листания ломается»: black gaps, half pages, pages jumping): two mistakes. A page's place
// was read from its frame — for a bent page that is the box of the bent layer, so each frame fed on the last one's bend.
// And the page step was the feed's height, while a page of TikTok 48 is shorter (the tab bar's room): at rest a page was
// never quite at 0 and stayed bent, a black band beside it. Now the place comes from the page's centre and its own
// height (a transform does not move either), and a feed that has stopped is always flat.
static void CLDScrollApply(UIScrollView *tv) {
    NSInteger mode = CLDScrollMode();
    if (!mode || !tv.window || tv.bounds.size.height < 100) { CLDResetPages(tv); return; }
    CALayer *shown = tv.layer.presentationLayer;
    BOOL glide = !tv.isTracking && !tv.isDecelerating && tv.layer.animationKeys.count > 0;
    BOOL moving = tv.isTracking || tv.isDecelerating || glide;
    CGFloat y = glide && shown ? shown.bounds.origin.y : tv.contentOffset.y;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    NSArray<UIView *> *pages = CLDPages(tv);
    NSHashTable *active = objc_getAssociatedObject(tv, &kAnimatedPages);
    if (!active && mode && moving) {
        active = [NSHashTable weakObjectsHashTable];
        objc_setAssociatedObject(tv, &kAnimatedPages, active, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (UIView *cell in active.allObjects) {
        if (!mode || !moving || ![pages containsObject:cell]) {
            CLDFlat(cell);
            [active removeObject:cell];
        }
    }
    for (UIView *cell in pages) {
        CGFloat height = cell.bounds.size.height;
        if (!mode || !moving || height < tv.bounds.size.height * 0.5) continue;
        CGFloat position = (cell.center.y - height * cell.layer.anchorPoint.y - y) / height;
        if (fabs(position) < 0.002 || fabs(position) >= 1) {
            CLDFlat(cell);
            [active removeObject:cell];
            continue;
        }
        if (![active containsObject:cell]) {
            [active addObject:cell];
            objc_setAssociatedObject(cell, &kNativeTransformKey,
                                     [NSValue valueWithCATransform3D:cell.layer.transform], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        CAShapeLayer *dots = objc_getAssociatedObject(cell, &kDotsKey);
        if (mode == 3 && !dots) {
            dots = [CAShapeLayer layer];
            dots.zPosition = 100;
            objc_setAssociatedObject(cell, &kDotsKey, dots, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (dots && !dots.superlayer) [cell.layer addSublayer:dots];
        if(mode!=9)CLDRestorePageAlpha(cell);
        else if(!objc_getAssociatedObject(cell,&utOriginalAlpha))
            objc_setAssociatedObject(cell,&utOriginalAlpha,@(cell.layer.opacity),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UTScrollPaint(cell.layer, dots, mode, position);
    }
    [CATransaction commit];
}

// Every frame while the feed moves (and a little after the last move: the glide to the page).
static CADisplayLink *gScrollLink;
static __weak UIScrollView *gScrollTV;
static CFTimeInterval gScrollUntil;
@interface CLDScrollTicker : NSObject
@end
@implementation CLDScrollTicker
+ (void)tick:(CADisplayLink *)l {
    UIScrollView *tv = gScrollTV;
    BOOL moving = tv.layer.animationKeys.count > 0 || tv.isDragging || tv.isDecelerating;
    if (!tv.window || (!moving && CACurrentMediaTime() > gScrollUntil)) {
        [l invalidate];
        gScrollLink = nil;
        gScrollTV=nil;
        @try { if (tv) CLDResetPages(tv); } @catch (__unused NSException *e) {}
        return;
    }
    @try { CLDScrollApply(tv); } @catch (__unused NSException *e) {}
}
@end
static void CLDScrollKick(UIScrollView *tv) {
    if (CLDScrollMode() == 0) return;
    if(gScrollTV && gScrollTV!=tv)CLDResetPages(gScrollTV);
    gScrollTV = tv;
    gScrollUntil = CACurrentMediaTime() + 0.7;
    if (gScrollLink) return;
    gScrollLink = [CADisplayLink displayLinkWithTarget:CLDScrollTicker.class selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gScrollLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [gScrollLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

static const void *kTouchedKey = &kTouchedKey;   // pages were bent here once (set back flat when the mode is turned off)
static void CLDFeedMoved(UIScrollView *sv, BOOL animated) {
    NSInteger mode = CLDScrollMode();
    if (mode == 0) {
        if (objc_getAssociatedObject(sv, kTouchedKey)) {
            objc_setAssociatedObject(sv, kTouchedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDScrollApply(sv);
        }
        return;
    }
    if (!CLDIsFeed(sv)) return;
    objc_setAssociatedObject(sv, kTouchedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!animated) CLDScrollApply(sv);
    CLDScrollKick(sv);
}
%hook UIScrollView
- (void)setContentOffset:(CGPoint)o {
    %orig;
    @try { CLDFeedMoved((UIScrollView *)self, NO); } @catch (__unused NSException *e) {}
}
- (void)setContentOffset:(CGPoint)o animated:(BOOL)animated {
    %orig;
    @try { CLDFeedMoved((UIScrollView *)self, YES); } @catch (__unused NSException *e) {}
}
%end
// The classic feed lays its cells out again on its own: they are bent back right away.
%hook AWENewFeedTableView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDScrollMode() && CLDIsFeed((UIScrollView *)self)) CLDScrollApply((UIScrollView *)self); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init(AWENewFeedTableView = objc_getClass("AWENewFeedTableView") ?: objc_getClass("UITableView"));
}
