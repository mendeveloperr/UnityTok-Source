// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «Частицы» (2.1.48, owner: «добавь частицы: снег, листья, дождь, своя картинка, которые плавно падают в профиле/чатах,
// мелкие, и просто падают»). particles.kind: 0 off, 1 snow, 2 leaves, 3 rain, 4 own picture (Documents/UnityTok/particles/
// own.png); particles.where: 0 profile and chats, 1 profile, 2 chats. A Core Animation emitter over the screen that takes
// no touches: the render server moves the flakes, nothing runs per frame in the app.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDFiles.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
static BOOL UTWinterSnow(void) {
    return CLDTheme.shared.winter && [CLDSettings.shared boolForKey:@"winter.snow"] && !UIAccessibilityIsReduceMotionEnabled();
}

static NSInteger CLDParticleKind(void) { if (UTWinterSnow()) return 1;
    if (![CLDSettings.shared boolForKey:@"particles.enabled"]) return 0;
    NSInteger k = [CLDSettings.shared integerForKey:@"particles.kind"]; return k >= 1 && k <= 4 ? k : 1; }
// 2.1.54 (owner: «сделай, чтобы частицы можно было прям везде врубить; настройка плотности, скорости»): 3 = everywhere (a
// window of their own over the app that takes no touches); particles.density 0.25–3 and particles.speed 0.3–3 multiply.
static NSInteger CLDParticleWhere(void) { if (UTWinterSnow()) return 3; NSInteger w = [CLDSettings.shared integerForKey:@"particles.where"]; return w >= 0 && w <= 3 ? w : 0; }
static double CLDParticleMul(NSString *key, double lo, double hi) {
    id v = [CLDSettings.shared objectForKey:key];
    double d = [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : 1;
    return d >= lo && d <= hi ? d : 1;
}
NSURL *CLDParticleOwnURL(void) { return [CLDFilesDir(@"particles") URLByAppendingPathComponent:@"own.png"]; }
// The settings' «Своя картинка»: kept at most 96 px on the long side (the particle is drawn about 16 pt).
void CLDParticleSaveImage(UIImage *img) {
    if (!img.size.width || !img.size.height) return;
    CGFloat k = MIN(1, 96 / MAX(img.size.width * img.scale, img.size.height * img.scale));
    CGSize s = CGSizeMake(round(img.size.width * img.scale * k), round(img.size.height * img.scale * k));
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat formatForTraitCollection:[UITraitCollection traitCollectionWithDisplayScale:1]];
    f.opaque = NO;
    UIImage *small = [[[UIGraphicsImageRenderer alloc] initWithSize:s format:f] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        [img drawInRect:CGRectMake(0, 0, s.width, s.height)];
    }];
    [UIImagePNGRepresentation(small) writeToURL:CLDParticleOwnURL() atomically:YES];
}
BOOL CLDParticleHasOwn(void) { return [NSFileManager.defaultManager fileExistsAtPath:CLDParticleOwnURL().path]; }

static UIImage *CLDDraw(CGSize s, void (^draw)(CGContextRef c)) {
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
    f.opaque = NO;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:s format:f] imageWithActions:^(UIGraphicsImageRendererContext *rc) { draw(rc.CGContext); }];
}
static UIImage *CLDFlake(void) {
    return CLDDraw(CGSizeMake(10, 10), ^(CGContextRef c) {
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGFloat comps[] = { 1, 1, 1, 0.95,   1, 1, 1, 0 };
        CGFloat locs[] = { 0.35, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, comps, locs, 2);
        CGContextDrawRadialGradient(c, g, CGPointMake(5, 5), 0, CGPointMake(5, 5), 5, 0);
        CGGradientRelease(g); CGColorSpaceRelease(sp);
    });
}
static UIImage *CLDLeaf(UIColor *col) {
    return CLDDraw(CGSizeMake(14, 14), ^(CGContextRef c) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(2, 12)];
        [p addCurveToPoint:CGPointMake(12, 2) controlPoint1:CGPointMake(2, 5) controlPoint2:CGPointMake(6, 2)];
        [p addCurveToPoint:CGPointMake(2, 12) controlPoint1:CGPointMake(12, 8) controlPoint2:CGPointMake(8, 12)];
        [col setFill]; [p fill];
        [[UIColor colorWithWhite:0 alpha:0.18] setStroke];
        UIBezierPath *v = [UIBezierPath bezierPath];
        [v moveToPoint:CGPointMake(3, 11)]; [v addLineToPoint:CGPointMake(10, 4)];
        v.lineWidth = 0.8; [v stroke];
    });
}
static UIImage *CLDDrop(void) {
    return CLDDraw(CGSizeMake(2, 14), ^(CGContextRef c) {
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGFloat comps[] = { 0.75, 0.85, 1, 0,   0.75, 0.85, 1, 0.75 };
        CGFloat locs[] = { 0, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, comps, locs, 2);
        CGContextDrawLinearGradient(c, g, CGPointMake(1, 0), CGPointMake(1, 14), 0);
        CGGradientRelease(g); CGColorSpaceRelease(sp);
    });
}
static UIImage *CLDOwnParticle(void) {
    static UIImage *img; static NSDate *seen;
    NSURL *u = CLDParticleOwnURL();
    NSDate *m = [[NSFileManager.defaultManager attributesOfItemAtPath:u.path error:nil] fileModificationDate];
    if (img && [m isEqual:seen]) return img;
    seen = m;
    img = m ? [UIImage imageWithContentsOfFile:u.path] : nil;
    return img;
}

