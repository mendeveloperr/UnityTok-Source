#import "UnityTokPreferences.h"
// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// «Ambient-режим» (video.ambient, on by default; 2.1.5, owner: «как в YouTube: в зависимости от того, что происходит на
// видео, перекрашивает чёрный фон при просмотре», photo 1). A video that does not fill the screen (a landscape clip with
// bars above and below, a 4:3 one with bars at the sides) gets those bars lit with the picture's own colours: a soft,
// blurred glow that follows the scene.
//
// 2.1.6 (owner: «эмбиент режим не работает»). 2.1.5 drew the player into a bitmap and looked for black rows: the video
// itself is not in such a drawing (it comes out black), and TikTok draws the bars inside its own video view, so a glow
// put BEHIND the player could never show. Now:
//   • the colours come from the playing video engine itself (-[TTVideoEngine copyPixelBuffer], scaled down on the GPU),
//     a drawing of the player only when the engine gives no frame;
//   • where the picture is comes from the video's own size (aspect-fit into TikTok's video view), not from guessing rows;
//   • the glow lies ABOVE the video view, masked to the bars only, so it shows whatever TikTok paints there and never
//     covers the picture; a vignette darkens it towards the screen's edges.
//   • 2.1.9: one deep colour per scene, flowing slowly into the next scene's (CLDAmbientGlow -offer:).
// Nothing runs while the feed scrolls, while another screen / sheet covers it, in the background, or with the switch off.
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreImage/CoreImage.h>
#import <CoreVideo/CoreVideo.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDLogger.h"

static BOOL CLDAmbientOn(void) {
    return [CLDSettings.shared boolForKey:@"video.backdrop"];
}

static NSHashTable *gEngines;                  // TTVideoEngine instances that started playing (weak)
static const void *kGlowKey = &kGlowKey;       // on the host view: our glow

// 2.1.9 (owner: «эмбиент не должен переливаться, один цвет под сцену на видео, только плавные густые переходы»): the bars
// take ONE deep colour of the scene (no picture of the frame any more, which shimmered with every sample). Small changes
// in the frame leave it alone; a new colour that holds for about a second is a new scene, and the bars flow into it
// slowly. A new video starts from its own colour.
@interface CLDAmbientGlow : UIView
@property (nonatomic, strong) UIImageView *backdrop;
@property (nonatomic, strong) UIView *fill;
@property (nonatomic, strong) CAGradientLayer *vignette;
@property (nonatomic, strong) CAShapeLayer *hole;
@property (nonatomic, strong) UIColor *current, *candidate;
@property (nonatomic) int candidateHits;
@property (nonatomic, weak) id engine;
@end
@implementation CLDAmbientGlow
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = UIColor.blackColor;
        self.clipsToBounds = YES;
        _fill = [[UIView alloc] initWithFrame:self.bounds];
        _fill.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _fill.backgroundColor = UIColor.blackColor;
        _fill.alpha = 0;
        [self addSubview:_fill];
        _backdrop = [[UIImageView alloc] initWithFrame:self.bounds];
        _backdrop.autoresizingMask = _fill.autoresizingMask;
        _backdrop.contentMode = UIViewContentModeScaleAspectFill;
        [self addSubview:_backdrop];
        // Calm in the middle of each bar, dark towards the screen's edges, as on YouTube.
        _vignette = [CAGradientLayer layer];
        _vignette.type = kCAGradientLayerRadial;
        _vignette.startPoint = CGPointMake(0.5, 0.5);
        _vignette.endPoint = CGPointMake(1.15, 1.15);
        _vignette.colors = @[ (id)[UIColor colorWithWhite:0 alpha:0.12].CGColor, (id)[UIColor colorWithWhite:0 alpha:0.62].CGColor ];
        [self.layer addSublayer:_vignette];
        _hole = [CAShapeLayer layer];
        _hole.fillRule = kCAFillRuleEvenOdd;
        self.layer.mask = _hole;
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _vignette.frame = self.bounds;
    _hole.frame = self.bounds;
    [CATransaction commit];
}
// The picture's rect (own coordinates): the glow is everything around it.
- (void)setBand:(CGRect)band {
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:self.bounds];
    [p appendPath:[UIBezierPath bezierPathWithRect:CGRectInset(band, 0.5, 0.5)]];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _hole.path = p.CGPath;
    [CATransaction commit];
}
static CGFloat CLDColorDistance(UIColor *a, UIColor *b) {
    CGFloat r1 = 0, g1 = 0, b1 = 0, r2 = 0, g2 = 0, b2 = 0;
    [a getRed:&r1 green:&g1 blue:&b1 alpha:NULL];
    [b getRed:&r2 green:&g2 blue:&b2 alpha:NULL];
    // Weighted like the eye (green counts most), 0…~1.
    return sqrt(0.30 * (r1 - r2) * (r1 - r2) + 0.59 * (g1 - g2) * (g1 - g2) + 0.11 * (b1 - b2) * (b1 - b2));
}
- (void)flowTo:(UIColor *)c duration:(NSTimeInterval)d {
    self.current = c;
    self.candidate = nil;
    self.candidateHits = 0;
    [UIView animateWithDuration:d delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState |
                                                   UIViewAnimationOptionCurveEaseInOut
                     animations:^{ self.fill.backgroundColor = c; self.fill.alpha = 1; } completion:nil];
}
// One sample of the scene's colour (every 0.5 s).
- (void)offer:(UIColor *)c engine:(id)e {
    if (!c) return;
    if (!self.current || e != self.engine) {   // the first colour of a video: straight in, softly
        self.engine = e;
        [self flowTo:c duration:self.current ? 0.9 : 0.7];
        return;
    }
    if (CLDColorDistance(c, self.current) < 0.10) { self.candidate = nil; self.candidateHits = 0; return; }   // the same scene
    if (self.candidate && CLDColorDistance(c, self.candidate) < 0.08) self.candidateHits++;
    else { self.candidate = c; self.candidateHits = 1; }
    if (self.candidateHits >= 2) [self flowTo:self.candidate duration:1.6];   // held ~1 s: a new scene
}
@end

