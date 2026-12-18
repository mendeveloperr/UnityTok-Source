// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «Моушен блюр» (fun.motionBlur). 2.1.22 (owner: «откати моушен блюр до версии 2.1.18»): this is the 2.1.18 file again.
// 2.1.17 (owner: «моушен блюр полностью переделай и возьми с the reference»): rebuilt on the reference's
// mechanism. Whatever scrolls is blurred along the way it moves, as much as it moves: the feed going to the next video
// is smeared up and down, a row sideways. Each frame a list says how far it moved since the last one; that distance is
// the blur, in its own direction — up at once with the speed, down softly as it stops (×0.72 a frame, gone under 0.6 pt).
// the reference's numbers: blur = distance per frame × (0.15 + 0.45 × strength), strength 50 % → ×0.375, at most 28 pt.
//
// How it is drawn here: a live blur of what lies under it (CABackdropLayer, the render server's own, a playing video
// included) laid right over the list — the list's content blurs, what TikTok draws over the list stays sharp. A
// Gaussian blur is round; to make it run along the motion the blur layer is squeezed along that axis four times and
// stretched back, so the same blur reaches four times as far along the motion as across it.
// Nothing exists while nothing scrolls; the display link runs only while a blur is up. Off in Low Power Mode.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSettings.h"
#import "CLDLogger.h"

static BOOL gOn = NO;
static BOOL gLight = NO;
static CGFloat gStrength=1,gDecay=.115;
static void CLDReadBlurSettings(void) {
    NSInteger strength=[CLDSettings.shared integerForKey:@"fun.blurStrength"];
    NSInteger decay=[CLDSettings.shared integerForKey:@"fun.blurDecay"];
    gStrength=strength==1?.55:strength==2?1.45:1;
    gDecay=decay==1?.075:decay==2?.18:.115;
 gOn = [CLDSettings.shared boolForKey:@"fun.motionBlur"]; gLight = [CLDSettings.shared perfMode]; }

static const CGFloat kGain = 0.22;   // the reference: 0.15 + 0.45 × strength, at its default strength
static const CGFloat kMost = 13;                  // pt
static const CGFloat kSqueeze = 2.8;                // how much longer the blur is along the motion than across it

// The blur over one list: a backdrop layer with a Gaussian filter, squeezed along the motion.
@interface CLDMotionVeil : UIView
@property (nonatomic, weak) UIScrollView *source;
@property (nonatomic) CGPoint last;
@property (nonatomic) BOOL known;
@property (nonatomic) CGFloat blurX, blurY, shown;
@property (nonatomic) BOOL vertical;
@property (nonatomic) CFTimeInterval idleSince, sampleTime;
@end
@implementation CLDMotionVeil
+ (Class)layerClass {
    Class c = NSClassFromString(@"CABackdropLayer");
    return c ?: CALayer.class;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        Class F = NSClassFromString(@"CAFilter");
        SEL make = NSSelectorFromString(@"filterWithType:");
        if (F && [F respondsToSelector:make]) {
            @try {
                id blur = ((id (*)(id, SEL, id))objc_msgSend)(F, make, @"gaussianBlur");
                [blur setValue:@"blur" forKey:@"name"];
                [blur setValue:@0 forKey:@"inputRadius"];
                [blur setValue:@YES forKey:@"inputNormalizeEdges"];
                if (blur) self.layer.filters = @[blur];
                [self.layer setValue:@0.5 forKey:@"scale"];   // half resolution: a moving blur needs no more
            } @catch (__unused NSException *e) {}
        }
    }
    return self;
}
- (BOOL)live { return [self.layer isKindOfClass:NSClassFromString(@"CABackdropLayer")] && self.layer.filters.count; }
// Over the list's frame, squeezed along the motion (see above), the blur radius in the squeezed space.
- (void)placeOver:(UIScrollView *)sv radius:(CGFloat)r vertical:(BOOL)vertical {
    CGRect f = sv.frame;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.transform = CGAffineTransformIdentity;
    self.bounds = CGRectMake(0, 0, vertical ? f.size.width : f.size.width / kSqueeze, vertical ? f.size.height / kSqueeze : f.size.height);
    self.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
    self.transform = vertical ? CGAffineTransformMakeScale(1, kSqueeze) : CGAffineTransformMakeScale(kSqueeze, 1);
    @try { [self.layer setValue:@(r / kSqueeze) forKeyPath:@"filters.blur.inputRadius"]; } @catch (__unused NSException *e) {}
    self.alpha=MIN(1.,r/2.5);
    self.hidden = r<=0;
    [CATransaction commit];
}
@end