static NSArray<CAEmitterCell *> *CLDCells(NSInteger kind) {
    NSMutableArray *out = [NSMutableArray array];
    CAEmitterCell *(^cell)(UIImage *, float, float, CGFloat, CGFloat) = ^CAEmitterCell *(UIImage *img, float rate, float speed, CGFloat scale, CGFloat spin) {
        CAEmitterCell *e = [CAEmitterCell emitterCell];
        e.contents = (__bridge id)img.CGImage;
        e.contentsScale = img.scale;
        e.birthRate = rate;
        e.lifetime = 14;
        e.velocity = speed; e.velocityRange = speed * 0.35;
        e.emissionLongitude = M_PI; e.emissionRange = M_PI / 14;   // down, a little to the sides
        e.yAcceleration = speed * 0.08;
        e.scale = scale; e.scaleRange = scale * 0.4;
        e.spin = spin; e.spinRange = spin * 2;
        e.alphaSpeed = -0.03;
        return e;
    };
    switch (kind) {
        case 1: [out addObject:cell(CLDFlake(), 4.5, 34, 0.55, 0)]; break;
        case 2:
            [out addObject:cell(CLDLeaf([UIColor colorWithRed:0.95 green:0.55 blue:0.2 alpha:1]), 0.9, 40, 0.85, 1.2)];
            [out addObject:cell(CLDLeaf([UIColor colorWithRed:0.86 green:0.32 blue:0.18 alpha:1]), 0.6, 44, 0.8, 1.4)];
            [out addObject:cell(CLDLeaf([UIColor colorWithRed:0.62 green:0.7 blue:0.25 alpha:1]), 0.5, 38, 0.8, 1.0)];
            break;
        case 3: {
            CAEmitterCell *r = cell(CLDDrop(), 22, 420, 1, 0);
            r.emissionRange = 0; r.velocityRange = 60; r.lifetime = 3; r.alphaSpeed = 0; r.scaleRange = 0.2;
            [out addObject:r];
            break;
        }
        case 4: {
            UIImage *own = CLDOwnParticle();
            if (!own) break;
            CGFloat s = 16 / MAX(own.size.width, own.size.height);   // small: about 16 pt
            [out addObject:cell(own, 1.6, 40, s, 0.6)];
            break;
        }
    }
    return out;
}

@interface CLDParticleView : UIView
@property (nonatomic) NSInteger kind;
@end
@implementation CLDParticleView
+ (Class)layerClass { return CAEmitterLayer.class; }
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = UIColor.clearColor;
        CAEmitterLayer *e = (CAEmitterLayer *)self.layer;
        e.emitterShape = kCAEmitterLayerLine;
        e.emitterMode = kCAEmitterLayerOutline;
        e.renderMode = kCAEmitterLayerUnordered;
        e.beginTime = CACurrentMediaTime();
    }
    return self;
}
- (void)setKind:(NSInteger)kind {
    _kind = kind;
    ((CAEmitterLayer *)self.layer).emitterCells = CLDCells(kind);
    [self applyTuning];
}
- (void)applyTuning {
    CAEmitterLayer *e = (CAEmitterLayer *)self.layer;
    double density = CLDParticleMul(@"particles.density", 0.25, 3), speed = CLDParticleMul(@"particles.speed", 0.3, 3);
    if (UTWinterSnow()) { density = 0.35; speed = 0.65; }
    e.birthRate = (float)(density * ([CLDSettings.shared perfMode] ? 0.5 : 1));   // «Режим производительности»: half as many
    e.velocity = (float)speed;
    e.lifetime = (float)(1.0 / speed);   // slower ones live longer, so they still cross the screen
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CAEmitterLayer *e = (CAEmitterLayer *)self.layer;
    CGRect b = self.bounds;
    e.emitterPosition = CGPointMake(CGRectGetMidX(b), -12);
    e.emitterSize = CGSizeMake(b.size.width * 1.1, 1);
}
@end