// The scene's one colour from the small frame: an average that favours coloured parts over grey and black ones, then
// deepened (richer, never bright) so the bars stay calm around the picture.
static UIColor *CLDSceneColor(UIImage *img) {
    CGImageRef cg = img.CGImage;
    if (!cg) return nil;
    const size_t W = 16, H = 16;
    uint8_t px[W * H * 4];
    memset(px, 0, sizeof px);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px, W, H, 8, W * 4, cs, kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return nil;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationMedium);
    CGContextDrawImage(ctx, CGRectMake(0, 0, W, H), cg);
    CGContextRelease(ctx);
    double r = 0, g = 0, b = 0, wsum = 0;
    for (size_t i = 0; i < W * H; i++) {
        double pr = px[i * 4] / 255.0, pg = px[i * 4 + 1] / 255.0, pb = px[i * 4 + 2] / 255.0;
        double mx = MAX(pr, MAX(pg, pb)), mn = MIN(pr, MIN(pg, pb));
        double sat = mx > 0.001 ? (mx - mn) / mx : 0;
        double w = 0.2 + 1.6 * sat * (mx > 0.08 ? 1 : 0.2);
        r += pr * w; g += pg * w; b += pb * w; wsum += w;
    }
    if (wsum <= 0) return nil;
    UIColor *avg = [UIColor colorWithRed:r / wsum green:g / wsum blue:b / wsum alpha:1];
    CGFloat h = 0, sa = 0, br = 0;
    if (![avg getHue:&h saturation:&sa brightness:&br alpha:NULL]) return avg;
    sa = MIN(1.0, sa * 1.25 + 0.06);
    br = MAX(0.10, MIN(0.58, br * 0.9 + 0.04));
    return [UIColor colorWithHue:h saturation:sa brightness:br alpha:1];
}

// A number a method returns, whatever its C type (TikTok's engine answers ints, longs or doubles depending on the build).
static double CLDNumberFrom(id o, SEL s) {
    if (![o respondsToSelector:s]) return -1;
    Method m = class_getInstanceMethod([o class], s);
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    switch (t ? t[0] : 'q') {
        case 'i': return ((int (*)(id, SEL))objc_msgSend)(o, s);
        case 'I': return ((unsigned (*)(id, SEL))objc_msgSend)(o, s);
        case 'f': return ((float (*)(id, SEL))objc_msgSend)(o, s);
        case 'd': return ((double (*)(id, SEL))objc_msgSend)(o, s);
        case 'B': case 'c': return ((BOOL (*)(id, SEL))objc_msgSend)(o, s);
        case 'q': case 'l': case 'Q': case 'L': return (double)((long long (*)(id, SEL))objc_msgSend)(o, s);
        default: return -1;
    }
}

static BOOL CLDInMotion(UIView *v) {
    for (UIView *s = v.superview; s; s = s.superview)
        if ([s isKindOfClass:UIScrollView.class] && (((UIScrollView *)s).isDragging || ((UIScrollView *)s).isDecelerating)) return YES;
    return NO;
}

// The full-screen block the video view sits in (the feed page's player area).
// 2.1.41 (owner: «эмбиент не везде работает: должен везде, где чёрный фон у видео: в рекомендациях, когда тебе скинули
// и т. д.»): it had to start within 60 pt of the screen's top, and a probe 12 % down had to land in the same feed cell.
// A video opened from a chat or a link lies under its page's own top bar (the back button): the probe hit that bar and the
// video was taken for covered. Now: the block covers most of the screen's height, at full width, wherever it starts.
static UIView *CLDAmbientHost(UIView *pv) {
    UIWindow *w = pv.window;
    for (UIView *v = pv.superview; v && v != (UIView *)w; v = v.superview) {
        CGRect r = [v convertRect:v.bounds toView:nil];
        CGRect on = CGRectIntersection(r, w.bounds);
        if (fabs(r.size.width - w.bounds.size.width) < 4 && fabs(r.origin.x) < 4 && on.size.height >= w.bounds.size.height * 0.55) return v;
    }
    return nil;
}

// The screen shown on top of everything in a window.
static UIViewController *CLDTopVCOf(UIWindow *w) {
    UIViewController *top = w.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}

static const void *kHostRectKey = &kHostRectKey;   // on the host: where it was at the last look
static CFTimeInterval gWhyAt;
static void CLDAmbientWhy(NSString *why) {   // once a minute: why a playing video got no glow (for the developer report)
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gWhyAt < 60) return;
    gWhyAt = now;
    CLDLog(@"ambient: no glow (%@)", why);
}