static NSHashTable<CLDMotionVeil *> *gVeils;
static CADisplayLink *gLink;
static const void *kVeilKey = &kVeilKey;

static void CLDDropVeil(CLDMotionVeil *v) {
    UIScrollView *sv = v.source;
    if (sv) objc_setAssociatedObject(sv, kVeilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [v removeFromSuperview];
    [gVeils removeObject:v];
}

// Where the list is on screen now (an animated glide has it only in the presentation).
static CGPoint CLDShownOffset(UIScrollView *sv) {
    CALayer *p = sv.layer.presentationLayer;
    return p ? p.bounds.origin : sv.contentOffset;
}

@interface CLDMotionClock : NSObject
@end
@implementation CLDMotionClock
+ (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    for (CLDMotionVeil *v in gVeils.allObjects) {
        UIScrollView *sv = v.source;
        if (!gOn || !sv || !sv.window || !sv.superview || sv.hidden || NSProcessInfo.processInfo.lowPowerModeEnabled) { CLDDropVeil(v); continue; }
        CGPoint o = CLDShownOffset(sv);
        if (!v.known) { v.last = o; v.sampleTime=now; v.known = YES; continue; }
        CGFloat dx = fabs(o.x - v.last.x), dy = fabs(o.y - v.last.y);
        v.last = o;
        // 2.1.67 (owner's video: a swipe back on a profile's «Репосты» flashed the whole grid blurred, nothing moved):
        // only a list the finger drives, or one gliding on, smears. TikTok setting an offset by itself (a pager put back
        // on its page, a list reset) is a jump, not a motion: a step of more than 40% of the list in one frame, too.
        CALayer *pl = sv.layer.presentationLayer;
        BOOL gliding = pl && !CGPointEqualToPoint(pl.bounds.origin, sv.contentOffset);
        BOOL driven = sv.isTracking || sv.isDragging || sv.isDecelerating || gliding;
        if (!driven || dx > sv.bounds.size.width * 0.4) dx = 0;
        if (!driven || dy > sv.bounds.size.height * 0.4) dy = 0;
        CGFloat dt=MAX(1./120.,MIN(.05,now-v.sampleTime));
        v.sampleTime=now;
        CGFloat limit=gStrength*(gLight ? kMost*.6 : kMost);
        CGFloat x=limit*tanh(dx*gStrength*kGain/(60*dt*limit));
        CGFloat y=limit*tanh(dy*gStrength*kGain/(60*dt*limit));
        v.blurX+=(x-v.blurX)*(1-exp(-dt/(fabs(x)>fabs(v.blurX)?.064:gDecay)));
        v.blurY+=(y-v.blurY)*(1-exp(-dt/(fabs(y)>fabs(v.blurY)?.064:gDecay)));
        if(v.blurX<.25 && x<.25)v.blurX=0;
        if(v.blurY<.25 && y<.25)v.blurY=0;
        BOOL vertical=v.vertical ? v.blurY*1.3>=v.blurX : v.blurY>v.blurX*1.3;
        CGFloat r=MAX(v.blurX,v.blurY);
        if (v.superview != sv.superview) [sv.superview insertSubview:v aboveSubview:sv];
        if ((!r && v.shown) || fabs(r - v.shown) >= 0.18 || vertical != v.vertical || !CGPointEqualToPoint(v.center, CGPointMake(CGRectGetMidX(sv.frame), CGRectGetMidY(sv.frame)))) {
            v.shown = r;
            v.vertical = vertical;
            [v placeOver:sv radius:r vertical:vertical];
        }
        if (r > 0) v.idleSince = 0;
        else if (!v.idleSince) v.idleSince = now;
        else if (now - v.idleSince > 0.4) CLDDropVeil(v);   // still for a while: gone until it moves again
    }
    if (!gVeils.count) { [l invalidate]; gLink = nil; }
}
@end

static void CLDStartClock(void) {
    if (gLink) return;
    gLink = [CADisplayLink displayLinkWithTarget:CLDMotionClock.class selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gLink.preferredFrameRateRange = gLight ? CAFrameRateRangeMake(20, 30, 30) : CAFrameRateRangeMake(30, 60, 60);   // 2.1.48: the blur is read at 60, not 120
    [gLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

// Which lists blur: the feeds, comments, and any big list or page that really scrolls (profiles, grids, inbox, search).
static const void *kPlaceKey = &kPlaceKey;
static BOOL CLDBlurPlace(UIScrollView *sv) {
    // 2.1.67: the answer is kept a second, yes or no: a profile's pager grows from half the screen to all of it as the
    // header scrolls away, and a «yes» kept for good blurred it as a full-screen pager.
    NSNumber *known = objc_getAssociatedObject(sv, kPlaceKey);
    if (known && fabs(CACurrentMediaTime() - fabs(known.doubleValue)) < 1.0) return known.doubleValue > 0;
    BOOL ok = NO;
    NSString *n = NSStringFromClass(sv.class);
    if ([n containsString:@"FeedTableView"] || [n isEqualToString:@"TTKStory2FeedCollectionView"]) ok = YES;
    id dl = [sv respondsToSelector:@selector(delegate)] ? sv.delegate : nil;
    if (!ok && dl && [NSStringFromClass([dl class]) containsString:@"Comment"]) ok = YES;
    if (!ok && sv.window && ![sv isKindOfClass:UITextView.class]) {
        CGFloat H = sv.window.bounds.size.height, W = sv.window.bounds.size.width;
        BOOL scrollsY = sv.contentSize.height > sv.bounds.size.height * 1.2;
        BOOL scrollsX = sv.contentSize.width > sv.bounds.size.width * 1.2;
        if ((scrollsY || scrollsX || sv.pagingEnabled) && sv.bounds.size.height >= H * 0.3 && sv.bounds.size.width >= W * 0.6) ok = YES;
        // 2.1.63 (owner's video: switching «Подписки» ↔ «Рекомендации» by a swipe, everything jerks): a pager of whole
        // pages sideways (the feed's top tabs, a profile's tabs) got a live blur over the whole screen, made and dropped on
        // every switch. Only lists blur; a full-screen pager does not.
        // 2.1.67: any sideways list as wide as the screen is a pager of pages (a profile's tabs, at any height, with or
        // without iOS paging): none of them blurs.
        if (ok && scrollsX && !scrollsY && (sv.pagingEnabled || sv.bounds.size.width >= W * 0.9)) ok = NO;
    }
    if (sv.window) objc_setAssociatedObject(sv, kPlaceKey, @(ok ? CACurrentMediaTime() : -CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return ok;
}

static void CLDBlurNoteOffset(UIScrollView *sv) {
    if (objc_getAssociatedObject(sv, kVeilKey)) return;   // already watched: the clock reads it every frame
    if (sv.bounds.size.width < 200 || sv.bounds.size.height < 200 || !sv.window || !sv.superview) return;
    if ([sv isKindOfClass:UITextView.class] || NSProcessInfo.processInfo.lowPowerModeEnabled) return;
    for (UIView *v = sv; v; v = v.superview) if ([NSStringFromClass(v.class) hasPrefix:@"CLD"]) return;
    if (!CLDBlurPlace(sv)) return;
    // 2.1.48 (owner: «свайпы в профиле дёргаются»): a profile nests lists (the page, the tabs' pager, each tab's grid) and
    // each got its own full-screen live blur, several at once. One veil at a time now: a still one gives way, a moving one
    // keeps it.
    for (CLDMotionVeil *other in gVeils.allObjects) {
        if (other.source == sv) return;
        if (other.shown > 0) return;
        CLDDropVeil(other);
    }
    CLDMotionVeil *veil = [[CLDMotionVeil alloc] initWithFrame:sv.frame];
    if (![veil live]) return;
    veil.source = sv;
    veil.hidden = YES;
    [sv.superview insertSubview:veil aboveSubview:sv];
    objc_setAssociatedObject(sv, kVeilKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gVeils) gVeils = [NSHashTable hashTableWithOptions:NSPointerFunctionsStrongMemory];
    [gVeils addObject:veil];
    static int logged;
    if (logged++ < 3) CLDLog(@"motion blur: over %@", NSStringFromClass(sv.class));
    CLDStartClock();
}

%hook UIScrollView
- (void)setContentOffset:(CGPoint)offset {
    %orig;
    if (!gOn) return;
    @try { CLDBlurNoteOffset((UIScrollView *)self); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;   // 2.1.1 version gate: a revoked version installs nothing
    CLDReadBlurSettings();
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) {
        CLDReadBlurSettings();
        if (!gOn) for (CLDMotionVeil *v in gVeils.allObjects) CLDDropVeil(v);
    }];
}