static const void *kParticlesKey = &kParticlesKey;
static void CLDParticlesOn(UIViewController *vc, BOOL chat) {
    UIView *root = vc.view;
    CLDParticleView *p = objc_getAssociatedObject(vc, kParticlesKey);
    NSInteger kind = CLDParticleKind(), where = CLDParticleWhere();
    BOOL want = kind > 0 && root.window && (where == 0 || (where == 1 && !chat) || (where == 2 && chat));   // 3: the window does it
    if (!want) { [p removeFromSuperview]; objc_setAssociatedObject(vc, kParticlesKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    if (!p) {
        p = [[CLDParticleView alloc] initWithFrame:root.bounds];
        p.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(vc, kParticlesKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (p.kind != kind || kind == 4) p.kind = kind;
    else [p applyTuning];
    if (p.superview != root) [root addSubview:p];
    else if (root.subviews.lastObject != p) [root bringSubviewToFront:p];
}

// «Везде»: over everything in the app's own window, taking no touch.
// 2.1.61 (owner: «ты просто не можешь нажимать ничего, те же частицы дождя идут»): it was a window of its own over the
// app's, with a screen of its own. When one of TikTok's windows went away, iOS could make that window the key one, and
// TikTok then put its sheets and menus on it: they showed, but the window passes every touch through, so nothing on them
// could be pressed. Now it is a plain view on top of the app's window (zPosition, no window, no screen).
static __weak UIView *gParticleEverywhere;
static UIWindow *CLDParticleHostWindow(void) {
    UIWindow *best = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class] || sc.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (w.hidden || w.windowLevel != UIWindowLevelNormal || [NSStringFromClass(w.class) hasPrefix:@"CLD"]) continue;
            if (!best || w.isKeyWindow || w.bounds.size.width * w.bounds.size.height > best.bounds.size.width * best.bounds.size.height) best = w;
            if (w.isKeyWindow) break;
        }
    }
    return best;
}
static void CLDParticlesEverywhere(void) {
    NSInteger kind = CLDParticleKind();
    BOOL want = kind > 0 && CLDParticleWhere() == 3;
    CLDParticleView *p = (CLDParticleView *)gParticleEverywhere;
    if (!want) { [p removeFromSuperview]; return; }
    UIWindow *host = CLDParticleHostWindow();
    if (!host) return;
    if (!p) {
        p = [[CLDParticleView alloc] initWithFrame:host.bounds];
        p.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        p.userInteractionEnabled = NO;
        p.layer.zPosition = 9000;
        p.tag = 0x5C1D;
        gParticleEverywhere = p;
    }
    if (p.superview != host) { p.frame = host.bounds; [host addSubview:p]; }
    if (p.kind != kind || kind == 4) p.kind = kind; else [p applyTuning];
}
static void CLDParticlesOff(UIViewController *vc) {
    CLDParticleView *p = objc_getAssociatedObject(vc, kParticlesKey);
    [p removeFromSuperview];
    objc_setAssociatedObject(vc, kParticlesKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// The chat's outermost screen (the list of messages is a child of it in 47.8+)
static UIViewController *CLDChatTop(UIViewController *vc) {
    UIViewController *top = vc;
    while (top.parentViewController && ![top.parentViewController isKindOfClass:UINavigationController.class]
           && ![top.parentViewController isKindOfClass:UITabBarController.class]) top = top.parentViewController;
    return top;
}

%hook TTKProfileHomeViewController
- (void)viewDidAppear:(BOOL)a { %orig; @try { CLDParticlesOn((UIViewController *)self, NO); } @catch (__unused NSException *e) {} }
- (void)viewWillDisappear:(BOOL)a { %orig; @try { CLDParticlesOff((UIViewController *)self); } @catch (__unused NSException *e) {} }
%end
%hook TTKProfileOtherViewController
- (void)viewDidAppear:(BOOL)a { %orig; @try { CLDParticlesOn((UIViewController *)self, NO); } @catch (__unused NSException *e) {} }
- (void)viewWillDisappear:(BOOL)a { %orig; @try { CLDParticlesOff((UIViewController *)self); } @catch (__unused NSException *e) {} }
%end
%hook AWEIMMessageListViewController
- (void)viewDidAppear:(BOOL)a { %orig; @try { CLDParticlesOn(CLDChatTop((UIViewController *)self), YES); } @catch (__unused NSException *e) {} }
- (void)viewWillDisappear:(BOOL)a { %orig; @try { CLDParticlesOff(CLDChatTop((UIViewController *)self)); } @catch (__unused NSException *e) {} }
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    void (^refresh)(NSNotification *) = ^(__unused NSNotification *n) { @try { CLDParticlesEverywhere(); } @catch (__unused NSException *e) {} };
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:refresh];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:refresh];
}