// The video view resting full-screen and visible (no sheet / page over it), playing.
static id CLDRestingEngine(UIView **viewOut, UIView **hostOut) {
    NSString *why = nil;
    id paused = nil;
    for (id e in gEngines.allObjects) {
        UIView *pv = CLDSafeKV(e, @"playerView");
        if (![pv isKindOfClass:UIView.class] || !pv.window || pv.hidden || !pv.window.isKeyWindow) continue;
        double state = CLDNumberFrom(e, NSSelectorFromString(@"playbackState"));
        if (state != 1 && state != 2) continue;
        UIView *host = CLDAmbientHost(pv);
        if (!host) { why = @"no full-screen block around the video"; continue; }
        // on the screen shown on top (a sheet or a page presented over it hides it)
        UIViewController *top = CLDTopVCOf(host.window);
        if (top.view && ![host isDescendantOfView:top.view]) { why = [@"covered by " stringByAppendingString:NSStringFromClass(top.class)]; continue; }
        // 2.1.45 (owner: «когда ставишь видео на ×2, эмбиент пропадает»): the probe in the middle of the picture hit the
        // speed's own label there and the video was taken for covered. A screen shown on top is the only cover now.
        // (owner's video 1: black boxes flew about while a video opened from search zoomed in and out): a video whose block
        // is moving (TikTok's zoom from a grid, a swipe back) gets no glow; only a block resting where it was 0.5 s ago.
        CGRect where = [host convertRect:host.bounds toView:nil];
        BOOL moving = host.layer.animationKeys.count > 0;
        for (UIView *up = host.superview; up && !moving; up = up.superview) if (up.layer.animationKeys.count) moving = YES;
        NSValue *last = objc_getAssociatedObject(host, kHostRectKey);
        objc_setAssociatedObject(host, kHostRectKey, [NSValue valueWithCGRect:where], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (state != 2 && ((moving && !([CLDSettings.shared boolForKey:@"video.backdrop"] && [CLDSettings.shared boolForKey:@"video.dynamic"])) || !last || !CGRectEqualToRect(last.CGRectValue, where))) { why = @"the video is moving"; continue; }
        if (!CGRectContainsPoint(where, CGPointMake(CGRectGetMidX(pv.window.bounds),CGRectGetMidY(pv.window.bounds)))) continue;
        if (state == 2) {
            paused = e;
            *viewOut = pv;
            *hostOut = host;
            continue;
        }
        *viewOut = pv;
        *hostOut = host;
        return e;
    }
    if (paused) return paused;
    if (why) CLDAmbientWhy(why);
    return nil;
}

static CIContext *CLDAmbientCI(void) {
    static CIContext *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [CIContext contextWithOptions:@{ kCIContextCacheIntermediates: @NO }]; });
    return c;
}

// The engine's current frame, 24 px wide; `size` gets the video's own size.
// 2.1.47 (owner: «мод нагревает телефон»): the frame was scaled down by Core Image (a Lanczos pass over the whole
// 1080p picture on the GPU) twice a second. Now 24×N points are read straight from the decoded frame (BGRA, or the
// video's own Y + CbCr planes), with no copy and no GPU work; Core Image stays for any other pixel format.
static UIImage *CLDSampledFrame(CVPixelBufferRef pb, size_t W, size_t H) {
    OSType fmt = CVPixelBufferGetPixelFormatType(pb);
    BOOL bgra = fmt == kCVPixelFormatType_32BGRA;
    BOOL yuv = fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange || fmt == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange;
    if (!bgra && !yuv) return nil;
    BOOL full = fmt == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange;
    const size_t ow = 24, oh = MAX((size_t)6, (size_t)llround(24.0 * H / W));
    if (oh > 96) return nil;
    uint8_t *px = calloc(ow * oh * 4, 1);
    if (!px) return nil;
    if (CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) { free(px); return nil; }
    BOOL ok = YES;
    if (bgra) {
        const uint8_t *base = CVPixelBufferGetBaseAddress(pb);
        size_t row = CVPixelBufferGetBytesPerRow(pb);
        if (!base) ok = NO;
        for (size_t y = 0; ok && y < oh; y++) for (size_t x = 0; x < ow; x++) {
            const uint8_t *s = base + ((y * 2 + 1) * H / (oh * 2)) * row + ((x * 2 + 1) * W / (ow * 2)) * 4;
            uint8_t *d = px + (y * ow + x) * 4;
            d[0] = s[2]; d[1] = s[1]; d[2] = s[0]; d[3] = 255;
        }
    } else {
        const uint8_t *Y = CVPixelBufferGetBaseAddressOfPlane(pb, 0), *C = CVPixelBufferGetBaseAddressOfPlane(pb, 1);
        size_t yr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1);
        size_t cw = CVPixelBufferGetWidthOfPlane(pb, 1), ch = CVPixelBufferGetHeightOfPlane(pb, 1);
        if (!Y || !C || cw < 2 || ch < 2) ok = NO;
        for (size_t y = 0; ok && y < oh; y++) for (size_t x = 0; x < ow; x++) {
            size_t sx = (x * 2 + 1) * W / (ow * 2), sy = (y * 2 + 1) * H / (oh * 2);
            double l = Y[sy * yr + sx];
            size_t cx = MIN(cw - 1, sx / 2), cy = MIN(ch - 1, sy / 2);
            double cb = C[cy * cr + cx * 2] - 128.0, crr = C[cy * cr + cx * 2 + 1] - 128.0;
            if (!full) { l = (l - 16) * (255.0 / 219.0); cb *= 255.0 / 224.0; crr *= 255.0 / 224.0; }
            double r = l + 1.5748 * crr, g = l - 0.1873 * cb - 0.4681 * crr, b = l + 1.8556 * cb;   // BT.709
            uint8_t *d = px + (y * ow + x) * 4;
            d[0] = (uint8_t)MAX(0, MIN(255, r)); d[1] = (uint8_t)MAX(0, MIN(255, g)); d[2] = (uint8_t)MAX(0, MIN(255, b)); d[3] = 255;
        }
    }
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    UIImage *out = nil;
    if (ok) {
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(px, ow, oh, 8, ow * 4, cs, kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
        CGColorSpaceRelease(cs);
        CGImageRef cg = ctx ? CGBitmapContextCreateImage(ctx) : NULL;
        if (ctx) CGContextRelease(ctx);
        if (cg) { out = [UIImage imageWithCGImage:cg]; CGImageRelease(cg); }
    }
    free(px);
    return out;
}

// A small picture of the frame (any thread): straight from BGRA / Y+CbCr, else Core Image.
static UIImage *CLDFrameFromBuffer(CVPixelBufferRef pb) {
    size_t W = CVPixelBufferGetWidth(pb), H = CVPixelBufferGetHeight(pb);
    if (W <= 8 || H <= 8) return nil;
    UIImage *out = CLDSampledFrame(pb, W, H);
    if (out) return out;
    CGFloat ow = 24, oh = MAX(6, round(24.0 * H / W));
    CIImage *ci = [CIImage imageWithCVPixelBuffer:pb];
    CIImage *small = [ci imageByApplyingTransform:CGAffineTransformMakeScale(ow / W, oh / H)];   // linear: enough for a colour
    CGImageRef cg = small ? [CLDAmbientCI() createCGImage:small fromRect:CGRectMake(0, 0, ow, oh)] : NULL;
    if (cg) { out = [UIImage imageWithCGImage:cg]; CGImageRelease(cg); }
    return out;
}

// No frame from the engine: the video view as drawn on screen, inside the picture's rect.
static UIImage *CLDDrawnFrame(UIView *pv, CGRect band) {
    if (band.size.width < 8 || band.size.height < 8) return nil;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.scale = 1;
    fmt.opaque = YES;
    CGSize o = CGSizeMake(24, MAX(6, round(24 * band.size.height / band.size.width)));
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:o format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        CGFloat k = o.width / band.size.width;
        CGRect r = CGRectMake(-band.origin.x * k, -band.origin.y * k, pv.bounds.size.width * k, pv.bounds.size.height * k);
        [pv drawViewHierarchyInRect:r afterScreenUpdates:NO];
    }];
    // An all-black drawing (the video is not in it): no colours to show.
    CGImageRef cg = img.CGImage;
    uint8_t px[4] = {0};
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef probe = CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaNoneSkipLast);
    CGColorSpaceRelease(cs);
    if (probe && cg) CGContextDrawImage(probe, CGRectMake(0, 0, 1, 1), cg);
    if (probe) CGContextRelease(probe);
    return (px[0] + px[1] + px[2]) > 9 ? img : nil;
}

static void CLDAmbientOff(UIView *host) {
    CLDAmbientGlow *g = objc_getAssociatedObject(host, kGlowKey);
    if (!g) return;
    [g removeFromSuperview];
    objc_setAssociatedObject(host, kGlowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static NSHashTable<UIView *> *gHosts;
// 2.1.48 (owner: «эмбиент постоянно пропадает, полностью переработай его»; «не должен выключаться, когда делаешь кроп
// видео двумя пальцами»; «должен работать всегда, если видео обрезано или само по себе не на весь экран»; «в комментариях
// на фото / лайв-фото эмбиент не должен действовать»):
//  - the frame is read off the main thread (only the buffer is taken on it): a lock of the decoder's buffer there could
//    hold a swipe for a moment;
//  - black bars inside the video itself (a wide film exported to a tall frame) count as bars: the picture's band is where
//    the frame is not black;
//  - while the picture is zoomed by two fingers the glow stays on, around the picture as it is now;
//  - with the comments open there is no glow.
static dispatch_queue_t CLDAmbientQueue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("UnityTok.ambient", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
// The rows of the sampled frame that hold picture (not black): top and bottom as fractions of its height.
static void CLDPictureRows(UIImage *img, CGFloat *top, CGFloat *bottom, CGFloat *left, CGFloat *right) {
    *left = 0; *right = 1;
    *top = 0; *bottom = 1;
    CGImageRef cg = img.CGImage;
    if (!cg) return;
    size_t W = CGImageGetWidth(cg), H = CGImageGetHeight(cg);
    if (W < 4 || H < 6 || W * H > 24 * 96) return;
    uint8_t px[24 * 96 * 4];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px, W, H, 8, W * 4, cs, kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return;
    CGContextDrawImage(ctx, CGRectMake(0, 0, W, H), cg);
    CGContextRelease(ctx);
    const uint8_t *pxs = px;   // blocks cannot capture arrays
    BOOL (^dark)(size_t) = ^BOOL(size_t y) {
        for (size_t x = 0; x < W; x++) { const uint8_t *p = pxs + (y * W + x) * 4; if (MAX(p[0], MAX(p[1], p[2])) > 18) return NO; }
        return YES;
    };
    size_t t = 0, b = H;
    while (t < H / 2 && dark(t)) t++;
    while (b > H / 2 && dark(b - 1)) b--;
    if (t >= H / 2 || b <= H / 2) return;
    BOOL (^blackColumn)(size_t) = ^BOOL(size_t x) {
        for (size_t y=t; y<b; y++) {
            const uint8_t *pixel = pxs + (y*W+x)*4;
            if (MAX(pixel[0],MAX(pixel[1],pixel[2])) > 18) return NO;
        }
        return YES;
    };
    size_t l=0, r=W;
    while (l<W/2 && blackColumn(l)) l++;
    while (r>W/2 && blackColumn(r-1)) r--;
    if (r-l < W*.28 || b-t < H*.18) return;
    *left = (CGFloat)l/W; *right = (CGFloat)r/W;
    *top = (CGFloat)t / H; *bottom = (CGFloat)b / H;
}
static BOOL CLDCommentsOpen(UIWindow *w) {
    static Class panelA, panelB;
    if (!panelA) panelA = NSClassFromString(@"AWECommentPanelContainerView");
    if (!panelB) panelB = NSClassFromString(@"TTKCommentPanelViewController");
    UIViewController *top = CLDTopVCOf(w);
    for (UIViewController *vc = top; vc; vc = vc.presentingViewController)
        if ([NSStringFromClass(vc.class) containsString:@"CommentPanel"]) return YES;
    for (UIViewController *c in top.childViewControllers)
        if ([NSStringFromClass(c.class) containsString:@"CommentPanel"] && c.view.window && !c.view.hidden) return YES;
    return NO;
}
// 2.1.61 (owner: «не пофикшен эмбиент после комментариев, то что он на пол видео»): TikTok shrinks the player with a
// transform while the comments are open and on their way back; that counted as «zoomed by hand», which skips the check
// that the player is in its place, and the glow was laid over half the picture. Only a picture made BIGGER is a zoom; a
// smaller one anywhere on the way means the player is not in its place.
static BOOL CLDZoomed(UIView *pv, UIView *host) {
    BOOL bigger = NO;
    for (UIView *v = pv; v && v != host; v = v.superview) {
        CGAffineTransform t = v.transform;
        if (t.a < 0.98 || t.d < 0.98) return NO;
        if (t.a > 1.02 || t.d > 1.02) bigger = YES;
    }
    return bigger;
}
// 2.1.52 (owner: «иногда видео обрезается по бокам, и врубается эмбиент»): a video shown filled (cropped at the sides —
// TikTok's own fill or the mod's «на весь экран») may still report the fitting mode from its engine; the glow then lay over
// the picture's edges. The player's own layers say how it is drawn: an aspect-fill picture has no bars.
static BOOL CLDDrawnFilled(UIView *pv) {
    NSMutableArray<CALayer *> *q = [NSMutableArray arrayWithObject:pv.layer];
    for (int n = 0; q.count && n < 40; n++) {
        CALayer *l = q.firstObject; [q removeObjectAtIndex:0];
        if ([l isKindOfClass:AVPlayerLayer.class]) return [((AVPlayerLayer *)l).videoGravity isEqualToString:AVLayerVideoGravityResizeAspectFill];
        if ([l.contentsGravity isEqualToString:kCAGravityResizeAspectFill] && l.contents) return YES;
        [q addObjectsFromArray:l.sublayers ?: @[]];
    }
    return pv.contentMode == UIViewContentModeScaleAspectFill;
}
// 2.1.55 (owner: «всё так же меняет масштаб, перекрывает видео», dump: TTKFeedPlayerContainerView 357×699 while its
// TTMetalView draws 393 wide): the picture is drawn by a view that may be bigger than the player container (TikTok's zoom,
// the comments' shrink coming back). The band is measured on the view that actually draws the frames.
static CGRect CLDDrawingRect(UIView *pv) {
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:pv];
    for (int n = 0; q.count && n < 60; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        NSString *cn = NSStringFromClass(v.class);
        if (v != pv && !v.hidden && ([cn containsString:@"MetalView"] || [cn isEqualToString:@"MTKView"] || [v.layer isKindOfClass:AVPlayerLayer.class] || [cn containsString:@"RenderView"]))
            return [v convertRect:v.bounds toView:pv];
        [q addObjectsFromArray:v.subviews];
    }
    return pv.bounds;
}
// Something on the way from the player to the page is animating (the comments closing, a page sliding): no glow now.
static BOOL CLDPlayerAnimating(UIView *pv, UIView *host) {
    for (UIView *v = pv; v && v != host.superview; v = v.superview) if (v.layer.animationKeys.count) return YES;
    return NO;
}
// Only blur the small ambient sample. Clamp edges so blur introduces no dark border.
static UIImage *UTBlurSample(UIImage *sample, NSInteger level) {
    if (!sample.CGImage) return nil;
    CIImage *input = [CIImage imageWithCGImage:sample.CGImage];
    CGFloat top,bottom,left,right;
    CLDPictureRows(sample,&top,&bottom,&left,&right);
    CGSize sz = input.extent.size;
    input = [input imageByCroppingToRect:CGRectIntegral(CGRectMake(left*sz.width,(1-bottom)*sz.height,
        (right-left)*sz.width,(bottom-top)*sz.height))];
    CGFloat radius = (CGFloat[]){0.55, 1.65, 3.8}[MAX(0, MIN(2, level))];
    CIImage *output = [[input imageByClampingToExtent] imageByApplyingFilter:@"CIGaussianBlur"
                      withInputParameters:@{kCIInputRadiusKey: @(radius)}];
    CGImageRef result = output ? [CLDAmbientCI() createCGImage:output fromRect:input.extent] : NULL;
    if (!result) return nil;
    UIImage *image = [UIImage imageWithCGImage:result];
    CGImageRelease(result);
    return image;
}

static BOOL gSampling;
static void CLDAmbientTick(void) {
    BOOL active = CLDAmbientOn() && UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    UIView *pv = nil, *host = nil;
    id e = active ? CLDRestingEngine(&pv, &host) : nil;
    for (UIView *h in gHosts.allObjects) if (h != host) CLDAmbientOff(h);
    if (!e || CLDInMotion(host) || gSampling) return;
    CLDAmbientGlow *lastGlow = objc_getAssociatedObject(host,kGlowKey);
    if (CLDNumberFrom(e,NSSelectorFromString(@"playbackState")) == 2 && lastGlow.engine == e &&
        !CLDCommentsOpen(host.window) && CGRectEqualToRect(lastGlow.frame,host.bounds) &&
        (lastGlow.backdrop.image != nil) == ([CLDSettings.shared boolForKey:@"video.backdrop"] && [CLDSettings.shared boolForKey:@"video.dynamic"])) return;
    if (CLDCommentsOpen(host.window) || (!([CLDSettings.shared boolForKey:@"video.backdrop"] && [CLDSettings.shared boolForKey:@"video.dynamic"]) && CLDPlayerAnimating(pv, host))) { CLDAmbientOff(host); return; }
    BOOL zoomed = CLDZoomed(pv, host);
    // 2.1.58 (owner: «после выхода из комментариев такой эффект», photo; «отнесись к эмбиенту серьёзно»): the glow is drawn
    // only when the player lies where it always lies — over the whole page, in place — or when the video is zoomed by hand.
    // Any other state (the player still shrunk after the comments, moved, half on screen) gets no glow at all: a guess
    // there covered the picture.
    BOOL dynamic = ([CLDSettings.shared boolForKey:@"video.backdrop"] && [CLDSettings.shared boolForKey:@"video.dynamic"]);
    if (!zoomed && !dynamic) {
        CGRect pf = [pv convertRect:pv.bounds toView:host], hb0 = host.bounds;
        CGRect df = [pv convertRect:CLDDrawingRect(pv) toView:host];
        BOOL inPlace = fabs(pf.size.width - hb0.size.width) <= 4 && fabs(CGRectGetMinX(pf)) <= 4
                    && pf.size.height >= hb0.size.height - 90 && fabs(CGRectGetMinY(pf)) <= 60
                    && fabs(df.size.width - pf.size.width) <= 4 && fabs(df.size.height - pf.size.height) <= 4;
        if (!inPlace && (df.size.width < hb0.size.width*.5 || df.size.height < hb0.size.height*.18)) { CLDAmbientOff(host); CLDAmbientWhy(@"player not in its place"); return; }
    }
    // 2.1.8: a FILLED video (-[TTVideoEngine scaleMode] 2, cropped by TikTok) has no bars and gets no glow — except while it
    // is zoomed by hand, when the glow stays round what is shown
    double mode = CLDNumberFrom(e, NSSelectorFromString(@"scaleMode"));
    if ((mode >= 2 || (!dynamic && CLDDrawnFilled(pv))) && !zoomed) { CLDAmbientOff(host); return; }
    SEL cp = NSSelectorFromString(@"copyPixelBuffer");
    CVPixelBufferRef pbuf = [e respondsToSelector:cp] ? ((CVPixelBufferRef (*)(id, SEL))objc_msgSend)(e, cp) : NULL;
    CGSize vs = pbuf ? CGSizeMake(CVPixelBufferGetWidth(pbuf), CVPixelBufferGetHeight(pbuf)) : CGSizeZero;
    if (vs.width < 8) {
        double w = CLDNumberFrom(e, NSSelectorFromString(@"getVideoWidth")), h = CLDNumberFrom(e, NSSelectorFromString(@"getVideoHeight"));
        if (w > 8 && h > 8) vs = CGSizeMake(w, h);
    }
    if (vs.width < 8 || vs.height < 8) { if (pbuf) CVPixelBufferRelease(pbuf); CLDAmbientOff(host); return; }
    CGRect pbnd = CLDDrawingRect(pv);
    CGFloat k = MIN(pbnd.size.width / vs.width, pbnd.size.height / vs.height);
    CGRect fit = CGRectMake(pbnd.origin.x + (pbnd.size.width - vs.width * k) / 2, pbnd.origin.y + (pbnd.size.height - vs.height * k) / 2, vs.width * k, vs.height * k);
    __weak UIView *wpv = pv, *whost = host;
    __weak id we = e;
    NSInteger level = [CLDSettings.shared integerForKey:@"video.blurLevel"];
    void (^apply)(UIImage *, UIImage *) = ^(UIImage *img, UIImage *blur) {
        UIView *pv2 = wpv, *host2 = whost;
        id e2 = we;
        if (!pv2 || !host2 || !e2 || !pv2.window || ![pv2 isDescendantOfView:host2]) return;
        if (!CLDAmbientOn() || CLDInMotion(host2) || CLDCommentsOpen(host2.window)
            || dynamic != ([CLDSettings.shared boolForKey:@"video.backdrop"] && [CLDSettings.shared boolForKey:@"video.dynamic"])) return;
        if (!img) {
            img = CLDDrawnFrame(pv2, fit);
            if (dynamic) blur = UTBlurSample(img, level);
        }
        if (!img) { if (lastGlow.engine != e2) CLDAmbientOff(host2); CLDAmbientWhy(@"no frame of the video to take the colour from"); return; }
        CGFloat top,bottom,left,right;
        CLDPictureRows(img,&top,&bottom,&left,&right);
        CGRect pic = CGRectMake(fit.origin.x + fit.size.width*left, fit.origin.y + fit.size.height*top,
            fit.size.width*(right-left), fit.size.height*(bottom-top));
        CGRect hb = host2.bounds;
        CGRect band = CGRectIntersection(hb,[pv2 convertRect:pic toView:host2]);
        if (CGRectIsNull(band) || band.size.width < hb.size.width*.25) { CLDAmbientOff(host2); return; }
        if (left==0 && right==1 && fabs(band.size.width-hb.size.width)<6) {
            band.origin.x = CGRectGetMinX(hb);
            band.size.width = hb.size.width;
        }
        BOOL bars = band.size.height < hb.size.height-6 || band.size.width < hb.size.width-6;
        if (!bars) { CLDAmbientOff(host2); return; }
        // 2.1.52 (owner: «иногда все видео в эмбиент-режиме на секунду падает и только квадратик остаётся»): while the player
        // is between sizes (a page coming, a rotation) the picture's band came out tiny, and the black glow covered all but
        // that square. A band that is not a believable picture (too small, or off the screen's middle) shows no glow.
        BOOL believable = band.size.height >= hb.size.height * 0.18
                       && CGRectContainsPoint(CGRectInset(band, -hb.size.width * 0.1, -hb.size.height * 0.1), CGPointMake(CGRectGetMidX(hb), CGRectGetMidY(hb)));
        if (!believable) { CLDAmbientOff(host2); CLDAmbientWhy(@"picture band not believable"); return; }
        CLDAmbientGlow *g = objc_getAssociatedObject(host2, kGlowKey);
        if (!g) {
            g = [[CLDAmbientGlow alloc] initWithFrame:hb];
            objc_setAssociatedObject(host2, kGlowKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (!gHosts) gHosts = [NSHashTable weakObjectsHashTable];
            [gHosts addObject:host2];
        }
        // Right above the branch that holds the video view: under everything else TikTok draws on the page.
        UIView *branch = pv2;
        while (branch.superview && branch.superview != host2) branch = branch.superview;
        if (branch.superview != host2 || branch == g) { CLDAmbientOff(host2); return; }
        if (g.superview != host2) [host2 insertSubview:g aboveSubview:branch];
        else if ([host2.subviews indexOfObject:g] != [host2.subviews indexOfObject:branch] + 1) [host2 insertSubview:g aboveSubview:branch];
        if (!CGRectEqualToRect(g.frame, hb)) g.frame = hb;
        [g setBand:band];
        UIImageView *background = g.backdrop;
        if (blur && background.image && g.engine == e2 && !UIAccessibilityIsReduceMotionEnabled()) {
            [UIView transitionWithView:background duration:0.16
                options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionBeginFromCurrentState
                animations:^{ background.image = blur; } completion:nil];
        } else {
            [background.layer removeAllAnimations];
            background.image = blur;
        }
        [g offer:CLDSceneColor(img) engine:e2];
        static int n;
        if (n++ < 3) CLDLog(@"ambient: glow around %@ in %@ (picture rows %.2f–%.2f)", NSStringFromCGRect(band), NSStringFromCGRect(hb), top, bottom);
    };
    if (!pbuf) { apply(nil, nil); return; }
    gSampling = YES;
    dispatch_async(CLDAmbientQueue(), ^{
        UIImage *img = nil;
        @autoreleasepool { img = CLDFrameFromBuffer(pbuf); }
        CVPixelBufferRelease(pbuf);
        UIImage *blur = dynamic ? UTBlurSample(img, level) : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ gSampling = NO; apply(img, blur); });
    });
}

// The engine playing on screen right now (also used by «Пропуск спонсоров» for the time and the seek).
id CLDPlayingEngine(void) {
    id best = nil;
    for (id e in gEngines.allObjects) {
        if (CLDNumberFrom(e, NSSelectorFromString(@"playbackState")) != 1) continue;
        UIView *pv = CLDSafeKV(e, @"playerView");
        if ([pv isKindOfClass:UIView.class] && pv.window && pv.window.isKeyWindow) return e;
        if (!best) best = e;
    }
    return best;
}

// Do not control preloaded or offscreen players.
id UTVisibleEngine(UIWindow *window) {
    if (!window.isKeyWindow || CLDCommentsOpen(window)) return nil;
    UIView *root = CLDTopVCOf(window).view;
    id paused = nil;
    for (id e in gEngines.allObjects) {
        UIView *v = CLDSafeKV(e, @"playerView");
        if (![v isKindOfClass:UIView.class] || v.window != window || ![v isDescendantOfView:root]) continue;
        CGRect rect = [v convertRect:v.bounds toView:window];
        if (!CGRectContainsPoint(rect, CGPointMake(CGRectGetMidX(window.bounds), CGRectGetMidY(window.bounds)))) continue;
        BOOL hidden = NO;
        for (UIView *a = v; a; a = a.superview) if (a.hidden || a.alpha < 0.01) { hidden = YES; break; }
        if (hidden) continue;
        double state = CLDNumberFrom(e, NSSelectorFromString(@"playbackState"));
        if (state == 1) return e;
        if (state == 2) paused = e;
    }
    return paused;
}

static _Atomic(bool) utPlaybackSuspended;
static NSHashTable *utLiveRooms;
static void UTPauseLayers(CALayer *layer){
    if([layer isKindOfClass:AVPlayerLayer.class])[((AVPlayerLayer *)layer).player pause];
    for(CALayer *child in layer.sublayers)UTPauseLayers(child);
}
static void UTPauseMedia(void){
    utPlaybackSuspended=true;
    for(id room in utLiveRooms.allObjects)
        ((void(*)(id,SEL))objc_msgSend)(room,NSSelectorFromString(@"pauseRoom"));
    SEL pause=NSSelectorFromString(@"pause");
    for(id engine in gEngines.allObjects)if([engine respondsToSelector:pause])
        ((void(*)(id,SEL))objc_msgSend)(engine,pause);
    for(UIWindow *window in UIApplication.sharedApplication.windows)UTPauseLayers(window.layer);
    AVAudioSession *session=AVAudioSession.sharedInstance;
    if([session.category isEqualToString:AVAudioSessionCategoryPlayback])
        [session setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:NULL];
}
%group UTLivePlayback
%hook UTLiveAudience
- (void)startPlayIfNeeded {
    if(utPlaybackSuspended)return;
    __weak id weakRoom=self;
    void (^track)(void)=^{
        id room=weakRoom;
        if(!room)return;
        [utLiveRooms addObject:room];
        if(utPlaybackSuspended)((void(*)(id,SEL))objc_msgSend)(room,NSSelectorFromString(@"pauseRoom"));
    };
    if(NSThread.isMainThread)track();else dispatch_async(dispatch_get_main_queue(),track);
    %orig;
}
%end
%end
%hook TTVideoEngine
- (void)play {
    if(utPlaybackSuspended)return;
    %orig;
    __weak id player=self;
    void (^track)(void)=^{
        id engine=player;
        if(!engine)return;
        if (!gEngines) gEngines = [NSHashTable weakObjectsHashTable];
        [gEngines addObject:engine];
        if(utPlaybackSuspended && [engine respondsToSelector:@selector(pause)])
            ((void(*)(id,SEL))objc_msgSend)(engine,@selector(pause));
    };
    if(NSThread.isMainThread) track(); else dispatch_async(dispatch_get_main_queue(),track);
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    CLDSettings *prefs=CLDSettings.shared;
    if(![UnityTokPreferencesOrStandard() objectForKey:@"video.backdrop"]){
        id legacy=[prefs objectForKey:@"video.ambient"];
        [prefs setBool:(!legacy || [legacy boolValue] || [prefs boolForKey:@"video.dynamic"]) forKey:@"video.backdrop"];
    }
    NSNotificationCenter *nc=NSNotificationCenter.defaultCenter;
    for(NSString *name in @[UIApplicationDidEnterBackgroundNotification,UIApplicationProtectedDataWillBecomeUnavailable]){
        [nc addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){UTPauseMedia();}];
    }
    for(NSString *name in @[UIApplicationWillEnterForegroundNotification,UIApplicationDidBecomeActiveNotification]){
        [nc addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){utPlaybackSuspended=false;}];
    }
    Class audience=objc_getClass("_TtC11GBLLiveRoom29AudiencePlayStatusServiceImpl");
    if([audience instancesRespondToSelector:NSSelectorFromString(@"startPlayIfNeeded")] &&
       [audience instancesRespondToSelector:NSSelectorFromString(@"pauseRoom")]){
        utLiveRooms=[NSHashTable weakObjectsHashTable];
        %init(UTLivePlayback,UTLiveAudience=audience);
    }
    if (!objc_getClass("TTVideoEngine")) return;
    %init;
    NSTimer *tick = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(__unused NSTimer *t) {
        if (gSampling || (!gEngines.count && !gHosts.count)) return;
        static unsigned n;   // «Режим производительности»: a look once a second instead of twice
        static CFTimeInterval firstActive;
        if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) { firstActive=0; return; }
        CFTimeInterval now=CACurrentMediaTime();
        if (!firstActive) firstActive=now;
        if (now-firstActive<1.0) return;
        BOOL economical = CLDSettings.shared.perfMode || NSProcessInfo.processInfo.lowPowerModeEnabled;
        if (economical && (n++ % 4)) return;
        @try { CLDAmbientTick(); } @catch (__unused NSException *e) {}
    }];
    tick.tolerance = 0.04;
}
