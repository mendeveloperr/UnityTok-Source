// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "UnityTokPreferences.h"
// Avatar shapes — a device-local look: EVERY avatar the app shows (yours and
// everyone else's) is masked into the chosen shape (circle / squircle / cookie /
// hexagon / rounded square) with an optional stroke (avatar.border, colour
// avatar.borderColor, black by default). Nothing is sent anywhere.
//
// Gated by feature.avatarShape. Hooked avatar classes are always avatars; a bare
// UIImageView counts as one when its loaded URL is on TikTok's avatar CDN
// ("-avt-" buckets). The mask goes on the image view itself,
// plus any same-size ancestor up to the host, and their cornerRadius is zeroed
// (restored on removal) — an inner circular clip would otherwise hide the shape.
//
// Surfaces (class-dump 47.5.0):
//   TTKAvatarAvatarView              props.uid      — unified avatar: profile, lists, inbox
//   TTKCommentAvatarView             URL            — comments
//   AWEPlayInteractionUserAvatarView model.author   — feed side bar
//   AWEProfileShareAvatarHeaderView  user           — profile share / edit header
//   GBLSocialAvatarView              URL            — social / suggested cards
//   AWEIMAvatarView                  model uid      — DMs
//   TTKAvatar (NSObject)             avatarImageView — inbox / chat list, story items
//
// VERIFY ON DEVICE: the URL fallback assumes TikTok's ".../<hash>~tplv-…" avatar
// URLs; a story ring or border drawn on the image layer itself gets clipped
// to the shape too.
#import "CLDFront.h"
#import "CLDRate.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDShapes.h"
#import "UTAccount.h"
#import "CLDAvatarHook.h"
#import "CLDTheme.h"
#import "CLDFrameAssets.h"
#import "CLDLoc.h"

static BOOL      gEnabled = NO;
static NSInteger gShape   = 0;              // 0 circle, 1 squircle, 2 cookie, 3 hexagon, 4 rounded
static BOOL      gBorder  = YES;
static BOOL      gBanners = NO;             // avatar.banners: profile banners get the shape too
static UIColor  *gBorderColor;
static BOOL      gSpin    = NO;             // avatar.spin: the shape (mask, ring, border) turns
static double    gSpinSecs = 8;             // avatar.spinSpeed: seconds per turn
static const void *kBorderKey = &kBorderKey; // our stroke CAShapeLayer, on the picture only
static const void *kMaskKey   = &kMaskKey;   // our CAShapeLayer, per view
static const void *kRadiusKey = &kRadiusKey; // the view's cornerRadius before we zeroed it

// «Вращение формы» (owner 0.42): only the shape turns — our mask, ring and border layers —
// never the picture. Circle has nothing to show turning.
static void CLDSpinOn(CALayer *l, CALayer *base) {
    [CLDShapes spinLayer:l seconds:gSpinSecs on:gSpin && gEnabled && gShape != 0 base:base];
}
static void CLDSpin(CALayer *l) { CLDSpinOn(l, nil); }
// The avatar's shape path; a smaller one while it spins, so no corner is cut (0.46).
static UIBezierPath *CLDAvatarPath(CGRect r) {
    return gSpin && gEnabled && gShape != 0 ? [CLDShapes spinPathForShape:gShape inRect:r] : [CLDShapes avatarPathForShape:gShape inRect:r];
}
static const void *kRetryKey  = &kRetryKey;  // late-image retries used on this host
// Every view we masked or stroked (weak). A settings change re-shapes them directly:
// views off screen (other tabs, reusable cells) get no layout pass until they are
// resized, so a relayout alone left the old shape there until a relaunch.
static NSHashTable<UIView *> *gTouched;

static void CLDTouch(UIView *v) {
    if (!NSThread.isMainThread) return;
    if (!gTouched) gTouched = [NSHashTable weakObjectsHashTable];
    [gTouched addObject:v];
}

static id CLDKV(id obj, NSString *key) {
    if (!obj) return nil;
    return CLDSafeKV(obj, key);
}

// The avatar picture: the host itself when it is an image view, else the LARGEST image
// view inside it — the first one found is often the small verified / live / badge icon.
static UIImageView *CLDFindImageView(UIView *v, int depth) {
    if ([v isKindOfClass:UIImageView.class]) return (UIImageView *)v;
    UIImageView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *level = [v.subviews mutableCopy];
    for (int d = 0; d < depth && level.count; d++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *s in level) {
            if (s.hidden) continue;
            CGFloat area = s.bounds.size.width * s.bounds.size.height;
            if ([s isKindOfClass:UIImageView.class] && area > bestArea) { best = (UIImageView *)s; bestArea = area; }
            [next addObjectsFromArray:s.subviews];
        }
        level = next;
    }
    return best;
}

static BOOL CLDActive(void) { return gEnabled && (gShape != 0 || gBorder); }

// Inside a profile banner? Its picture sits on the avatar CDN too, so the URL check alone
// shaped it (class-dump 47.5.0: TikTokProfilePlatformImpl.TTKProfileBackgroundView).
static BOOL CLDInBanner(UIView *v) {
    static Class banner, video;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        banner = objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView");
        video = objc_getClass("_TtC21TikTokUserProfileImpl43TTKProfileBackgroundVideoPreviewContentView");
    });
    for (int i = 0; v && i < 10; i++, v = v.superview)
        if ((banner && [v isKindOfClass:banner]) || (video && [v isKindOfClass:video])) return YES;
    return NO;
}

// 1 an avatar picture (TikTok avatar CDN), 0 something else, -1 not loaded yet.
static int CLDURLIsAvatar(UIImageView *iv) {
    if (![iv respondsToSelector:sel_registerName("bd_imageURL")]) return 0;
    NSURL *url = CLDImageURLOf(iv);   // 2.1.38: never retains what is not a live object
    if (!url) return -1;
    NSString *path = ((NSURL *)url).path.lowercaseString;
    return [path containsString:@"-avt-"] || [path containsString:@"/avatar"];
}

static void CLDSetBorder(UIView *v, BOOL on) {
    CAShapeLayer *line = objc_getAssociatedObject(v, kBorderKey);
    if (on && (v.bounds.size.width > 220 || v.bounds.size.height > 220)) on = NO;   // stray layout pass
    if (!on || !gBorder) { [line removeFromSuperlayer]; objc_setAssociatedObject(v, kBorderKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    if (!line) {
        line = [CAShapeLayer layer];
        line.name = @"cld.border";
        line.fillColor = UIColor.clearColor.CGColor;
        objc_setAssociatedObject(v, kBorderKey, line, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (line.superlayer != v.layer) [v.layer addSublayer:line];
    CLDTouch(v);
    CGRect b = v.bounds;
    CGFloat w = MAX(1.0, MIN(3.0, b.size.width * 0.035));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    line.frame = b;
    line.path = CLDAvatarPath(b).CGPath;
    line.lineWidth = w * 2;   // the mask hides the outer half of the stroke
    line.strokeColor = (gBorderColor ?: UIColor.blackColor).CGColor;
    line.zPosition = 1000;
    [CATransaction commit];
    CLDSpin(line);
}

static void CLDSetMask(UIView *v, BOOL on) {
    if(on && [v.layer.mask.name isEqual:@"ut.portrait.cover"])return;
    CAShapeLayer *mask = objc_getAssociatedObject(v, kMaskKey);
    if (!on) {
        if (!mask) return;
        // 2.1.43: the record goes first, so the guard in -[CALayer setMask:] lets our own removal through
        objc_setAssociatedObject(v, kMaskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (v.layer.mask == mask) v.layer.mask = nil;
        NSNumber *r = objc_getAssociatedObject(v, kRadiusKey);
        if (r) { v.layer.cornerRadius = r.doubleValue; v.layer.masksToBounds = r.doubleValue > 0; }
        objc_setAssociatedObject(v, kRadiusKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    CGRect b = v.bounds;
    if (b.size.width < 4 || b.size.height < 4) return;
    if (!mask) {
        mask = [CAShapeLayer layer];
        mask.name = @"cld.mask";
        objc_setAssociatedObject(v, kMaskKey, mask, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kRadiusKey, @(v.layer.cornerRadius), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDTouch(v);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    mask.frame = b;
    mask.path = CLDAvatarPath(b).CGPath;
    // TikTok re-applies its round clip on later layouts; with masksToBounds off that
    // corner radius no longer clips, so the shape stays visible (a squircle inside a
    // circle clip would still look round).
    // 2.1.7 (owner: «при выходе из историй аватарка на пол секунды становится квадратной»): the radius itself stays.
    // TikTok's story transitions read the avatar's cornerRadius for the shape the flying picture lands in; at 0 it
    // landed square. Without masksToBounds the radius clips nothing, so our mask alone still gives the shape. A layer
    // with its own border keeps the old behaviour (a round border would show inside a shape bigger than the circle).
    if (v.layer.borderWidth > 0) v.layer.cornerRadius = 0;
    v.layer.masksToBounds = NO;
    v.layer.mask = mask;
    [CATransaction commit];
    CLDSpinOn(mask, v.layer);   // a mask runs on the masked layer's clock
}

// For a wrapper that also holds other things (the profile "+" story button, a live
// badge): only switch its round clip off instead of masking it, so those stay whole.
static const void *kClipKey = &kClipKey;   // the wrapper's masksToBounds before we turned it off
// 2.1.66 (owner's photo: a dark square behind a shaped avatar on a profile): such a wrapper often has a fill of its own
// (TikTok's placeholder behind the picture) that its round clip used to cut to a circle; with the clip off it showed as a
// square. While the clip is off the fill is off too (given back with the clip).
static const void *kClipFillKey = &kClipFillKey;
static void CLDSetUnclip(UIView *v, BOOL on) {
    NSNumber *was = objc_getAssociatedObject(v, kClipKey);
    if (on) {
        if (!was) objc_setAssociatedObject(v, kClipKey, @(v.layer.masksToBounds), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.layer.masksToBounds = NO;
        BOOL squareish = v.bounds.size.width >= 16 && fabs(v.bounds.size.width - v.bounds.size.height) <= 4;
        if (squareish && v.layer.cornerRadius >= v.bounds.size.width * 0.3 && !objc_getAssociatedObject(v, kClipFillKey)) {
            CGColorRef bg = v.layer.backgroundColor;
            if (bg && CGColorGetAlpha(bg) > 0.02) {
                objc_setAssociatedObject(v, kClipFillKey, (__bridge id)bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                v.layer.backgroundColor = NULL;
            }
        }
    } else if (was) {
        v.layer.masksToBounds = was.boolValue;
        objc_setAssociatedObject(v, kClipKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        id fill = objc_getAssociatedObject(v, kClipFillKey);
        if (fill) { v.layer.backgroundColor = (__bridge CGColorRef)fill; objc_setAssociatedObject(v, kClipFillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    }
}

// A corner badge / online dot: a small view (named *Badge* / *Online* / *Active*, or a small
// saturated round view) that sits near the avatar's edge, so a shape mask on an ancestor cuts it.
static BOOL CLDIsCornerBadge(UIView *v) {
    CGSize s = v.bounds.size;
    if (s.width < 6 || s.width > 24 || fabs(s.width - s.height) > 3 || v.hidden || v.alpha < 0.05) return NO;
    NSString *n = NSStringFromClass(v.class);
    if ([n containsString:@"Badge"] || [n containsString:@"Online"] || [n containsString:@"Active"] || [n containsString:@"Dot"] ||
        [n containsString:@"Mark"] || [n containsString:@"Tag"]) return YES;
    CGFloat h = 0, sat = 0, b = 0, a = 0;
    UIColor *c = v.backgroundColor;
    if (!c && [v.layer isKindOfClass:CAShapeLayer.class]) c = [UIColor colorWithCGColor:((CAShapeLayer *)v.layer).fillColor];
    return [c getHue:&h saturation:&sat brightness:&b alpha:&a] && a > 0.6 && sat > 0.3 && b > 0.4;
}

// Does `v` show anything besides `child` (the branch that leads to the picture)?
static BOOL CLDHasOtherContent(UIView *v, UIView *child) {
    for (UIView *s in v.subviews)
        if (s != child && !s.hidden && s.alpha > 0.01 && s.bounds.size.width > 1 && ![s.layer.name isEqualToString:@"cld.frame"]) return YES;
    return NO;
}

// 0.56 (owner: «при форме аватара обрезается точка статуса онлайн»): the online dot / verified
// badge is a sibling of the picture and loads after the shape mask is applied, so a masked
// ancestor clips it. Any corner badge that sticks out of a masked ancestor frees that ancestor's
// clip (its pictures keep their own shape). Runs on every avatar layout.
// A visible corner badge anywhere inside `v` (a wrapper holding one is never shape-masked).
static BOOL CLDHasBadgeIn(UIView *v, int depth) {
    for (UIView *s in v.subviews) {
        if (CLDIsCornerBadge(s)) return YES;
        if (depth > 0 && !s.hidden && CLDHasBadgeIn(s, depth - 1)) return YES;
    }
    return NO;
}

// 0.58 (owner's inbox dump: the dot TTKAvatarCommonBadgeView sits INSIDE the 56 pt wrapper, at
// its corner — 0.56 only freed it when it stuck out of the rectangle, but the shape cuts the
// corner even inside it). A badge's ancestors lose OUR shape mask (cld.mask) whatever the
// geometry — the picture's own view keeps its shape — and round clips it sticks out of open.
static void CLDFreeBadgeUp(UIView *badge) {
    if (!badge.superview) return;
    int i = 0;
    for (UIView *up = badge.superview; up && i < 4; up = up.superview, i++) {
        if ([up isKindOfClass:UIImageView.class]) continue;
        if ([up.layer.mask.name isEqualToString:@"cld.mask"]) {
            CLDSetMask(up, NO);
            CLDSetUnclip(up, YES);
            continue;
        }
        CGRect r = [badge convertRect:badge.bounds toView:up];
        BOOL clips = up.layer.masksToBounds || up.clipsToBounds;
        if (clips && !CGRectContainsRect(up.bounds, r)) {
            CGFloat radius = up.layer.cornerRadius;
            up.clipsToBounds = NO; up.layer.masksToBounds = NO;
            for (UIView *sv in up.subviews)
                if ([sv isKindOfClass:UIImageView.class] && sv != badge) {
                    if(objc_getAssociatedObject(sv,kMaskKey)){sv.layer.masksToBounds=NO;continue;}
                    sv.layer.cornerRadius = radius > 0 ? radius : sv.bounds.size.width / 2;
                    sv.layer.masksToBounds = YES;
                }
        }
        if (up.bounds.size.width > 120) break;   // past the avatar block
    }
}

static void CLDFreeAvatarBadges(UIView *root, int depth) {
    for (UIView *v in root.subviews) {
        if (CLDIsCornerBadge(v)) { CLDFreeBadgeUp(v); continue; }
        if (depth > 0) CLDFreeAvatarBadges(v, depth - 1);
    }
}

// host: the hooked view. inner: where the picture is (nil → search). uid: the
// user the host shows, when the class knows it (nil → match by image URL).
// host: a view known to show an avatar. byURL: only the picture's URL says it is one.

#pragma mark - Avatar frames («Рамки аватаров», avatar.frame, 0.60)

// One universal overlay for every avatar the mod already recognises (the same entry point as the
// shapes — CLDShapeAvatarEx — so profile, feed, comments, chats, lists, stories, reposts all get
// it with no per-screen code). Only the decorative picture is drawn (backdrop / ring cut out
// offline, CLDFrameAssets.h); each asset knows where the AVATAR circle sits in its own pixels, so
// the picture is scaled by the avatar's radius and centred on it — any size, any shape (the
// shapes are inscribed in the same square). It lives in the nearest ancestor that does NOT clip,
// above the avatar's whole block: shape masks, round clips and story rings never cut it, and the
// online dot / badges stay under it untouched. One overlay per avatar picture, never two.
static NSInteger gFrame = 0;                   // avatar.frame: 0 off, 1… = cld_frames[n-1], 101… badge frames
static BOOL gSocialFrames = NO;                // 0.84: anyone on the badges server wears a frame
static const void *kDecoKey = &kDecoKey;       // on the avatar picture: its overlay
static const void *kWantDecoKey = &kWantDecoKey; // on the avatar picture: it had a frame and only left the window (0.74)
static NSHashTable *gDecos;                    // every overlay alive (weak), for the sweep

// 0.64 (owner: «рамки иногда берут форму аватара»): a plain UIView drawing through its layer, NOT a
// UIImageView — the avatar search (largest image view in the block) and every UIImageView hook
// (shape mask, accent tint, share-sheet avatars) no longer see it.
@interface CLDFrameDeco : UIView
@property (nonatomic, weak) UIView *picture;
@property (nonatomic) NSInteger kind;
@property (nonatomic) BOOL covered;              // 0.71: last occlusion answer (see CLDDecoAlpha)
@property (nonatomic) CFTimeInterval coveredAt;  // when it was asked
@property (nonatomic, weak) UIView *cover;       // 0.75: a bar of the screen above the avatar (see CLDLayoutDeco)
@end
@implementation CLDFrameDeco
@end

static const NSInteger kRaysKind = 200;
static const CGFloat kRaysSide = 360, kRaysR = 90;   // the picture, and the avatar circle in it
static BOOL CLDFrameKindValid(NSInteger k) { return k == kRaysKind; }


// «Лучи», drawn once: a warm glow, ~34 golden rays of uneven length out of the avatar's edge, a bright white rim and
// a few sparks — transparent inside the avatar (the hole itself follows the avatar's shape: CLDRaysLayout).
static UIImage *CLDRaysImage(void) {
    static UIImage *img;
    if (img) return img;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    fmt.scale = 2;
    const CGFloat S = kRaysSide, R = kRaysR, c = S / 2;
    img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef cx = rc.CGContext;
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        // glow
        CGFloat gc[] = { 1.0, 0.86, 0.52, 0.75,   1.0, 0.80, 0.40, 0.0 };
        CGFloat gl[] = { 0, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, gc, gl, 2);
        CGContextDrawRadialGradient(cx, g, CGPointMake(c, c), R * 0.96, CGPointMake(c, c), R * 1.62, 0);
        CGGradientRelease(g);
        // rays
        __block uint32_t seed = 0x5EED1234;
        CGFloat (^rnd)(void) = ^CGFloat { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / (CGFloat)(1 << 24); };
        CGContextSaveGState(cx);
        CGContextSetShadowWithColor(cx, CGSizeZero, 6, [UIColor colorWithRed:1 green:0.85 blue:0.45 alpha:0.9].CGColor);
        const int n = 34;
        for (int i = 0; i < n; i++) {
            CGFloat a = (CGFloat)i / n * 2 * M_PI + rnd() * 0.08;
            CGFloat len = R * (1.38 + rnd() * 0.42), w = 0.045 + rnd() * 0.035;
            CGPoint p0 = CGPointMake(c + cos(a - w) * R * 0.98, c + sin(a - w) * R * 0.98);
            CGPoint p1 = CGPointMake(c + cos(a + w) * R * 0.98, c + sin(a + w) * R * 0.98);
            CGPoint tip = CGPointMake(c + cos(a) * len, c + sin(a) * len);
            CGContextBeginPath(cx);
            CGContextMoveToPoint(cx, p0.x, p0.y);
            CGContextAddLineToPoint(cx, tip.x, tip.y);
            CGContextAddLineToPoint(cx, p1.x, p1.y);
            CGContextClosePath(cx);
            CGContextSaveGState(cx);
            CGContextClip(cx);
            CGFloat rc2[] = { 1.0, 0.97, 0.85, 0.95,   1.0, 0.82, 0.38, 0.0 };
            CGGradientRef rg = CGGradientCreateWithColorComponents(sp, rc2, gl, 2);
            CGContextDrawLinearGradient(cx, rg, CGPointMake(c + cos(a) * R, c + sin(a) * R), tip, 0);
            CGGradientRelease(rg);
            CGContextRestoreGState(cx);
        }
        CGContextRestoreGState(cx);
        // white rim
        CGContextSaveGState(cx);
        CGContextSetShadowWithColor(cx, CGSizeZero, 8, [UIColor colorWithWhite:1 alpha:0.95].CGColor);
        CGContextSetStrokeColorWithColor(cx, [UIColor colorWithWhite:1 alpha:0.95].CGColor);
        CGContextSetLineWidth(cx, 3.2);
        CGContextStrokeEllipseInRect(cx, CGRectMake(c - R * 1.0, c - R * 1.0, R * 2.0, R * 2.0));
        CGContextRestoreGState(cx);
        // sparks
        for (int i = 0; i < 16; i++) {
            CGFloat a = rnd() * 2 * M_PI, d = R * (1.35 + rnd() * 0.55), rr = 1.2 + rnd() * 1.8;
            CGContextSetFillColorWithColor(cx, [UIColor colorWithRed:1 green:0.9 blue:0.6 alpha:0.6 + rnd() * 0.4].CGColor);
            CGContextFillEllipseInRect(cx, CGRectMake(c + cos(a) * d - rr, c + sin(a) * d - rr, rr * 2, rr * 2));
        }
        CGColorSpaceRelease(sp);
    }];
    return img;
}

static UIImage *CLDFrameImage(NSInteger kind) {
    if (kind == kRaysKind) return CLDRaysImage();
    static UIImage *cache[8];
    if (kind < 1 || kind > CLD_FRAME_COUNT || kind > 8) return nil;
    if (!cache[kind - 1]) {
        const CLDFrameAsset *a = &cld_frames[kind - 1];
        cache[kind - 1] = [UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)a->png length:a->len freeWhenDone:NO]];
    }
    return cache[kind - 1];
}

@interface CLDAvatarWeakBox : NSObject
@property (nonatomic, weak) id obj;
@end
@implementation CLDAvatarWeakBox
@end
static CLDAvatarWeakBox *CLDWeakBoxOf(id o) { CLDAvatarWeakBox *b = [CLDAvatarWeakBox new]; b.obj = o; return b; }

static BOOL CLDClips(UIView *v) { return v.clipsToBounds || v.layer.masksToBounds || v.layer.mask != nil; }

// 0.63 (owner's photos: «рамки слишком огромные»): the decoration is drawn at 60 % of the asset's own
// fit, shrunk towards the avatar's TOP edge — the hands / paws stay on the rim, much less sticks out.
// 0.69 (owner: «в некоторых местах рамки мельче»): the same 60 % everywhere, never shrunk further.
static const CGFloat kDecoScale = 0.60;

// 0.75 (owner: «рамки часто отстают от аватарок»): where the picture really is on screen. With no
// animation between it and the host, the model rect — written before the frame is committed
// (the run-loop observer in CLDDecoClockStart), so the overlay and the list move in the same frame.
// While something between them animates (a cell sliding in, a panel easing), the model already
// holds the END of the move: the on-screen (presentation) position is followed instead.
// 2.1.47 (owner: «мод нагревает телефон»): the frames' display link ran at up to 120 Hz for as long as any framed
// avatar existed, so the screen never dropped to the video's rate. Now it sleeps once nothing has moved for half a
// second, and the run-loop observer (any touch, scroll, layout or new animation) wakes it.
static BOOL gDecoMoved;
static CGRect CLDPicRect(UIView *pic, UIView *host) {
    BOOL animating = NO;
    for (UIView *v = pic; v && v != host; v = v.superview) if (v.layer.animationKeys.count) { animating = YES; break; }
    if (animating) gDecoMoved = YES;
    if (animating) {
        CALayer *pl = pic.layer.presentationLayer, *hl = host.layer.presentationLayer;
        if (pl && hl) {
            CGRect r = [pl convertRect:pl.bounds toLayer:hl];
            if (!CGRectIsNull(r) && isfinite(r.origin.x) && isfinite(r.origin.y)) return r;
        }
    }
    return [pic convertRect:pic.bounds toView:host];
}

// Where the decoration goes, in `host` coordinates.
static CGRect CLDDecoRectFor(CGRect pr, NSInteger kind, CGFloat scale) {
    if (kind == kRaysKind) {   // centred on the avatar, its circle = the avatar's
        CGFloat k = (pr.size.width / 2.0) / kRaysR;
        return CGRectMake(CGRectGetMidX(pr) - kRaysSide / 2 * k, CGRectGetMidY(pr) - kRaysSide / 2 * k, kRaysSide * k, kRaysSide * k);
    }
    if (kind < 1 || kind > CLD_FRAME_COUNT) return CGRectZero;
    const CLDFrameAsset *a = &cld_frames[kind - 1];
    CGFloat k = (pr.size.width / 2.0) / a->r;
    CGRect f = CGRectMake(CGRectGetMidX(pr) - a->cx * k, CGRectGetMidY(pr) - a->cy * k, a->w * k, a->h * k);
    CGPoint p = CGPointMake(CGRectGetMidX(pr), CGRectGetMinY(pr));   // scale about the top-centre of the avatar
    return CGRectMake(p.x + (f.origin.x - p.x) * scale, p.y + (f.origin.y - p.y) * scale,
                      f.size.width * scale, f.size.height * scale);
}
static CGRect CLDDecoRect(UIView *pic, UIView *host, NSInteger kind) {
    return CLDDecoRectFor([pic convertRect:pic.bounds toView:host], kind, kDecoScale);
}

// Would `host` itself or anything above it cut a rectangle (host coordinates)?
static BOOL CLDCutsRect(UIView *host, CGRect f) {
    for (UIView *a = host; a && ![a isKindOfClass:UIWindow.class]; a = a.superview) {
        if (!CLDClips(a)) continue;
        CGRect r = [host convertRect:f toView:a];
        if (!CGRectContainsRect(CGRectInset(a.bounds, -1, -1), r)) return YES;
    }
    return NO;
}

static UIViewController *CLDOwningVC(UIView *v) {
    for (UIResponder *r = v.nextResponder; r; r = r.nextResponder)
        if ([r isKindOfClass:UIViewController.class]) return (UIViewController *)r;
    return nil;
}

// The pre-0.69 parent (first ancestor clearly bigger than the picture that does not clip, or its
// list): only for an avatar no screen (view controller) owns.
static UIView *CLDDecoHostNear(UIView *pic) {
    CGFloat w = pic.bounds.size.width;
    int i = 0;
    for (UIView *up = pic.superview; up && i < 10; up = up.superview, i++) {
        if ([up isKindOfClass:UIWindow.class]) return nil;
        if ([up isKindOfClass:UIScrollView.class]) return up;
        if (!CLDClips(up) && up.bounds.size.width >= w * 1.25 && up.bounds.size.height >= w * 0.9) return up;
    }
    return nil;
}

// 0.69 (owner: «у людей без баннера обрезается рамка», «интерфейс их не перекрывает — пусть они поверх
// него будут»): the overlay lives in the ROOT VIEW of the screen that shows the avatar, on top of all
// of it — no cell, list, header or note bubble clips or covers it any more. A child screen whose view
// would still cut it hands it to its parent; never past a navigation / tab container (those hold the
// bars). It follows the avatar while any list in between scrolls (setContentOffset hook below).
// 0.70 (owner: «в профиле без баннера обрезание осталось»): not the FIRST screen view that doesn't
// cut it — a child screen inside a list (the profile header) still sat under the screen's own top
// bar and iOS's scroll-edge fade, which hid the top of the frame. Now the TOPMOST screen view below
// the navigation / tab containers, so nothing of that screen is drawn over it.
// 0.73 (owner's share-sheet photo: «рамки обрезаются»): every screen view up the chain is a
// candidate; the TOPMOST one that does not cut the frame wins. When all of them cut it (a list in a
// container added by hand, no screen of its own), the nearest ancestor above that does not.
static UIView *CLDDecoHost(UIView *pic, NSInteger kind) {
    NSMutableArray<UIView *> *cands = [NSMutableArray array];
    UIViewController *vc = CLDOwningVC(pic);
    for (int i = 0; vc && i < 8; i++, vc = vc.parentViewController) {
        if ([vc isKindOfClass:UINavigationController.class] || [vc isKindOfClass:UITabBarController.class]) break;
        UIView *h = vc.isViewLoaded ? vc.view : nil;
        if (!h || h.window != pic.window || ![pic isDescendantOfView:h]) break;
        if ([h isKindOfClass:UIScrollView.class]) continue;   // a list screen's own view scrolls: its parent
        [cands addObject:h];
    }
    for (UIView *h in cands.reverseObjectEnumerator)
        if (!CLDCutsRect(h, CLDDecoRect(pic, h, kind))) return h;
    UIView *base = cands.lastObject ?: CLDDecoHostNear(pic);
    for (UIView *a = base.superview; a && ![a isKindOfClass:UIWindow.class]; a = a.superview) {
        if ([a isKindOfClass:UIScrollView.class] || [NSStringFromClass(a.class) hasPrefix:@"UITransition"]) continue;
        if (!CLDCutsRect(a, CLDDecoRect(pic, a, kind))) return a;
    }
    return base;
}

// 0.70 (owner: «рамки перекрывают «мысли» в профиле»): the thought / note bubble over an avatar
// (TTKThoughtBubbleBackgroundView in the profile, the notes over the inbox's story avatars) stays on
// top — its shape is cut out of the frame. Found once per placement near the avatar.
static BOOL CLDIsNoteBubble(UIView *v) {
    NSString *n = NSStringFromClass(v.class);
    return [n containsString:@"ThoughtBubble"] || [n containsString:@"NoteBubble"] || [n containsString:@"StoryNote"] ||
           [n containsString:@"ThoughtContent"] || [n containsString:@"ThoughtEntrance"];
}
static UIView *CLDFindNoteBubble(UIView *root, int depth) {
    for (UIView *s in root.subviews) {
        if (s.hidden || s.alpha < 0.05 || [s isKindOfClass:CLDFrameDeco.class]) continue;
        if (CLDIsNoteBubble(s)) return s;
        if (depth > 0) { UIView *f = CLDFindNoteBubble(s, depth - 1); if (f) return f; }
    }
    return nil;
}
static UIView *CLDNoteBubbleNear(UIView *pic) {
    // 0.71 (owner: «сделай, чтобы рамки снова перекрывали «мысли», только нормально»): the frame is
    // whole again, drawn over the bubble — no hole cut out of it.
    if (YES) return nil;
    UIView *up = pic.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        UIView *b = CLDFindNoteBubble(up, 3);
        if (b) return b;
        if (up.bounds.size.width > pic.bounds.size.width * 3) break;   // past the avatar's block
    }
    return nil;
}
static const void *kNoteKey = &kNoteKey;   // on a deco: the note bubble it leaves visible (weak box)

// 0.73 (owner: «скрытие мыслей не работает»): the bubbles are not only the profile's
// TTKThoughtBubbleBackgroundView — the inbox's notes over story avatars are TTKStoryNoteBubbleView,
// the «add a thought» entry ThoughtEntranceTriggerView (TikTokSocialImplSwift)… Every avatar's
// layout looks around it and hides any such bubble while avatar.hideThoughts is on.
static NSHashTable<UIView *> *gHiddenNotes;
static void CLDHideNotesIn(UIView *root, int depth, BOOL hide) {
    for (UIView *s in root.subviews) {
        if (CLDIsNoteBubble(s)) {
            if (hide && !s.hidden) {
                if (!gHiddenNotes) gHiddenNotes = [NSHashTable weakObjectsHashTable];
                [gHiddenNotes addObject:s];
                s.hidden = YES;
            }
            continue;
        }
        if (depth > 0) CLDHideNotesIn(s, depth - 1, hide);
    }
}
static void CLDHideNotesNear(UIView *pic) {
    if (![CLDSettings.shared boolForKey:@"avatar.hideThoughts"]) return;
    UIView *up = pic.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        CLDHideNotesIn(up, 3, YES);
        if (up.bounds.size.width > pic.bounds.size.width * 3) break;   // past the avatar's block
    }
}
void CLDShowHiddenNotes(void) {   // the switch went off: TikTok's bubbles back
    for (UIView *v in gHiddenNotes.allObjects) v.hidden = NO;
    [gHiddenNotes removeAllObjects];
}

// Shown only while the picture really is: hidden / faded anywhere between it and the host hides it,
// and so does a picture scrolled (or clipped) out of a list or container between them.
static CGFloat CLDDecoAlpha(UIView *pic, UIView *host, CLDFrameDeco *d) {
    CGFloat a = 1;
    CGPoint c = CGPointMake(CGRectGetMidX(pic.bounds), CGRectGetMidY(pic.bounds));
    for (UIView *v = pic; v && v != host; v = v.superview) {
        if (v.hidden) return 0;
        a *= v.alpha;
        if (v != pic && CLDClips(v) && ![v.layer.mask.name isEqualToString:@"cld.mask"] &&
            !CGRectContainsPoint(v.bounds, [pic convertPoint:c toView:v])) return 0;
    }
    // Under the status bar / a screen's top bar area of the host: gone with the avatar.
    CGPoint ch = [pic convertPoint:c toView:host];
    if (ch.y < host.safeAreaInsets.top) return 0;
    // 0.70 (owner: «когда печатаешь комментарий, рамки под плашкой комментов не скрываются»): the
    // avatar is under something else of the screen — the comment field, a panel, a bar: what a touch
    // at the avatar's centre would reach is neither inside its list nor around it → hidden.
    // 0.71 optimisation: the hit test runs at most every 0.12 s per overlay (a scroll frame reuses it).
    CFTimeInterval now = CACurrentMediaTime();
    if (!d || now - d.coveredAt > 0.12) {
        UIView *container = pic.superview;
        for (UIView *v = pic.superview; v && v != host; v = v.superview) if ([v isKindOfClass:UIScrollView.class]) { container = v; break; }
        UIView *hit = [host hitTest:ch withEvent:nil];
        BOOL covered = hit && container && ![hit isDescendantOfView:container] && ![container isDescendantOfView:hit];
        // 2.1.10 (owner: «частая пропажа рамки аватара»): TikTok's profile header hands touches in its empty parts to
        // the grid under it (its own -hitTest:), so the grid «covered» the avatar and the frame went. Only something
        // that is really drawn over the avatar counts: on the way from the hit view up to the host, a view with an
        // opaque fill or a blur that contains the avatar's centre.
        if (covered) {
            BOOL drawn = NO;
            for (UIView *v = hit; v && v != host && !drawn; v = v.superview) {
                if ([pic isDescendantOfView:v]) break;   // an ancestor of the avatar itself is not over it
                CGFloat a = v.backgroundColor ? CGColorGetAlpha(v.backgroundColor.CGColor) : 0;
                BOOL fill = (a >= 0.5 && v.alpha >= 0.5) || [v isKindOfClass:UIVisualEffectView.class];
                if (fill && CGRectContainsPoint(v.bounds, [host convertPoint:ch toView:v])) drawn = YES;
            }
            covered = drawn;
        }
        if (d) { d.covered = covered; d.coveredAt = now; }
        // 0.75 (owner: «в профиле, когда аватарка уходит вниз при свайпе вверх, рамку ещё чуть-чуть видно»):
        // what is drawn at the TOP of the frame — a bar of the screen (the profile's top bar, the
        // comment panel's header) that is not the avatar's list — is remembered; CLDLayoutDeco cuts
        // the frame along its lower edge once the avatar slides under it.
        if (d && !CGRectIsEmpty(d.frame)) {
            CGPoint tp = CGPointMake(CGRectGetMidX(d.frame), CGRectGetMinY(d.frame) + 2);
            UIView *top = CGRectContainsPoint(host.bounds, tp) ? [host hitTest:tp withEvent:nil] : nil;
            if (top && container && ![top isDescendantOfView:container] && ![container isDescendantOfView:top]) {
                UIView *bar = top;
                while (bar.superview && bar.superview != host && ![container isDescendantOfView:bar.superview]) bar = bar.superview;
                if (![pic isDescendantOfView:bar] && bar.bounds.size.width >= pic.bounds.size.width * 2) d.cover = bar;
            }
        }
        if (covered) return 0;
    } else if (d.covered) return 0;
    return a;
}

static void CLDDropDeco(CLDFrameDeco *d) {
    UIView *pic = d.picture;
    if (pic && objc_getAssociatedObject(pic, kDecoKey) == d) objc_setAssociatedObject(pic, kDecoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [d removeFromSuperview];
    [gDecos removeObject:d];
}

// The rays fill the overlay; the avatar itself shows through a hole of ITS shape (the user's own shaped avatar:
// that shape; anyone else: a circle), and with «Вращение формы» the rays turn with it. A story ring stays visible
// through the rays' soft inner edge (they are 90 % opaque).
static void CLDRaysLayout(CLDFrameDeco *d, UIView *pic, CGSize size) {
    CALayer *rays = nil;
    for (CALayer *l in d.layer.sublayers) if ([l.name isEqualToString:@"cld.rays"]) { rays = l; break; }
    if (!rays) return;
    CGRect b = CGRectMake(0, 0, size.width, size.height);
    BOOL shaped = pic.layer.mask != nil && gShape != 0;
    NSInteger sig = ((NSInteger)lround(size.width) << 8) | (shaped ? gShape : 0) | ((gSpin && shaped) ? 64 : 0);
    if ([[rays valueForKey:@"cldSig"] integerValue] == sig && sig) return;
    [rays setValue:@(sig) forKey:@"cldSig"];
    rays.frame = b;
    rays.opacity = 0.9;
    CGFloat k = size.width / kRaysSide, r = kRaysR * k;
    CGRect hole = CGRectMake(size.width / 2 - r, size.height / 2 - r, r * 2, r * 2);
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectInset(b, -2, -2)];
    [p appendPath:shaped ? CLDAvatarPath(hole) : [UIBezierPath bezierPathWithOvalInRect:hole]];
    p.usesEvenOddFillRule = YES;
    CAShapeLayer *m = [rays.mask isKindOfClass:CAShapeLayer.class] ? (CAShapeLayer *)rays.mask : [CAShapeLayer layer];
    m.frame = b;
    m.fillRule = kCAFillRuleEvenOdd;
    m.path = p.CGPath;
    rays.mask = m;
    [CLDShapes spinLayer:rays seconds:gSpinSecs on:gSpin && shaped];
}

static void CLDLayoutDeco(CLDFrameDeco *d) {
    UIView *pic = d.picture, *host = d.superview;
    if (!pic || !host || !pic.window || pic.window != host.window || ![pic isDescendantOfView:host] || !CLDFrameKindValid(d.kind)) { CLDDropDeco(d); return; }
    CGRect pr = CLDPicRect(pic, host);
    // 0.84 (owner's photo 7: a frame across the whole screen): an avatar blown up by a transition
    // (opening a story / the avatar viewer) is no avatar any more — the frame hides until it is back.
    if (pr.size.width > 200 || pr.size.height > 200) {
        if (d.alpha > 0) { [CATransaction begin]; [CATransaction setDisableActions:YES]; d.alpha = 0; [CATransaction commit]; }
        return;
    }
    CGRect f = CLDDecoRectFor(pr, d.kind, kDecoScale);
    CGFloat alpha = CLDDecoAlpha(pic, host, d);
    // 0.75: the bar above (CLDDecoAlpha) hides the frame's top as the avatar slides under it. At rest
    // the frame may reach over the bar (as before); from the moment the avatar's top meets the bar's
    // edge the visible part shrinks continuously, and once the avatar is under it nothing pokes out.
    CGFloat cut = 0;
    UIView *cv = d.cover;
    if (cv && alpha > 0) {
        if (!cv.window || cv.window != host.window || cv.hidden || cv.alpha < 0.05 || ![cv isDescendantOfView:host]) d.cover = nil;
        else {
            CGRect br = [cv convertRect:cv.bounds toView:host];
            if (CGRectGetMaxX(br) > CGRectGetMinX(f) && CGRectGetMinX(br) < CGRectGetMaxX(f) && CGRectGetMinY(br) <= CGRectGetMinY(pr)) {
                CGFloat gap = CGRectGetMinY(pr) - CGRectGetMaxY(br), over = MAX(0, CGRectGetMinY(pr) - CGRectGetMinY(f));
                if (gap < 0) cut = CGRectGetMaxY(br) - MAX(0, over + gap) - CGRectGetMinY(f);
            }
        }
    }
    if (cut >= f.size.height - 1) alpha = 0;
    CGRect cur = d.frame;
    BOOL moved = fabs(cur.origin.x - f.origin.x) > 0.2 || fabs(cur.origin.y - f.origin.y) > 0.2 ||
                 fabs(cur.size.width - f.size.width) > 0.2 || fabs(cur.size.height - f.size.height) > 0.2;
    if (!moved && fabs(d.alpha - alpha) <= 0.01 && !d.layer.mask && cut <= 0.5) return;   // nothing to write this frame
    gDecoMoved = YES;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (moved) d.frame = f;
    if (fabs(d.alpha - alpha) > 0.01) d.alpha = alpha;
    if (cut <= 0.5) {
        if (d.layer.mask) d.layer.mask = nil;
    } else {
        static CGColorRef black;
        if (!black) { CGFloat c[4] = {0, 0, 0, 1}; CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB(); black = CGColorCreate(sp, c); CGColorSpaceRelease(sp); }
        CALayer *m = [d.layer.mask.name isEqualToString:@"cld.barcut"] ? d.layer.mask : [CALayer layer];
        m.name = @"cld.barcut";
        m.backgroundColor = black;
        m.frame = CGRectMake(0, cut, f.size.width, MAX(0, f.size.height - cut));
        d.layer.mask = m;
    }
    if (d.kind == kRaysKind) CLDRaysLayout(d, pic, f.size);
    [CATransaction commit];
}

// 0.73 (owner: «рамки должны быть привязаны к аватаркам, чтобы никогда не отставали — в комментах при
// листании отстают»): the comment list moves its avatars by more than its scroll offset (the panel
// itself slides, cells settle), so a scroll hook alone left them a beat behind. While overlays exist
// a display link (the screen's own rate, up to 120 Hz) puts each one on its avatar every frame; only
// a frame that really changed is written, the occlusion test stays throttled (CLDDecoAlpha).
@interface CLDDecoClock : NSObject
@end
static CADisplayLink *gDecoLink;
static CFTimeInterval gDecoSheetCheckAt, gDecoBusyUntil;
static BOOL gDecoSheetUp;
static void CLDDecoWake(void) {
    gDecoBusyUntil = CACurrentMediaTime() + 0.5;
    if (gDecoLink.paused) gDecoLink.paused = NO;
}
static void CLDDecoSweep(void) {
    for (CLDFrameDeco *d in gDecos.allObjects) { d.coveredAt = 0; CLDLayoutDeco(d); }   // a fresh occlusion answer
    if (!gDecos.count) { [gDecoLink invalidate]; gDecoLink = nil; }
}
@implementation CLDDecoClock
- (void)tick:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gDecoSheetCheckAt > 0.5) {   // 0.68: nothing moves under Files / share (asked twice a second)
        extern BOOL CLDSystemSheetUp(void);
        gDecoSheetCheckAt = now;
        gDecoSheetUp = CLDSystemSheetUp();
    }
    if (gDecoSheetUp) return;
    if (!gDecos.count) { [gDecoLink invalidate]; gDecoLink = nil; return; }
    gDecoMoved = NO;
    for (CLDFrameDeco *d in gDecos.allObjects) CLDLayoutDeco(d);
    if (gDecoMoved) gDecoBusyUntil = now + 0.5;
    else if (now > gDecoBusyUntil) link.paused = YES;   // at rest: no frames until something happens
}
@end
static void CLDDecoClockStart(void) {
    // 0.75: also right before every commit (Core Animation's own observer runs at order 2000000): a
    // list moved by a touch this run-loop pass and its frames go to the screen in the same frame.
    static CFRunLoopObserverRef obs;
    if (!obs) {
        obs = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 1999000,
                                                 ^(__unused CFRunLoopObserverRef o, __unused CFRunLoopActivity a) {
            if (!gDecos.count || gDecoSheetUp) return;
            gDecoMoved = NO;
            @try { for (CLDFrameDeco *d in gDecos.allObjects) CLDLayoutDeco(d); } @catch (__unused NSException *e) {}
            if (gDecoMoved) CLDDecoWake();
        });
        CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
    }
    if (gDecoLink) { CLDDecoWake(); return; }
    gDecoBusyUntil = CACurrentMediaTime() + 0.5;
    static CLDDecoClock *clock;
    if (!clock) clock = [CLDDecoClock new];
    gDecoLink = [CADisplayLink displayLinkWithTarget:clock selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gDecoLink.preferredFrameRateRange = CAFrameRateRangeMake(30, 120, 120);
    [gDecoLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

// Lists between an avatar and its overlay: each knows the overlays to move when it scrolls.
static const void *kScrollDecosKey = &kScrollDecosKey;
static void CLDFollowScrolls(CLDFrameDeco *d, UIView *pic, UIView *host) {
    for (UIView *v = pic.superview; v && v != host; v = v.superview) {
        if (![v isKindOfClass:UIScrollView.class]) continue;
        NSHashTable *t = objc_getAssociatedObject(v, kScrollDecosKey);
        if (!t) { t = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(v, kScrollDecosKey, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        if (![t containsObject:d]) [t addObject:d];
    }
}

static void CLDPlaceDecoKind(UIView *pic, NSInteger kind) {
    if (kind > 100 && kind != kRaysKind) kind = 0;   // badge frames are rings on the picture (CLDSetBadgeRing), never an overlay
    BOOL on = kind > 0;
    if (!NSThread.isMainThread) return;
    CLDFrameDeco *d = objc_getAssociatedObject(pic, kDecoKey);
    CGFloat w = pic.bounds.size.width, h = pic.bounds.size.height;
    // 0.74 (owner: «если закрыть комменты и открыть их заново — пропадают рамки»): the comment panel
    // keeps its cells while closed; they leave the window (the frame is dropped then) and come back
    // without a new layout, so nothing put the frame back. A picture that had one keeps this mark,
    // and coming back into a window (UIImageView didMoveToWindow below) places it again.
    if (!on) objc_setAssociatedObject(pic, kWantDecoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    else if (pic.window) objc_setAssociatedObject(pic, kWantDecoKey, @(kind), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (on && (!CLDFrameKindValid(kind) || w < 22 || w > 260 || fabs(w - h) > 3 || !pic.window)) on = NO;
    UIView *host = on ? CLDDecoHost(pic, kind) : nil;
    if (!host) { if (d) CLDDropDeco(d); return; }
    if (!d) {
        d = [CLDFrameDeco new];
        d.userInteractionEnabled = NO;
        d.layer.contentsGravity = kCAGravityResize;
        d.layer.name = @"cld.frame";
        d.picture = pic;
        objc_setAssociatedObject(pic, kDecoKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gDecos) gDecos = [NSHashTable weakObjectsHashTable];
        [gDecos addObject:d];
    }
    if (d.kind != kind) {
        UIImage *img = CLDFrameImage(kind);
        if (kind == kRaysKind) {   // in a sublayer: it carries the avatar-shaped hole and turns with the shape
            d.layer.contents = nil;
            CALayer *rays = [CALayer layer];
            rays.name = @"cld.rays";
            rays.contents = (__bridge id)img.CGImage;
            rays.contentsScale = img.scale ?: 1;
            rays.contentsGravity = kCAGravityResize;
            for (CALayer *old in [d.layer.sublayers copy]) if ([old.name isEqualToString:@"cld.rays"]) [old removeFromSuperlayer];
            [d.layer addSublayer:rays];
        } else {
            d.layer.contents = (__bridge id)img.CGImage;
            d.layer.contentsScale = img.scale ?: 1;
        }
        d.kind = kind;
    }
    if (d.layer.mask && ![d.layer.mask.name isEqualToString:@"cld.barcut"]) d.layer.mask = nil;   // never an avatar shape on it
    {
        UIView *note = CLDNoteBubbleNear(pic);
        CLDAvatarWeakBox *nb = objc_getAssociatedObject(d, kNoteKey);
        if (!nb) { nb = [CLDAvatarWeakBox new]; objc_setAssociatedObject(d, kNoteKey, nb, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        nb.obj = note;
    }
    if (d.superview != host) [host addSubview:d];
    d.layer.zPosition = 50;   // above everything the screen shows (0.69)
    CLDFollowScrolls(d, pic, host);
    CLDLayoutDeco(d);
    CLDDecoClockStart();
    // Stack views place the block after this layout pass: follow it once more right away.
    __weak CLDFrameDeco *wd = d;
    dispatch_async(dispatch_get_main_queue(), ^{ CLDFrameDeco *s = wd; if (s) CLDLayoutDeco(s); });
}

// Hooks run for shapes OR frames.
static BOOL CLDHooksOn(void) {
    return CLDActive() || gFrame > 0;
}

// Menu preview of a frame (decorative picture only); nil for «no frame».
UIImage *CLDAvatarFramePreview(NSInteger kind) { return CLDFrameImage(kind); }
NSInteger CLDAvatarFrameCount(void) { return CLD_FRAME_COUNT; }

static const void *kTargetKey = &kTargetKey;   // on a hooked view: the picture it shaped last (weak box)
// Any other view under the avatar's host still carrying our outline (see above) loses it.
static void CLDDropStaleBorders(UIView *root, UIView *target, int depth) {
    for (UIView *s in root.subviews) {
        if (s != target && objc_getAssociatedObject(s, kBorderKey)) CLDSetBorder(s, NO);
        if (depth > 0 && s != target) CLDDropStaleBorders(s, target, depth - 1);
    }
}

// 0.84 (owner: «рамки аватаров не ко всему интерфейсу, а серверно, как бейджи / цвет ника: надел рамку —
// её видят все, у тебя и у всех; список рамок обновляется раз в полторы минуты»): each avatar wears the
// frame ITS user chose — yours from your settings at once, everyone else's from the badges server
// (me.json «frame», refreshed every 90 s). A badge frame shows only while its wearer holds the badge.
static __thread __unsafe_unretained id gShapeUID;   // the user of the avatar being shaped (CLDShapeAvatar)

static NSString *CLDUIDString(id u) {
    if ([u isKindOfClass:NSString.class]) return [(NSString *)u length] ? u : nil;
    if ([u respondsToSelector:@selector(stringValue)]) return [u stringValue];
    return nil;
}
static NSString *CLDAvatarFile(UIImageView *iv) {
    if (![iv isKindOfClass:UIImageView.class]) return nil;
    NSURL *url = CLDImageURLOf(iv);   // 2.1.38
    NSString *f = url ? url.path.lastPathComponent : nil;
    NSRange q = [f rangeOfString:@"~"];   // «…~tplv-…»: the same picture at any size
    if (q.location != NSNotFound) f = [f substringToIndex:q.location];
    return f.length > 6 ? f : nil;
}
static NSInteger CLDFrameKindForUID(NSString *uid) {
    return 0;
}

// 0.99 (owner: «рамки за бейджи работают багганно — пусть во всём интерфейсе привязываются к твоей аватарке»).
// Most avatar views are shaped without knowing whose they are and are recognised by their picture file — and the
// logged-in account's own file was only learned once its avatar had been met somewhere WITH a uid, so the frame on
// your avatar came and went. Now the files come straight from the logged-in account (every size TikTok has for it:
// thumb / medium / larger, each URL of each list), refreshed every 10 s and kept across launches.
static NSString *CLDFileOfURL(NSString *u) {
    NSString *f = [NSURL URLWithString:u].path.lastPathComponent;
    NSRange q = [f rangeOfString:@"~"];
    if (q.location != NSNotFound) f = [f substringToIndex:q.location];
    return f.length > 6 ? f : nil;
}
static NSSet<NSString *> *CLDMyAvatarFiles(void) {
    static NSSet *files;
    static CFTimeInterval at;
    CFTimeInterval now = CACurrentMediaTime();
    if (files && now - at < 10) return files;
    at = now;
    NSMutableSet *set = [NSMutableSet set];
    @try {
        id me = [UTAccount.shared currentUserModel];
        for (NSString *k in @[@"avatarThumb", @"avatarMedium", @"avatarLarger", @"avatar168x168", @"avatar300x300"]) {
            id m = [me respondsToSelector:NSSelectorFromString(k)] ? [me valueForKey:k] : nil;
            for (NSString *lk in @[@"originURLList", @"URLList", @"urlList"]) {
                id list = [m respondsToSelector:NSSelectorFromString(lk)] ? [m valueForKey:lk] : nil;
                if (![list isKindOfClass:NSArray.class]) continue;
                for (id u in list) { NSString *f = [u isKindOfClass:NSString.class] ? CLDFileOfURL(u) : nil; if (f) [set addObject:f]; }
            }
        }
    } @catch (__unused NSException *e) {}
    if (set.count) {
        NSArray *sorted = [set.allObjects sortedArrayUsingSelector:@selector(compare:)];
        if (![[CLDSettings.shared objectForKey:@"avatar.myFiles"] isEqual:sorted]) [CLDSettings.shared setObject:sorted forKey:@"avatar.myFiles"];
        files = set;
    } else if (!files) {
        id saved = [CLDSettings.shared objectForKey:@"avatar.myFiles"];   // before TikTok has the account ready
        files = [saved isKindOfClass:NSArray.class] ? [NSSet setWithArray:saved] : [NSSet set];
    }
    return files;
}

// 0.105 (owner: «рамки аватаров всё так же очень баганные и часто не отображаются»). Most avatar views are recognised
// only by their picture FILE, and file → user was learned only in memory, only from an avatar met somewhere WITH its
// uid — after each launch, and for everyone not yet met that way, the frame was simply missing. Now:
//  • the map is kept on disk (Caches, up to 4000 files) — frames are there from the first screen after a launch;
//  • every user model UnityTok sees (UTAccount learnUser:, i.e. feed authors, comments, profiles, lists) teaches the
//    files of all its avatar sizes at once;
//  • when a newly learned user wears a frame, the visible avatars look again (no need to scroll away and back).
static NSMutableDictionary<NSString *, NSString *> *gFileUIDStore;
static BOOL gFileUIDDirty;
static NSString *CLDFileUIDPath(void) {
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return [dir stringByAppendingPathComponent:@"UnityTok-avatar-uids-3.plist"];   // 2.1.54: fresh again, without pairs taken from reused rows
}
static void CLDFileUIDLoad(void) {
    if (gFileUIDStore) return;
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:CLDFileUIDPath()];
    gFileUIDStore = [d isKindOfClass:NSDictionary.class] ? [d mutableCopy] : [NSMutableDictionary dictionary];
}
static void CLDFileUIDSaveSoon(void) {
    if (gFileUIDDirty) return;
    gFileUIDDirty = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gFileUIDDirty = NO;
        if (gFileUIDStore.count > 4000) {   // keep the newest half (insertion order is not kept: drop at random)
            NSArray *keys = gFileUIDStore.allKeys;
            for (NSUInteger i = 0; i < keys.count / 2; i++) [gFileUIDStore removeObjectForKey:keys[i]];
        }
        NSDictionary *copy = [gFileUIDStore copy];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ [copy writeToFile:CLDFileUIDPath() atomically:YES]; });
    });
}
// 2.1.48 (owner: «у рандом людей, у которых мода даже нет, есть рамка ангельское свечение»; «иногда даже у групп рамка
// есть»): every account without its own photo shows the same default picture file, and a group shows a member's picture.
// One file seen on two different accounts was handed to whoever was learned last, so the last frame wearer with the
// default picture lent the frame to everyone with it. Such a file is now marked shared ("*") and names nobody.
static NSString * const kSharedFile = @"*";
static NSString *CLDFileUIDGet(NSString *file) {
    if (!file || !NSThread.isMainThread) return nil;
    if ([file hasPrefix:@"1594805258216454"]) return nil;   // 2.1.65: TikTok's picture for «no photo» — shared by everybody
    CLDFileUIDLoad();
    NSString *uid = gFileUIDStore[file];
    return [uid isEqualToString:kSharedFile] ? nil : uid;
}
// YES when this file was new.
static BOOL CLDFileUIDSet(NSString *file, NSString *uid) {
    if (!file || !uid.length || !NSThread.isMainThread) return NO;
    CLDFileUIDLoad();
    NSString *had = gFileUIDStore[file];
    if ([had isEqualToString:uid] || [had isEqualToString:kSharedFile]) return NO;
    gFileUIDStore[file] = had ? kSharedFile : uid;
    CLDFileUIDSaveSoon();
    return !had;
}
static void CLDRelayout(UIView *v);
static void CLDRelayoutAllSoon(void) {
    static BOOL queued;
    if (queued) return;
    queued = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        queued = NO;
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
            if (![sc isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *w in ((UIWindowScene *)sc).windows) CLDRelayout(w);
        }
    });
}
// UTAccount -learnUser: hands over every user model it sees.
void CLDAvatarLearnUser(id user, NSString *uid) {
    if (!user || !uid.length || !NSThread.isMainThread) return;
    BOOL learned = NO;
    @try {
        for (NSString *k in @[@"avatarThumb", @"avatarMedium", @"avatarLarger", @"avatar168x168", @"avatar300x300"]) {
            id m = [user respondsToSelector:NSSelectorFromString(k)] ? [user valueForKey:k] : nil;
            for (NSString *lk in @[@"originURLList", @"URLList", @"urlList"]) {
                id list = [m respondsToSelector:NSSelectorFromString(lk)] ? [m valueForKey:lk] : nil;
                if (![list isKindOfClass:NSArray.class]) continue;
                for (id u in list) { NSString *f = [u isKindOfClass:NSString.class] ? CLDFileOfURL(u) : nil; if (f && CLDFileUIDSet(f, uid)) learned = YES; }
            }
        }
    } @catch (__unused NSException *e) {}
    if (learned && (gFrame > 0 || gSocialFrames) && CLDFrameKindForUID(uid) > 0) CLDRelayoutAllSoon();
}

// 2.1.65: the image loader (BDWebImage) is handed an avatar's address: whose picture it is is decided now, for this view.
// A picture that names nobody takes a frame off at once (before the new picture has even arrived); one that names a
// frame's wearer asks for the frame on the next layout. Main thread only (the loader is called from the UI).
static const void *kLoadUIDKey = &kLoadUIDKey;   // on an image view: the uid its last load named, @"" = nobody
static void CLDAngelSet(UIView *pic, BOOL on);
static void CLDEarsOff(UIView *pic);
static void CLDFrameAtLoad(UIImageView *iv, NSURL *url, NSArray *alts) {
    if (!NSThread.isMainThread || ![iv isKindOfClass:UIImageView.class]) return;
    NSMutableArray *all = [NSMutableArray array];
    if ([url isKindOfClass:NSURL.class]) [all addObject:url];
    if ([alts isKindOfClass:NSArray.class]) [all addObjectsFromArray:alts];
    BOOL known = NO;
    NSString *uid = nil;
    for (id u in all) {
        NSString *s = [u isKindOfClass:NSURL.class] ? [(NSURL *)u absoluteString] : [u isKindOfClass:NSString.class] ? u : nil;
        NSString *f = s ? CLDFileOfURL(s) : nil;
        if (!f) continue;
        known = YES;
        uid = CLDFileUIDGet(f);
        if (!uid && [CLDMyAvatarFiles() containsObject:f]) uid = UTAccount.shared.currentUID;
        if (uid) break;
    }
    if (!known) return;
    NSString *was = objc_getAssociatedObject(iv, kLoadUIDKey);
    objc_setAssociatedObject(iv, kLoadUIDKey, uid ?: @"", OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (!uid || CLDFrameKindForUID(uid) == 0) {
        CLDAngelSet(iv, NO);
        CLDEarsOff(iv);
    } else if (![was isEqualToString:uid]) [iv.superview setNeedsLayout];
}

#pragma mark - «Ангельское свечение» (2.1.6)

// 2.1.6 (owner: «РАМКА ЛУЧЕЙ НЕ ОТОБРАЖАЕТСЯ», «переименуй рамку лучи в ангельское свечение», «рамка крутилась вместе
// с формой», «кольцо историй просто поверх рамки с небольшой прозрачностью», «везде отображается корректно»; photo 8).
// The rays were an overlay above the whole screen that had to chase its avatar and pass occlusion tests, and the
// avatar code only ever placed frames numbered up to 100 (this one is 200), so it was never shown at all. The glow is
// now a layer of the avatar's own block, BEHIND the picture and its story ring: it scrolls, fades and is covered
// exactly with them, and a story ring stays on top of it. A bright rim hugs the avatar's own shape; the rim, the rays
// and the sparks turn with the shape when it spins (one clock for all, CLDShapes).
static const void *kAngelKey = &kAngelKey;      // on the picture: its glow (CALayer)
static const CGFloat kAngelSpan = 1.5;          // the glow's side, in avatar diameters (2.1.48, owner: «сделай его поменьше»: was 1.9)
static NSHashTable<UIView *> *gAngelPics;       // pictures wearing the glow (weak)
static CADisplayLink *gAngelLink;

// Haze, ~36 rays of uneven length and a few sparks around a clear middle; drawn once, 3× for any avatar size.
static UIImage *CLDAngelImage(void) {
    static UIImage *img;
    if (img) return img;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    fmt.scale = 3;
    const CGFloat S = 300, R = S / (2 * kAngelSpan), c = S / 2;
    img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef cx = rc.CGContext;
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGFloat gl[] = { 0, 1 };
        CGFloat haze[] = { 1.0, 0.90, 0.62, 0.70,   1.0, 0.80, 0.42, 0.0 };
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, haze, gl, 2);
        CGContextDrawRadialGradient(cx, g, CGPointMake(c, c), R * 0.9, CGPointMake(c, c), R * 1.6, 0);
        CGGradientRelease(g);
        __block uint32_t seed = 0xA11E1C05;
        CGFloat (^rnd)(void) = ^CGFloat { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / (CGFloat)(1 << 24); };
        CGContextSaveGState(cx);
        CGContextSetShadowWithColor(cx, CGSizeZero, 5, [UIColor colorWithRed:1 green:0.86 blue:0.5 alpha:0.9].CGColor);
        const int n = 36;
        for (int i = 0; i < n; i++) {
            CGFloat a = (CGFloat)i / n * 2 * M_PI + rnd() * 0.07;
            CGFloat len = R * (1.32 + rnd() * 0.5), w = 0.04 + rnd() * 0.035;
            CGPoint p0 = CGPointMake(c + cos(a - w) * R * 0.96, c + sin(a - w) * R * 0.96);
            CGPoint p1 = CGPointMake(c + cos(a + w) * R * 0.96, c + sin(a + w) * R * 0.96);
            CGPoint tip = CGPointMake(c + cos(a) * len, c + sin(a) * len);
            CGContextBeginPath(cx);
            CGContextMoveToPoint(cx, p0.x, p0.y);
            CGContextAddLineToPoint(cx, tip.x, tip.y);
            CGContextAddLineToPoint(cx, p1.x, p1.y);
            CGContextClosePath(cx);
            CGContextSaveGState(cx);
            CGContextClip(cx);
            CGFloat rcol[] = { 1.0, 0.98, 0.9, 0.95,   1.0, 0.82, 0.4, 0.0 };
            CGGradientRef rg = CGGradientCreateWithColorComponents(sp, rcol, gl, 2);
            CGContextDrawLinearGradient(cx, rg, CGPointMake(c + cos(a) * R, c + sin(a) * R), tip, 0);
            CGGradientRelease(rg);
            CGContextRestoreGState(cx);
        }
        CGContextRestoreGState(cx);
        for (int i = 0; i < 18; i++) {
            CGFloat a = rnd() * 2 * M_PI, d = R * (1.3 + rnd() * 0.55), rr = 0.9 + rnd() * 1.5;
            CGContextSetFillColorWithColor(cx, [UIColor colorWithRed:1 green:0.92 blue:0.65 alpha:0.55 + rnd() * 0.45].CGColor);
            CGContextFillEllipseInRect(cx, CGRectMake(c + cos(a) * d - rr, c + sin(a) * d - rr, rr * 2, rr * 2));
        }
        CGColorSpaceRelease(sp);
    }];
    return img;
}

// The picture's own shape: our mask on it or on a same-size wrapper (a shaped avatar), a circle otherwise.
static BOOL CLDPicShaped(UIView *pic) {
    CGSize s = pic.bounds.size;
    UIView *v = pic;
    for (int i = 0; v && i < 4; i++, v = v.superview) {
        if (fabs(v.bounds.size.width - s.width) > 1.5 || fabs(v.bounds.size.height - s.height) > 1.5) break;
        if (objc_getAssociatedObject(v, kMaskKey)) return gShape != 0;
    }
    return NO;
}

// Where the glow lives: the first ancestor clearly bigger than the picture (outside every same-size wrapper and its
// shape mask), preferring one that does not clip; `block` is the child of it that holds the picture.
// 2.1.45 (owner's photo of the inbox's story row: «рамки обрезаются, сделай, чтобы они просто налезали друг на друга»):
// a list's cell (and its content) clipped the rays at its own edges, where the next cell begins. Such a cell is no longer a
// limit for the glow: it stops clipping, and the glows of neighbours simply lie over each other.
static BOOL CLDIsListCell(UIView *v) {
    if ([v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UITableViewCell.class]) return YES;
    UIView *up = v.superview;
    return ([up isKindOfClass:UICollectionViewCell.class] && ((UICollectionViewCell *)up).contentView == v)
        || ([up isKindOfClass:UITableViewCell.class] && ((UITableViewCell *)up).contentView == v);
}
static UIView *CLDAngelHost(UIView *pic, UIView **blockOut) {
    CGFloat D = pic.bounds.size.width;
    UIView *block = pic, *host = pic.superview, *firstBig = nil, *firstBlock = nil;
    for (int i = 0; host && i < 7; i++, block = host, host = host.superview) {
        if ([host isKindOfClass:UIWindow.class]) break;
        BOOL big = host.bounds.size.width >= D * 1.08 && host.bounds.size.height >= D * 1.08;
        if (!big) continue;
        if (CLDClips(host) && !host.layer.mask && CLDIsListCell(host) && host.bounds.size.width < D * 3) {
            CLDSetUnclip(host, YES);   // a cell of a row of avatars: the rays may leave it
            continue;
        }
        if (!firstBig) { firstBig = host; firstBlock = block; }
        if (!CLDClips(host) || [host isKindOfClass:UIScrollView.class]) { *blockOut = block; return host; }
        if (host.bounds.size.width > D * 4) break;   // past the avatar's block: a clipping card / cell is the limit
    }
    *blockOut = firstBlock;
    return firstBig;
}

// Visible as much as the picture is (TikTok hides / fades the picture itself while it loads or opens a viewer).
static CGFloat CLDAngelAlpha(UIView *pic, UIView *host) {
    CGFloat a = 1;
    for (UIView *v = pic; v && v != host; v = v.superview) {
        if (v.hidden) return 0;
        a *= v.alpha;
    }
    return a;
}

static void CLDAngelFollow(UIView *pic);
static void CLDEarsFollow(UIView *pic);
static const void *kEnlargeKey = &kEnlargeKey;   // 2.1.48: a picture in TikTok's avatar viewer: its frame shows, big as it is
static void CLDAngelEnsureClock(void);
static BOOL gAngelMoved;
static CFTimeInterval gAngelBusyUntil;
@interface CLDAngelClock : NSObject
@end
@implementation CLDAngelClock
- (void)tick:(CADisplayLink *)l {
    NSArray *pics = gAngelPics.allObjects;
    if (!pics.count) { [gAngelLink invalidate]; gAngelLink = nil; return; }
    gAngelMoved = NO;
    for (UIView *p in pics) CLDAngelFollow(p);
    // 2.1.47: asleep once no glow has moved for half a second (the run-loop observer wakes it), like the frames
    CFTimeInterval now = CACurrentMediaTime();
    if (gAngelMoved) gAngelBusyUntil = now + 0.5;
    else if (now > gAngelBusyUntil) l.paused = YES;
}
@end
static void CLDAngelWake(void) {
    gAngelBusyUntil = CACurrentMediaTime() + 0.5;
    if (gAngelLink.paused) gAngelLink.paused = NO;
}

static void CLDAngelOff(UIView *pic) {
    CALayer *g = objc_getAssociatedObject(pic, kAngelKey);
    if (!g) return;
    [g removeFromSuperlayer];
    objc_setAssociatedObject(pic, kAngelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gAngelPics removeObject:pic];
}

// Puts the glow under the picture's block, on its centre, sized to it; a story ring drawn beside the picture (a
// sibling around the same centre) stays above it.
static void CLDAngelFollow(UIView *pic) {
    CLDEarsFollow(pic);
    CALayer *g = objc_getAssociatedObject(pic, kAngelKey);
    if (!g) return;
    if (!pic.window) { if (g.opacity != 0) { [CATransaction begin]; [CATransaction setDisableActions:YES]; g.opacity = 0; [CATransaction commit]; } return; }
    UIView *block = nil, *host = CLDAngelHost(pic, &block);
    if (!host || !block) { CLDAngelOff(pic); return; }
    CGFloat D = pic.bounds.size.width;
    CGPoint c = [pic convertPoint:CGPointMake(CGRectGetMidX(pic.bounds), CGRectGetMidY(pic.bounds)) toView:host];
    CGRect onScreen = [pic convertRect:pic.bounds toView:nil];
    BOOL viewer = objc_getAssociatedObject(pic, kEnlargeKey) != nil;
    CGFloat alpha = onScreen.size.width > 200 && !viewer ? 0 : (viewer ? 1 : CLDAngelAlpha(pic, host));   // a picture blown up by a viewer: no glow
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (g.superlayer != host.layer || ![[g valueForKey:@"cldBlock"] isEqual:[NSValue valueWithNonretainedObject:block]]) {
        CALayer *below = block.layer;
        for (UIView *s in host.subviews) {
            if (s == block) break;
            CGRect f = s.frame;
            if (!s.hidden && fabs(CGRectGetMidX(f) - c.x) < 3 && fabs(CGRectGetMidY(f) - c.y) < 3 && f.size.width > D * 0.9 && f.size.width < D * 1.7) { below = s.layer; break; }
        }
        [g removeFromSuperlayer];
        [host.layer insertSublayer:g below:below];
        [g setValue:[NSValue valueWithNonretainedObject:block] forKey:@"cldBlock"];
    }
    // 2.1.66 (owner's photo: a dark square over the glow, round the shaped avatar): the glow lies under the avatar's block;
    // a box in that block painted with a fill of its own (TikTok's dark placeholder), square and not much bigger than the
    // picture, covered the glow as a square. Such fills are taken off (kept, and given back when the glow goes).
    for (UIView *v = pic.superview; v && v != host; v = v.superview) {
        CGSize vs = v.bounds.size;
        if (vs.width > D * 1.7 || vs.height > D * 1.7 || objc_getAssociatedObject(v, kMaskKey)) continue;
        CGColorRef bg = v.layer.backgroundColor;
        if (!bg || CGColorGetAlpha(bg) < 0.3 || objc_getAssociatedObject(v, kClipFillKey)) continue;
        objc_setAssociatedObject(v, kClipFillKey, (__bridge id)bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.layer.backgroundColor = NULL;
    }
    if (fabs(g.position.x - c.x) > 0.1 || fabs(g.position.y - c.y) > 0.1) { g.position = c; gAngelMoved = YES; }
    if (fabs(g.opacity - alpha) > 0.01) { g.opacity = alpha; gAngelMoved = YES; }
    for (UIView *v = pic; v && v != host; v = v.superview) if (v.layer.animationKeys.count) { gAngelMoved = YES; break; }
    BOOL shaped = CLDPicShaped(pic), spin = shaped && gSpin && gEnabled;
    NSInteger sig = ((NSInteger)lround(D * 4) << 8) | (shaped ? gShape : 0) | (spin ? 64 : 0);
    if ([[g valueForKey:@"cldSig"] integerValue] != sig) {
        [g setValue:@(sig) forKey:@"cldSig"];
        CGFloat S = D * kAngelSpan;
        g.bounds = CGRectMake(0, 0, S, S);
        CALayer *rays = g.sublayers.count > 0 ? g.sublayers[0] : nil;
        CAShapeLayer *rim = g.sublayers.count > 1 ? (CAShapeLayer *)g.sublayers[1] : nil;
        rays.frame = g.bounds;
        rim.frame = CGRectMake((S - D) / 2, (S - D) / 2, D, D);
        // A hair larger than the picture: a thin bright line shows around its shape, the glow spills from it.
        CGRect pr = CGRectInset(rim.bounds, -D * 0.018, -D * 0.018);
        rim.path = (shaped ? CLDAvatarPath(pr) : [UIBezierPath bezierPathWithOvalInRect:pr]).CGPath;
        rim.shadowRadius = MAX(3, D * 0.075);
        rim.shadowPath = rim.path;
        [CLDShapes spinLayer:rays seconds:gSpinSecs on:spin];
        [CLDShapes spinLayer:rim seconds:gSpinSecs on:spin];
    }
    [CATransaction commit];
}

static void CLDAngelSet(UIView *pic, BOOL on) {
    CALayer *g = objc_getAssociatedObject(pic, kAngelKey);
    if (!on || pic.bounds.size.width < 18 || fabs(pic.bounds.size.width - pic.bounds.size.height) > 3) { CLDAngelOff(pic); return; }
    if (!g) {
        g = [CALayer layer];
        g.name = @"cld.angel";
        CALayer *rays = [CALayer layer];
        UIImage *img = CLDAngelImage();
        rays.contents = (__bridge id)img.CGImage;
        rays.contentsScale = img.scale;
        rays.contentsGravity = kCAGravityResize;
        // It breathes: the light swells and settles every few seconds.
        CABasicAnimation *b = [CABasicAnimation animationWithKeyPath:@"opacity"];
        b.fromValue = @0.78;
        b.toValue = @1.0;
        b.duration = 2.6;
        b.autoreverses = YES;
        b.repeatCount = HUGE_VALF;
        b.removedOnCompletion = NO;
        b.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        CLDCapRate(b, 30);
        [rays addAnimation:b forKey:@"cld.breathe"];
        [g addSublayer:rays];
        CAShapeLayer *rim = [CAShapeLayer layer];
        rim.fillColor = [UIColor colorWithRed:1 green:0.97 blue:0.88 alpha:1].CGColor;
        rim.shadowColor = [UIColor colorWithRed:1 green:0.86 blue:0.52 alpha:1].CGColor;
        rim.shadowOpacity = 1;
        rim.shadowOffset = CGSizeZero;
        [g addSublayer:rim];
        objc_setAssociatedObject(pic, kAngelKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gAngelPics) gAngelPics = [NSHashTable weakObjectsHashTable];
        [gAngelPics addObject:pic];
    }
    CLDAngelFollow(pic);
    CLDAngelEnsureClock();
}

static void CLDAngelEnsureClock(void) {
    // The avatar's block can move without the picture's own layout (a header that slides, a ring that appears):
    // while glows exist, each is put back on its picture every frame (a position write only when it moved).
    if (gAngelLink) CLDAngelWake();
    if (!gAngelLink) {
        static CLDAngelClock *clock;
        if (!clock) clock = [CLDAngelClock new];
        static CFRunLoopObserverRef obs;
        if (!obs) {
            obs = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 1999100,
                                                     ^(__unused CFRunLoopObserverRef o, __unused CFRunLoopActivity a) {
                if (!gAngelLink || !gAngelLink.paused) return;
                gAngelMoved = NO;
                @try { for (UIView *p in gAngelPics.allObjects) CLDAngelFollow(p); } @catch (__unused NSException *e) {}
                if (gAngelMoved) CLDAngelWake();
            });
            CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
        }
        gAngelBusyUntil = CACurrentMediaTime() + 0.5;
        gAngelLink = [CADisplayLink displayLinkWithTarget:clock selector:@selector(tick:)];
        if (@available(iOS 15.0, *)) gAngelLink.preferredFrameRateRange = CAFrameRateRangeMake(30, 120, 120);
        [gAngelLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}

// 2.1.48: «Кошачьи ушки» (photos 13/14): a picture over the avatar, 1.2 × its size, centred, above the picture and its
// ring. It does not turn with a spinning shape (owner: «под форму аватара она не крутится, но подстраивается»).
static const void *kEarsKey = &kEarsKey;
static const NSInteger kEarsKind = 201, kEars2Kind = 202, kTilkayoKind = 203, kLaceKind = 204;
// 2.1.52 (owner: «рамка «тилькайо-коната»: зверёк сверху аватарки, прыгает как мультяшная ходьба, при кручении формы аватара
// крутится вместе с ней», photo 11 / IMG_7067): the creature sits on the avatar's top edge and walks there and back in little
// hops, turning round at each end; its holder layer turns with the avatar's spinning shape.
// 2.1.54 (owner: «у рамки тилькайо убери переход с зада на перед, просто прыгает по кругу»): no walk back and forth and no
// turning round any more. The whole frame layer turns slowly (one round in 9 s), so the walker, standing on the avatar's
// top edge with its feet towards the middle, hops all the way round; it squashes on each landing.
static void CLDTilkayoAnimate(CALayer *walker, CGFloat D) {
    if (!walker || D <= 0) return;
    [walker removeAllAnimations];
    CGFloat y = walker.position.y;
    CAKeyframeAnimation *hop = [CAKeyframeAnimation animationWithKeyPath:@"position.y"];
    hop.values = @[@(y), @(y - D * 0.08), @(y)];
    hop.keyTimes = @[@0, @0.45, @1];
    hop.timingFunctions = @[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut], [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn]];
    hop.duration = 0.5;
    hop.repeatCount = HUGE_VALF;
    hop.removedOnCompletion = NO;
    CAKeyframeAnimation *squash = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale.y"];
    squash.values = @[@0.9, @1.06, @0.9];
    squash.keyTimes = @[@0, @0.45, @1];
    squash.duration = 0.5;
    squash.repeatCount = HUGE_VALF;
    squash.removedOnCompletion = NO;
    for (CAAnimation *a in @[hop, squash]) CLDCapRate(a, 60);
    [walker addAnimation:hop forKey:@"cld.hop"];
    [walker addAnimation:squash forKey:@"cld.squash"];
}
static void CLDTilkayoOrbit(CALayer *e, BOOL on) {
    if (!on) { [e removeAnimationForKey:@"cld.orbit"]; return; }
    if ([e animationForKey:@"cld.orbit"]) return;
    CABasicAnimation *r = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    r.fromValue = @0;
    r.toValue = @(2 * M_PI);
    r.duration = 9;
    r.repeatCount = HUGE_VALF;
    r.removedOnCompletion = NO;
    CLDCapRate(r, 60);
    [e addAnimation:r forKey:@"cld.orbit"];
}
static UIImage *CLDEarsImage(NSInteger kind) {
    static NSMutableDictionary<NSNumber *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    UIImage *hit = cache[@(kind)];
    if (hit) return hit;
    NSString *path = [NSBundle.mainBundle pathForResource:kind == kTilkayoKind ? @"cld_frame_tilkayo" : kind == kEars2Kind ? @"cld_frame_catears2" : @"cld_frame_catears" ofType:@"png"];
    UIImage *img = path ? [UIImage imageWithContentsOfFile:path] : nil;
    if (img) cache[@(kind)] = img;
    return img;
}
// 2.1.61 «Кружево» (owner: «рамка аватара «кружево», пусть подстраивается под форму аватара»):
// a band of lace laid along the avatar's own outline — circle, squircle, spark, hexagon, rounded square —
// and turning with a spinning shape. The lace is a strip (cld_frame_lace_strip.png: the owner's ring unrolled, scallops
// on top), stamped slice by slice along the outline, each slice turned to the outline's direction, its inner edge on the
// outline. One picture per shape and theme (drawn once at 120 pt, then only scaled); white lace on a dark screen, black
// on a light one.
static const CGFloat kLaceBand = 0.15;   // the band's width, × the avatar's size
static const CGFloat kLaceSpan = 1 + 2 * (kLaceBand + 0.02);   // the layer's side, × the avatar's size
typedef struct { CGPoint *p; NSUInteger n, cap; CGPoint cur, start; } CLDLacePts;
static void CLDLaceAdd(CLDLacePts *b, CGPoint q) {
    if (b->n == b->cap) { b->cap = b->cap ? b->cap * 2 : 256; b->p = realloc(b->p, b->cap * sizeof(CGPoint)); }
    b->p[b->n++] = q;
}
static void CLDLaceFlatten(void *info, const CGPathElement *el) {
    CLDLacePts *b = info;
    CGPoint c = b->cur;
    switch (el->type) {
        case kCGPathElementMoveToPoint: if (b->n) return; b->start = b->cur = el->points[0]; CLDLaceAdd(b, b->cur); break;   // the first contour only
        case kCGPathElementAddLineToPoint: b->cur = el->points[0]; CLDLaceAdd(b, b->cur); break;
        case kCGPathElementAddQuadCurveToPoint:
            for (int i = 1; i <= 12; i++) {
                CGFloat t = i / 12.0, u = 1 - t;
                CLDLaceAdd(b, CGPointMake(u * u * c.x + 2 * u * t * el->points[0].x + t * t * el->points[1].x,
                                          u * u * c.y + 2 * u * t * el->points[0].y + t * t * el->points[1].y));
            }
            b->cur = el->points[1];
            break;
        case kCGPathElementAddCurveToPoint:
            for (int i = 1; i <= 16; i++) {
                CGFloat t = i / 16.0, u = 1 - t;
                CLDLaceAdd(b, CGPointMake(u * u * u * c.x + 3 * u * u * t * el->points[0].x + 3 * u * t * t * el->points[1].x + t * t * t * el->points[2].x,
                                          u * u * u * c.y + 3 * u * u * t * el->points[0].y + 3 * u * t * t * el->points[1].y + t * t * t * el->points[2].y));
            }
            b->cur = el->points[2];
            break;
        case kCGPathElementCloseSubpath: CLDLaceAdd(b, b->start); b->cur = b->start; break;
    }
}
static UIImage *CLDLaceImage(NSInteger shape, BOOL spin, BOOL dark) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSString *key = [NSString stringWithFormat:@"%ld/%d/%d", (long)shape, spin, dark];
    if (cache[key]) return cache[key];
    static UIImage *strip;
    if (!strip) {
        NSString *path = [NSBundle.mainBundle pathForResource:@"cld_frame_lace_strip" ofType:@"png"];
        strip = path ? [UIImage imageWithContentsOfFile:path] : nil;
    }
    if (!strip.CGImage) return nil;
    const CGFloat D = 120, side = D * kLaceSpan, band = D * kLaceBand, o = (side - D) / 2;
    CGRect pr = CGRectInset(CGRectMake(o, o, D, D), -D * 0.01, -D * 0.01);   // just outside the picture
    UIBezierPath *outline = shape == 0 ? [UIBezierPath bezierPathWithOvalInRect:pr]
                          : spin ? [CLDShapes spinPathForShape:shape inRect:pr] : [CLDShapes avatarPathForShape:shape inRect:pr];
    CLDLacePts b = {0};
    CGPathApply(outline.CGPath, &b, CLDLaceFlatten);
    if (b.n < 8) { free(b.p); return nil; }
    double area = 0, L = 0;
    double *acc = malloc(b.n * sizeof(double));
    acc[0] = 0;
    for (NSUInteger i = 1; i < b.n; i++) {
        area += b.p[i - 1].x * b.p[i].y - b.p[i].x * b.p[i - 1].y;
        L += hypot(b.p[i].x - b.p[i - 1].x, b.p[i].y - b.p[i - 1].y);
        acc[i] = L;
    }
    CGImageRef sc = strip.CGImage;
    size_t SW = CGImageGetWidth(sc), SH = CGImageGetHeight(sc);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.scale = 3;
    fmt.opaque = NO;
    UIImage *out = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *r) {
        CGContextRef cx = r.CGContext;
        const double ds = 0.5;   // pt along the outline per slice
        NSUInteger seg = 1;
        for (double s = 0; s < L; s += ds) {
            while (seg < b.n - 1 && acc[seg] < s) seg++;
            double l0 = acc[seg - 1], l1 = acc[seg], f = l1 > l0 ? (s - l0) / (l1 - l0) : 0;
            CGPoint a = b.p[seg - 1], c = b.p[seg];
            CGPoint q = CGPointMake(a.x + (c.x - a.x) * f, a.y + (c.y - a.y) * f);
            double ang = atan2(c.y - a.y, c.x - a.x);
            size_t x0 = (size_t)floor(s / L * SW), x1 = MIN(SW, (size_t)ceil((s + ds) / L * SW) + 1);
            if (x1 <= x0) continue;
            CGImageRef col = CGImageCreateWithImageInRect(sc, CGRectMake(x0, 0, x1 - x0, SH));
            if (!col) continue;
            CGContextSaveGState(cx);
            CGContextTranslateCTM(cx, q.x, q.y);
            CGContextRotateCTM(cx, ang);
            if (area < 0) CGContextScaleCTM(cx, 1, -1);   // the outline runs the other way round: outwards is local +y
            [[UIImage imageWithCGImage:col scale:1 orientation:UIImageOrientationUp] drawInRect:CGRectMake(-ds * 0.8, -band, ds * 1.6, band)];
            CGContextRestoreGState(cx);
            CGImageRelease(col);
        }
        CGContextSetBlendMode(cx, kCGBlendModeSourceIn);
        [(dark ? [UIColor colorWithWhite:0.96 alpha:1] : [UIColor colorWithWhite:0.08 alpha:1]) setFill];
        CGContextFillRect(cx, CGRectMake(0, 0, side, side));
    }];
    free(acc);
    free(b.p);
    if (out) cache[key] = out;
    return out;
}
// 2.1.62 (owner: «новые рамки не отображаются в предпросмотре», «подгони все рамки под форму аватарки»): the menu's avatar
// preview shows the frame worn, whatever it is, in the avatar's shape: the picture and its side in avatar diameters.
UIImage *CLDFramePreviewImage(NSString *fid, NSInteger shape, BOOL spin, BOOL dark, CGFloat *span) {
    if (span) *span = 1;
    if (!fid.length || [fid isEqualToString:@"none"]) return nil;
    if ([fid isEqualToString:@"rays"]) { if (span) *span = 2; return CLDAvatarFramePreview(200); }
    if ([fid isEqualToString:@"lace"]) { if (span) *span = kLaceSpan; return CLDLaceImage(shape, spin, dark); }
    NSInteger kind = [fid isEqualToString:@"catears"] ? kEarsKind : [fid isEqualToString:@"catears2"] ? kEars2Kind : [fid isEqualToString:@"tilkayo"] ? kTilkayoKind : 0;
    UIImage *img = kind ? CLDEarsImage(kind) : nil;
    if (!img) return nil;
    if (kind != kTilkayoKind) { if (span) *span = 1.2; return img; }
    // the walker stands on the avatar's top edge: drawn into a square 1.6 diameters wide
    const CGFloat D = 100, side = D * 1.6;
    CGFloat h = D * 0.62 * 0.97, w = h / 0.97;
    if (span) *span = 1.6;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        [img drawInRect:CGRectMake((side - w) / 2, (side - D) / 2 + D * 0.16 - h, w, h)];
    }];
}
UIImage *CLDFramePictureFor(NSString *fid) {   // menu / profile capsule previews
    if ([fid isEqualToString:@"catears"]) return CLDEarsImage(kEarsKind);
    if ([fid isEqualToString:@"catears2"]) return CLDEarsImage(kEars2Kind);
    if ([fid isEqualToString:@"tilkayo"]) return CLDEarsImage(kTilkayoKind);
    if ([fid isEqualToString:@"lace"]) return CLDLaceImage(0, NO, UIScreen.mainScreen.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    return nil;
}
static void CLDEarsOff(UIView *pic) {
    CALayer *e = objc_getAssociatedObject(pic, kEarsKey);
    if (!e) return;
    [e removeFromSuperlayer];
    objc_setAssociatedObject(pic, kEarsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!objc_getAssociatedObject(pic, kAngelKey)) [gAngelPics removeObject:pic];
}
static void CLDEarsSet(UIView *pic, NSInteger kind) {
    BOOL on = (kind == kEarsKind || kind == kEars2Kind || kind == kTilkayoKind || kind == kLaceKind) && pic.bounds.size.width >= 18 && fabs(pic.bounds.size.width - pic.bounds.size.height) <= 3;
    BOOL laceSpin = NO;
    UIImage *img = !on ? nil : kind != kLaceKind ? CLDEarsImage(kind)
                 : CLDLaceImage(CLDPicShaped(pic) ? gShape : 0, (laceSpin = CLDPicShaped(pic) && gSpin && gEnabled),
                                pic.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    if (!img) { CLDEarsOff(pic); return; }
    CALayer *e = objc_getAssociatedObject(pic, kEarsKey);
    if (!e) {
        e = [CALayer layer];
        e.name = @"cld.ears";
        e.contentsGravity = kCAGravityResizeAspect;
        objc_setAssociatedObject(pic, kEarsKey, e, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gAngelPics) gAngelPics = [NSHashTable weakObjectsHashTable];
        [gAngelPics addObject:pic];
    }
    if (kind == kTilkayoKind) {
        e.contents = nil;
        CALayer *walker = e.sublayers.firstObject;
        if (!walker) { walker = [CALayer layer]; walker.contentsGravity = kCAGravityResizeAspect; [e addSublayer:walker]; }
        if (walker.contents != (__bridge id)img.CGImage) { walker.contents = (__bridge id)img.CGImage; walker.contentsScale = img.scale; [e setValue:@0 forKey:@"cldD"]; }
    } else {
        [e.sublayers.firstObject removeFromSuperlayer];
        if (e.contents != (__bridge id)img.CGImage) { e.contents = (__bridge id)img.CGImage; e.contentsScale = img.scale; }
    }
    [e setValue:@(kind) forKey:@"cldKind"];
    if (kind == kLaceKind) [e setValue:@(laceSpin) forKey:@"cldLaceSpin"];
    CLDAngelFollow(pic);
    CLDAngelEnsureClock();
}
static void CLDEarsFollow(UIView *pic) {
    CALayer *e = objc_getAssociatedObject(pic, kEarsKey);
    if (!e) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!pic.window) { e.opacity = 0; [CATransaction commit]; return; }
    UIView *block = nil, *host = CLDAngelHost(pic, &block);
    // 2.1.64 (owner's photo: in the inbox's row of stories the walker was cut where the next story begins): in a narrow cell
    // of a row of avatars the frame lies in the row itself, over every cell (zPosition 900), not in its own cell, which the
    // next cell is drawn over.
    for (UIView *v = pic.superview; v; v = v.superview) {
        if (![v isKindOfClass:UICollectionViewCell.class] && ![v isKindOfClass:UITableViewCell.class]) continue;
        if (v.bounds.size.width < pic.bounds.size.width * 3 && [v.superview isKindOfClass:UIScrollView.class]) { block = v; host = v.superview; }
        break;
    }
    if (!host || !block) { [CATransaction commit]; CLDEarsOff(pic); return; }
    CGFloat D = pic.bounds.size.width;
    CGPoint c = [pic convertPoint:CGPointMake(CGRectGetMidX(pic.bounds), CGRectGetMidY(pic.bounds)) toView:host];
    CGRect onScreen = [pic convertRect:pic.bounds toView:nil];
    BOOL viewer = objc_getAssociatedObject(pic, kEnlargeKey) != nil;
    CGFloat alpha = onScreen.size.width > 200 && !viewer ? 0 : (viewer ? 1 : CLDAngelAlpha(pic, host));
    // 2.1.54 (owner: «мод в рандом момент зависает»): the picture used to be moved to the END of the host's sublayers on
    // every pass; each move marks the host for layout again, and two framed avatars in one list (or TikTok bringing its
    // own view up) moved each other forever — the list relaid out without end. A high zPosition keeps it on top instead.
    if (e.superlayer != host.layer) { [e removeFromSuperlayer]; [host.layer addSublayer:e]; gAngelMoved = YES; }
    if (e.zPosition != 900) e.zPosition = 900;
    if ([[e valueForKey:@"cldKind"] integerValue] == kTilkayoKind) {
        // 2.1.54 (owner: «рамки в списке чатов обрезаются чуть-чуть и накладываются на рандом людей»): in a list row the
        // walker stays inside the row (it went up to half the avatar past its edge, over the row above, and the row cut it)
        CGFloat lim = D * 0.6;
        for (UIView *v = pic.superview; v; v = v.superview) {
            if (![v isKindOfClass:UITableViewCell.class] && ![v isKindOfClass:UICollectionViewCell.class]) continue;
            CGRect r = [pic convertRect:pic.bounds toView:v];
            CGFloat room = MIN(MIN(CGRectGetMinY(r), v.bounds.size.height - CGRectGetMaxY(r)), MIN(CGRectGetMinX(r), v.bounds.size.width - CGRectGetMaxX(r)));
            if (r.size.width < v.bounds.size.width * 0.6) lim = MAX(D * 0.3, MIN(lim, room + D * 0.16 - 1));
            break;
        }
        if (fabs([[e valueForKey:@"cldD"] doubleValue] - D) > 0.3 || fabs([[e valueForKey:@"cldLim"] doubleValue] - lim) > 0.5) {
            [e setValue:@(D) forKey:@"cldD"];
            [e setValue:@(lim) forKey:@"cldLim"];
            e.bounds = CGRectMake(0, 0, D, D);
            CALayer *walker = e.sublayers.firstObject;
            CGFloat h = MIN(D * 0.62 * 0.97, lim), w = h / 0.97;
            walker.anchorPoint = CGPointMake(0.5, 1.0);   // squash from the feet
            walker.bounds = CGRectMake(0, 0, w, h);
            walker.position = CGPointMake(D * 0.5, D * 0.16);   // its feet a little inside the avatar's top edge
            CLDTilkayoAnimate(walker, D);
        }
        CLDTilkayoOrbit(e, YES);
    } else if ([[e valueForKey:@"cldKind"] integerValue] == kLaceKind) {
        CLDTilkayoOrbit(e, NO);
        if (fabs(e.bounds.size.width - D * kLaceSpan) > 0.3) e.bounds = CGRectMake(0, 0, D * kLaceSpan, D * kLaceSpan);
    } else {
        CLDTilkayoOrbit(e, NO);
        if (fabs(e.bounds.size.width - D * 1.2) > 0.3) e.bounds = CGRectMake(0, 0, D * 1.2, D * 1.2);
    }
    // 2.1.54 (owner: «иногда и рамка кошачьих ушей крутится с формой»): a layer that had turned with a spinning shape
    // (the walker's old spin, or a reused picture) stops; no frame of this kind turns with the shape. 2.1.61: the lace
    // follows the outline, so it turns with a spinning shape (the same clock as the picture's mask).
    BOOL laceTurn = [[e valueForKey:@"cldKind"] integerValue] == kLaceKind && [[e valueForKey:@"cldLaceSpin"] boolValue];
    if (laceTurn) { [e setValue:@YES forKey:@"cldSpin"]; [CLDShapes spinLayer:e seconds:gSpinSecs on:YES]; }
    else if ([[e valueForKey:@"cldSpin"] boolValue]) { [e setValue:@NO forKey:@"cldSpin"]; [CLDShapes spinLayer:e seconds:gSpinSecs on:NO]; }
    if (fabs(e.position.x - c.x) > 0.1 || fabs(e.position.y - c.y) > 0.1) { e.position = c; gAngelMoved = YES; }
    if (fabs(e.opacity - alpha) > 0.01) { e.opacity = alpha; gAngelMoved = YES; }
    [CATransaction commit];
}

static void CLDShapeAvatarEx(UIView *host, UIView *inner, BOOL byURL) {
    @try {
        UIImageView *iv = CLDFindImageView(inner ?: host, 3);
        UIView *target = iv ?: inner ?: host;
        CLDHideNotesNear(target);   // 0.73: «Скрывать «мысли»»
        // 0.69 (owner's photo: two outlines around one avatar, one bigger and shifted): the LARGEST
        // picture inside can change (a story / live ring image appears or goes), and the picture
        // that was the avatar before kept our outline, mask and frame. They come off it now.
        CLDAvatarWeakBox *box = objc_getAssociatedObject(host, kTargetKey);
        UIView *prev = box.obj;
        if (prev && prev != target) {
            CLDSetBorder(prev, NO);
            if (objc_getAssociatedObject(prev, kMaskKey) && ![target isDescendantOfView:prev]) CLDSetMask(prev, NO);
            CLDFrameDeco *old = objc_getAssociatedObject(prev, kDecoKey);
            if (old) CLDDropDeco(old);
        }
        if (!box) { box = [CLDAvatarWeakBox new]; objc_setAssociatedObject(host, kTargetKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        box.obj = target;
        CLDDropStaleBorders(inner ?: host, target, 4);
        int mine = CLDActive() ? 1 : 0;
        if (mine && !gBanners && CLDInBanner(target)) mine = 0;   // also takes an old shape off
        if (mine && byURL) mine = CLDURLIsAvatar(iv);
        // Frames: their own switch, same avatar test (banners never get one).
        {
            NSString *uid = CLDUIDString(gShapeUID), *file = CLDAvatarFile(iv);
            // 2.1.54 (owner: «рамки накладываются на рандом людей»): a reused row could pair its new picture with the
            // previous user's id, and that pair was kept for good. Pairs now come only from the user models themselves
            // (CLDAvatarLearnUser); a view only reads them.
            // 2.1.58 (owner: «рамки в списке чатов накладываются на людей, у которых их нет, а у кого есть — нет; возьми
            // правило из эталона»): the reference decides by the PICTURE: whose picture this is, learned from the users'
            // models only (CLDAvatarLearnUser), never from which row a view sits in. The id a hook passes counts only on a
            // profile's header, where the page itself is that person's.
            NSString *passed = uid;
            uid = file ? CLDFileUIDGet(file) : nil;
            // 2.1.65 (owner: «рамки путаются, накладываются на других, пропадают; посмотри, как в эталоне»): the reference
            // decides when the image loader is handed a picture for a view, with that very address. Here too: what the
            // last load into this view named (CLDFrameAtLoad, below) wins over the address read now, which may still be
            // the previous person's while a reused row loads its new picture.
            NSString *atLoad = objc_getAssociatedObject(target, kLoadUIDKey);
            // a load that named nobody is not final: the picture's owner may be learned a moment later (then the address
            // read now finds them)
            if (atLoad.length) uid = atLoad;
            BOOL onProfile = NO;
            for (UIView *v = target; v; v = v.superview) if ([NSStringFromClass(v.class) containsString:@"ProfileHeader"]) { onProfile = YES; break; }
            if (!uid && onProfile) uid = passed;
            // Your own avatar, wherever it is shown (0.99). 2.1.6: no longer behind the old self-picked frame switch
            // (always off since 2.1.4), which kept your own glow from ever being found.
            if (!uid && file && [CLDMyAvatarFiles() containsObject:file]) uid = UTAccount.shared.currentUID;
            // a picture known to be nobody's with a frame: whatever was on the view goes
            if (!uid && file && (objc_getAssociatedObject(target, kAngelKey) || objc_getAssociatedObject(target, kEarsKey))) {
                CLDAngelSet(target, NO);
                CLDEarsOff(target);
            }
            NSInteger kind = CLDFrameKindForUID(uid);
            BOOL ok = kind == kRaysKind && !CLDInBanner(target) && (!byURL || CLDURLIsAvatar(iv) == 1);
            // 2.1.19 (owner: «рамка в профиле всё так же не стабильна, после перезагрузки профиля или почти каждого
            // действия она пропадает»): a layout pass that cannot tell whose picture this is (the picture still loading,
            // a placeholder) no longer takes the glow off. It goes only when the user is known and has none, or when
            // the picture is a different one than the glow was put on.
            // 2.1.22 (owner: «рамка иногда отображается даже у того, у кого её нет»): a reused avatar view got someone else's
            // picture before its user was known, and the glow stayed. It now stays only while the very same picture is
            // shown (or the same file): any other picture with no known user takes it off.
            // 2.1.31 (owner: «во входящих вообще перестали показываться рамки, и много где ещё»): the picture often arrives
            // AFTER the pass that knew the user (a placeholder first, then the photo), and that new picture took the glow
            // off for good: later passes there do not know the user. A picture that comes within 2.5 s of the glow is
            // the same avatar loading, and the glow moves to it; a file that names another user still takes it off.
            static const void *kAngelFileKey = &kAngelFileKey;
            static const void *kAngelPicKey = &kAngelPicKey;
            static const void *kAngelAtKey = &kAngelAtKey;
            UIImage *shown = [iv isKindOfClass:UIImageView.class] ? iv.image : nil;
            if (uid) {
                BOOL had = objc_getAssociatedObject(target, kAngelKey) != nil;
                CLDAngelSet(target, ok);
                BOOL ears = (kind == kEarsKind || kind == kEars2Kind || kind == kTilkayoKind || kind == kLaceKind) && !CLDInBanner(target) && (!byURL || CLDURLIsAvatar(iv) == 1);
                CLDEarsSet(target, ears ? kind : 0);
                BOOL any = ok || ears;
                objc_setAssociatedObject(target, kAngelFileKey, any ? file : nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
                objc_setAssociatedObject(target, kAngelPicKey, any && shown ? CLDWeakBoxOf(shown) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (any && !had) objc_setAssociatedObject(target, kAngelAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (ok != had) {
                    static int said;
                    if (said++ < 40) CLDLog(@"frame: glow %@ %@ in %@", ok ? @"on" : @"off", uid, NSStringFromClass(host.class));
                }
            } else if (objc_getAssociatedObject(target, kAngelKey) || objc_getAssociatedObject(target, kEarsKey)) {
                NSString *had = objc_getAssociatedObject(target, kAngelFileKey);
                // 2.1.48 (owner's crash report of 27.11, 2.1.44: objc_retain on a freed object in a layout pass): the picture
                // was kept as a non-retained NSValue, and reading it back retained a picture already freed. A weak box now.
                CLDAvatarWeakBox *pic = objc_getAssociatedObject(target, kAngelPicKey);
                BOOL samePicture = (file && had && [file isEqualToString:had]) || (shown && [pic isKindOfClass:CLDAvatarWeakBox.class] && pic.obj == shown);
                BOOL loading = !file && shown && CACurrentMediaTime() - [objc_getAssociatedObject(target, kAngelAtKey) doubleValue] < 2.5;
                if (!samePicture && loading) {
                    objc_setAssociatedObject(target, kAngelPicKey, CLDWeakBoxOf(shown), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    CLDAngelFollow(target);
                } else if (!samePicture) {
                    CLDAngelSet(target, NO);
                    CLDEarsOff(target);
                    objc_setAssociatedObject(target, kAngelPicKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    static int said;
                    if (said++ < 40) CLDLog(@"frame: glow off in %@ (another picture, user unknown)", NSStringFromClass(host.class));
                } else CLDAngelFollow(target);
            }
            // The overlays and badge rings of older versions come off.
            if (objc_getAssociatedObject(target, kDecoKey)) CLDPlaceDecoKind(target, 0);
        }
        if (mine < 0) {
            // Image URL not set yet (plain UIImageView loads late): look again shortly, 3 tries.
            NSInteger n = [objc_getAssociatedObject(host, kRetryKey) integerValue];
            if (n < 3) {
                objc_setAssociatedObject(host, kRetryKey, @(n + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                __weak UIView *wh = host;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{ [wh setNeedsLayout]; });
            }
            return;
        }
        objc_setAssociatedObject(host, kRetryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGSize s = target.bounds.size;
        // A same-size wrapper ABOVE the host often holds the round clip (cornerRadius +
        // masksToBounds); a squircle/rounded square inside a circle clip still looks round,
        // so those wrappers get the shape too. Bigger views (the "+" / live badge holders) stop the walk.
        int above = 0;
        UIView *child = nil, *v = target;
        for (; v && above <= 3; child = v, v = v.superview) {
            BOOL sameSize = fabs(v.bounds.size.width - s.width) < 1.5 && fabs(v.bounds.size.height - s.height) < 1.5;
            if (v != target && !sameSize) break;
            if (v != target && (CLDHasOtherContent(v, child) || CLDHasBadgeIn(v, 3))) { CLDSetMask(v, NO); CLDSetUnclip(v, mine == 1); }
            else CLDSetMask(v, mine == 1);
            if (v == host || above) above++;
        }
        // Wrappers further up that were the picture's size in an EARLIER layout still carry our
        // shape mask. Owner's inbox dump 0.32: a reused chat row now showing a story (picture
        // 56 → 52 pt, ring 64 pt) kept the 56 pt mask from its no-story state, so our ring was
        // drawn (cld.ring present) and cut away — "the ring sometimes isn't there". Take them off.
        for (int up = 0; v && up < 3; up++, v = v.superview)
            if (objc_getAssociatedObject(v, kMaskKey)) CLDSetMask(v, NO);
        CLDSetBorder(target, mine == 1);
        if (mine == 1) {   // keep online dots / badges out of the shape clip (owner 0.56)
            UIView *scope = host;
            for (int i = 0; i < 2 && scope.superview && scope.bounds.size.width < 120; i++) scope = scope.superview;
            CLDFreeAvatarBadges(scope, 5);
        }
    } @catch (__unused NSException *e) {}
}

static void CLDShapeAvatar(UIView *host, UIView *inner, id uid) {
    gShapeUID = uid;
    CLDShapeAvatarEx(host, inner, NO);
    gShapeUID = nil;
}

// System inbox icons often have no user object. Reuse the same mask,
// rotation and restore path as avatars without decorating badges or whole rows.
void UTShapeInboxIcon(UIView *v){
    if(!v || v.hidden)return;
    CGSize s=v.bounds.size;
    if(s.width<14 || s.width>90 || fabs(s.width-s.height)>3)return;
    if([NSStringFromClass(v.class) containsString:@"MultipleAvatar"])return;
    if(v.layer.mask && !objc_getAssociatedObject(v,kMaskKey))return;
    if(![v isKindOfClass:UIImageView.class] && CLDHasBadgeIn(v,3)){
        CLDSetMask(v,NO);CLDSetUnclip(v,CLDActive());return;
    }
    BOOL enabled=CLDActive();
    CLDSetMask(v,enabled);
    UIView *child=v;
    for(int depth=0;depth<3;depth++){
        UIView *wrapper=child.superview;
        if(!wrapper || fabs(wrapper.bounds.size.width-s.width)>1.5 || fabs(wrapper.bounds.size.height-s.height)>1.5)break;
        if(wrapper.layer.mask && !objc_getAssociatedObject(wrapper,kMaskKey))break;
        if(CLDHasOtherContent(wrapper,child) || CLDHasBadgeIn(wrapper,3)){
            CLDSetMask(wrapper,NO);CLDSetUnclip(wrapper,enabled);
        }else CLDSetMask(wrapper,enabled);
        child=wrapper;
    }
}

void UTShapeNativePortrait(UIImageView *image,UIView *side){
    if(image.bounds.size.width<36 || ![image isDescendantOfView:side])return;
    if(fabs(image.bounds.size.width-image.bounds.size.height)>6)return;
    BOOL enabled=CLDActive();
    CLDSetMask(image,enabled);
    CLDSetBorder(image,enabled);
    if(image==side)return;
    for(UIView *up=image.superview;up;up=up.superview){
        if(up.bounds.size.width>image.bounds.size.width+16)break;
        if(objc_getAssociatedObject(up,kClipKey) || (enabled && up.layer.cornerRadius>up.bounds.size.width*.25 && up.layer.masksToBounds))
            CLDSetUnclip(up,enabled);
        if(up==side)break;
    }
}

// A copied portrait has no TikTok image-loader layout callbacks.
void UTSpinProfileOutline(CALayer *ring) { CLDSpinOn(ring, ring); }
void UTShapePortrait(UIImageView *v) {
    BOOL enabled=CLDActive();
    if(enabled && !objc_getAssociatedObject(v,kMaskKey)){
        v.layer.cornerRadius=MIN(v.bounds.size.width,v.bounds.size.height)*.5;
        v.clipsToBounds=YES;
    }
    CLDSetMask(v,enabled);
    CLDSetBorder(v,enabled);
    if(!enabled){
        v.layer.cornerRadius=MIN(v.bounds.size.width,v.bounds.size.height)*.5;
        v.clipsToBounds=YES;
    }
}

static void CLDRelayout(UIView *v) {
    [v setNeedsLayout];   // every hooked avatar re-decides in its own layout pass
    for (UIView *sub in v.subviews) CLDRelayout(sub);
}

static void CLDReadSettings(void) {
    gEnabled = [CLDSettings.shared boolForKey:@"feature.avatarShape"];
    gShape   = [CLDSettings.shared integerForKey:@"avatar.shape"];
    gBorder  = NO;   // 2.1.4 (owner): the avatar outline is removed
    gBanners = [CLDSettings.shared boolForKey:@"avatar.banners"];
    gSpin    = [CLDSettings.shared boolForKey:@"avatar.spin"];
    gFrame   = 0;    // 2.1.4: no self-picked frames any more — only the ones given on the server (gSocialFrames)
    // A badge frame shows only while the badge is held: checked when drawn (CLDFrameKindForUID).
    double secs = [[CLDSettings.shared objectForKey:@"avatar.spinSpeed"] doubleValue];
    gSpinSecs = secs >= 1 && secs <= 30 ? secs : 8;
    unsigned hex = 0;
    NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
    if (![h isKindOfClass:NSString.class]) h = nil;
    if (h.length == 6 && [[NSScanner scannerWithString:h] scanHexInt:&hex])
        gBorderColor = [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0 green:((hex >> 8) & 0xFF) / 255.0 blue:(hex & 0xFF) / 255.0 alpha:1];
    else gBorderColor = UIColor.blackColor;
}

void CLDAvatarRefresh(void) {
    BOOL e = gEnabled, b = gBorder, bn = gBanners, sp = gSpin, sf = gSocialFrames; NSInteger sh = gShape, fr = gFrame; UIColor *c = gBorderColor; double ss = gSpinSecs;
    CLDReadSettings();
    if (e == gEnabled && sh == gShape && b == gBorder && bn == gBanners && [c isEqual:gBorderColor] && sp == gSpin && ss == gSpinSecs && fr == gFrame && sf == gSocialFrames) return;
    if (fr != gFrame) dispatch_async(dispatch_get_main_queue(), ^{
        CLDDecoSweep();   // off / another frame: old overlays go
    });
    // Everything already shaped is re-shaped in place (on screen or not); visible avatars
    // also re-run their hooked layout, which covers ones that had no shape yet.
    dispatch_async(dispatch_get_main_queue(), ^{
        for (UIView *v in gTouched.allObjects) {
            BOOL masked = objc_getAssociatedObject(v, kMaskKey) != nil, stroked = objc_getAssociatedObject(v, kBorderKey) != nil;
            BOOL on = CLDActive() && (gBanners || !CLDInBanner(v));
            if (masked) CLDSetMask(v, on);
            if (stroked || (masked && [v isKindOfClass:UIImageView.class])) CLDSetBorder(v, on);
        }
        for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
            if (![s isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *w in ((UIWindowScene *)s).windows) CLDRelayout(w);
        }
    });
}

void CLDAvatarInit(void) {
    CLDReadSettings();
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *x) {
        if (![CLDSettings.shared boolForKey:@"avatar.hideThoughts"]) CLDShowHiddenNotes();
    }];
    // The comment field rides up with the keyboard over the list: overlays look again (0.70).
    for (NSString *n in @[UIKeyboardDidShowNotification, UIKeyboardDidHideNotification, UIKeyboardDidChangeFrameNotification])
        [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *x) {
            if (gFrame > 0 || gSocialFrames) CLDDecoSweep();
        }];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification
                                                    object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *n) {
        CLDAvatarRefresh();
    }];
}

// 0.72 (owner: «функция скрытия «мыслей», которая включается при включении рамок»):
// avatar.hideThoughts — the thought bubble over the profile avatar (TTKThoughtBubbleBackgroundView,
// with its TTKThoughtContentView) is kept hidden; switching it off gives TikTok's state back.
static BOOL CLDHideThoughts(void) { return [CLDSettings.shared boolForKey:@"avatar.hideThoughts"]; }
static const void *kThoughtWasKey = &kThoughtWasKey;   // TikTok's own hidden state while we hide it
%hook TTKStoryNoteBubbleView
- (void)setHidden:(BOOL)hidden {
    %orig(CLDHideThoughts() ? YES : hidden);
}
- (void)didMoveToWindow {
    %orig;
    if (CLDHideThoughts() && ((UIView *)self).window) ((UIView *)self).hidden = YES;
}
%end

%hook TTKThoughtBubbleBackgroundView
- (void)setHidden:(BOOL)hidden {
    if (CLDHideThoughts()) {
        objc_setAssociatedObject(self, kThoughtWasKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        hidden = YES;
    }
    %orig(hidden);
}
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    if (v.window && CLDHideThoughts() && !v.hidden) {
        objc_setAssociatedObject(self, kThoughtWasKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.hidden = YES;
    } else if (v.window && !CLDHideThoughts()) {
        NSNumber *was = objc_getAssociatedObject(self, kThoughtWasKey);
        if (was) { objc_setAssociatedObject(self, kThoughtWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); v.hidden = was.boolValue; }
    }
}
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (CLDHideThoughts() && !v.hidden) v.hidden = YES;
}
%end

// 0.69: overlays sit above the screen, so a list that scrolls moves its avatars' overlays itself.
%hook UIScrollView
- (void)setContentOffset:(CGPoint)offset {
    %orig;
    if (gFrame <= 0 && !gSocialFrames) return;
    NSHashTable *t = objc_getAssociatedObject(self, kScrollDecosKey);
    if (!t.count) return;
    @try { for (CLDFrameDeco *d in t.allObjects) CLDLayoutDeco(d); } @catch (__unused NSException *e) {}
}
%end

%hook TTKAvatarAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, CLDKV(CLDKV(self, @"props"), @"uid"));
}
// Reused for another user → new image; re-decide.
- (void)setImage:(UIImage *)image {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, CLDKV(CLDKV(self, @"props"), @"uid"));
}
%end

%hook TTKCommentAvatarView
- (void)layoutSublayersOfLayer:(CALayer *)layer {
    %orig;
    if (layer == ((UIView *)self).layer) CLDShapeAvatar((UIView *)self, nil, nil);
}
- (void)setImage:(UIImage *)image {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, nil);
}
%end

%hook AWEPlayInteractionUserAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"userAvatarView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil,
                   CLDKV(CLDKV(CLDKV(self, @"model"), @"author"), @"userID"));
}
- (void)setModel:(id)model {
    %orig;
    [(UIView *)self setNeedsLayout];
}
%end

%hook AWEProfileShareAvatarHeaderView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"avatarView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil,
                   CLDKV(CLDKV(self, @"user"), @"userID"));
}
%end

%hook GBLSocialAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"avatarImageView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil, nil);
}
%end

// The online dot / badge appears later than the shaped avatar (presence loads after): free it then.
%hook TTKAvatarCommonBadgeView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDActive() && !((UIView *)self).hidden) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { if (CLDActive() && !hidden) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    @try { if (CLDActive() && ((UIView *)self).window) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

// 0.73 (owner's chat photo: the small avatars by the messages kept the circle): the message cell
// (AWEIMUserMessageCellView) draws its avatar in avatarContainerView (baseAvatarImageViewV0 /
// rectangularAvatarImageView / a TTKAvatar) — the container is shaped like any avatar.
%hook AWEIMUserMessageCellView
- (void)layoutSubviews {
    %orig;
    @try {
        UIView *c = CLDKV(self, @"avatarContainerView");
        if (![c isKindOfClass:UIView.class] || c.hidden || c.bounds.size.width < 16) return;
        if (!CLDHooksOn() && !objc_getAssociatedObject(c, kMaskKey)) return;
        CLDShapeAvatarEx(c, nil, NO);
    } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"imageView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil,
                   CLDKV(CLDKV(self, @"model"), @"ttkAvatarUserID"));
}
%end

void CLDAvatarShapeHost(UIView *host, NSString *uid) {
    if (host) CLDShapeAvatar(host, nil, uid);
}

// 47.5.0 comments (Swift TikTokCommentImpl): the avatar wrapper carries the author uid.
%hook _TtC17TikTokCommentImpl23TTKCommentNewAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, CLDKV(self, @"userID"));
}
%end

// Everywhere else (comment input bar, replies, DMs, reposts, share sheets…): any image
// view whose loaded picture is the account's avatar (BDWebImage URL hash match) gets
// the shape. Decided when the image lands, re-applied when the view is resized.
static const void *kMineImgKey = &kMineImgKey;

// The «Отправить» sheet (owner 0.61: shapes / spin missing there): its recipient avatars are plain
// round image views loaded past the CDN check. A round-clipped square photo 36–90 pt inside a
// share / send / forward panel counts as an avatar — decided once per view (cheap). App icons
// (rounded squares) and glyph buttons (template / symbol images) never pass.
static const void *kShareCheckedKey = &kShareCheckedKey;
static const void *kShareAvatarKey = &kShareAvatarKey;   // a share-sheet recipient avatar
static BOOL CLDShareSheetAvatar(UIImageView *iv) {
    if (objc_getAssociatedObject(iv, kShareCheckedKey)) return objc_getAssociatedObject(iv, kShareAvatarKey) != nil;
    CGSize sz = iv.bounds.size;
    UIImage *img = iv.image;
    if (sz.width < 36 || sz.width > 90 || fabs(sz.width - sz.height) > 2 || !img || !iv.window) return NO;   // not decided yet
    objc_setAssociatedObject(iv, kShareCheckedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (img.renderingMode == UIImageRenderingModeAlwaysTemplate || img.isSymbolImage || img.size.width * img.scale < 40) return NO;
    BOOL round = NO;
    UIView *v = iv;
    for (int i = 0; v && i < 3 && !round; i++, v = v.superview) {
        CGFloat w = v.bounds.size.width;
        if (fabs(w - sz.width) > 6) break;
        round = (v.layer.cornerRadius >= w * 0.45 && (v.layer.masksToBounds || v.clipsToBounds)) || v.layer.mask != nil;
    }
    if (!round) return NO;
    BOOL share = NO;
    v = iv.superview;
    for (int i = 0; v && i < 14 && !share; i++, v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        share = [n containsString:@"Share"] || [n containsString:@"Transmit"] || [n containsString:@"Forward"] || [n containsString:@"SendTo"];
    }
    if (share) objc_setAssociatedObject(iv, kShareAvatarKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return share;
}

%hook UIImageView
- (void)setImage:(UIImage *)image {
    %orig;
    if (!CLDHooksOn()) return;
    @try {
        UIImageView *iv = (UIImageView *)self;
        CGSize sz = iv.bounds.size;   // zero before first layout: decide by URL, layout applies it
        if (sz.width >= 1 && (sz.width < 16 || fabs(sz.width - sz.height) > 2)) return;   // avatars are square
        int avatar = CLDURLIsAvatar(iv);
        // 2.1.65: whose picture is being shown is decided now, from the address the loader is showing (see CLDFrameAtLoad)
        if (avatar == 1 && (gFrame > 0 || gSocialFrames)) CLDFrameAtLoad(iv, CLDImageURLOf(iv), nil);
        BOOL was = objc_getAssociatedObject(iv, kMineImgKey) != nil;
        // 2.1.54 (owner: «стикеры в комментах обрезаются под округлые маски иногда»): a reused picture that showed an avatar
        // and now shows something else (a sticker, whose address is not known yet or never is) kept the avatar's shape
        // until its address said otherwise. Any picture that is not an avatar's loses the shape at once.
        if (was && avatar != 1) {
            objc_setAssociatedObject(iv, kMineImgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            UIView *v = iv;
            for (int up = 0; v && up < 3; up++, v = v.superview)
                if (objc_getAssociatedObject(v, kMaskKey) && fabs(v.bounds.size.width - iv.bounds.size.width) < 3) CLDSetMask(v, NO);
            CLDSetBorder(iv, NO);
            return;
        }
        if (avatar == 1) {
            objc_setAssociatedObject(iv, kMineImgKey, avatar == 1 ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDShapeAvatarEx(iv, nil, YES);
        }
    } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    // 0.74: back in a window (comments reopened) — the frame it had comes back, after this layout pass.
    UIView *v = (UIView *)self;
    if (!v.window || (gFrame <= 0 && !gSocialFrames) || !objc_getAssociatedObject(v, kWantDecoKey) || objc_getAssociatedObject(v, kDecoKey)) return;
    __weak UIView *wv = v;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *s = wv;
        NSNumber *want = objc_getAssociatedObject(s, kWantDecoKey);
        if (!s.window || !want || objc_getAssociatedObject(s, kDecoKey)) return;
        @try { CLDPlaceDecoKind(s, [want respondsToSelector:@selector(integerValue)] ? want.integerValue : gFrame); } @catch (__unused NSException *e) {}
    });
}
- (void)layoutSubviews {
    %orig;
    if (!CLDHooksOn()) return;
    if (objc_getAssociatedObject(self, kMineImgKey)) { CLDShapeAvatarEx((UIView *)self, nil, YES); return; }
    @try { if (CLDShareSheetAvatar((UIImageView *)self)) CLDShapeAvatarEx((UIView *)self, nil, NO); } @catch (__unused NSException *e) {}
}
%end

// The comment input bar always shows the logged-in account: its avatar is the
// leftmost square picture in the bar.
%hook _TtC17TikTokCommentImpl19TTKCommentInputView
- (void)layoutSubviews {
    %orig;
    if (!CLDHooksOn()) return;
    @try {
        UIImageView *best = nil;
        NSMutableArray<UIView *> *level = [((UIView *)self).subviews mutableCopy];
        for (int d = 0; d < 5 && level.count; d++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *s in level) {
                if (s.hidden) continue;
                CGRect f = [s convertRect:s.bounds toView:(UIView *)self];
                BOOL square = f.size.width >= 20 && f.size.width <= 64 && fabs(f.size.width - f.size.height) < 2;
                if ([s isKindOfClass:UIImageView.class] && square && (!best || CGRectGetMinX(f) <
                        CGRectGetMinX([best convertRect:best.bounds toView:(UIView *)self]))) best = (UIImageView *)s;
                [next addObjectsFromArray:s.subviews];
            }
            level = next;
        }
        // Only a real avatar picture (by its URL): while typing TikTok puts its round video-reply
        // camera button there, and it took the avatar shape (owner 0.46, photo).
        if (best) CLDShapeAvatarEx(best, nil, YES);
    } @catch (__unused NSException *e) {}
}
%end

// «Изменить профиль»: the avatar cell and the grey camera overlay on top of it.
%hook TIKTOKProfileEditAvatarCell
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, nil);
}
%end

%hook TIKTOKProfileAvatarEditView
- (void)layoutSubviews {
    %orig;
    UIView *bg = CLDKV(self, @"backgroundView");
    if ([bg isKindOfClass:UIView.class]) CLDSetMask(bg, CLDActive());
}
%end

// Story avatars (new-style profile header, lists, inbox stories).
%hook TTKStoryAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *c = CLDKV(self, @"contentView");
    CLDShapeAvatar((UIView *)self, [c isKindOfClass:UIView.class] ? c : nil, nil);
}
// 0.88 (owner: «когда смахиваешь историю, аватарка на долю секунды становится квадратной»): the next
// story's avatar enters the window before its first layout pass, so for a frame TikTok's round clip is
// off (we clear it) and our shape mask is not placed yet → a bare square. Shaping it the moment it
// joins the window, and once more next runloop, closes that gap.
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) return;
    UIView *c = CLDKV(self, @"contentView");
    UIView *inner = [c isKindOfClass:UIView.class] ? c : nil;
    CLDShapeAvatar((UIView *)self, inner, nil);
    __weak UIView *ws = (UIView *)self, *wi = inner;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = ws; if (s.window) CLDShapeAvatar(s, wi, nil); });
}
%end

// Inbox / chats (TikTokIMImplSwift) build avatars through TTKAvatar, an NSObject that owns
// the picture view; its image and node setup can land without another layout pass of
// the picture, so the shape is applied when it renders and when its image arrives.
static void CLDShapeTTKAvatar(id avatar) {
    UIView *iv = CLDKV(avatar, @"avatarImageView");
    if (![iv isKindOfClass:UIView.class]) return;
    CLDShapeAvatar(iv, nil, nil);
    __weak UIView *w = iv;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = w; if (s) CLDShapeAvatar(s, nil, nil); });
}

%hook TTKAvatar
- (void)render {
    %orig;
    CLDShapeTTKAvatar(self);
}
- (void)imageDidLoadWithImage:(id)image error:(id)error {
    %orig;
    CLDShapeTTKAvatar(self);
}
%end

// 2.1.7: the inbox's story row (TTKInboxSkylightStoryCell) hands its avatar to TikTok's story transition and takes it
// back; on the way TikTok can drop the layer mask, and the picture showed as a bare square until the next layout. The
// shape goes back on at both ends of the transition and a few times while it settles.
static void CLDReshapeSkylight(id cell) {
    id avatar = CLDKV(cell, @"avatar");
    if (!avatar) return;
    CLDShapeTTKAvatar(avatar);
    __weak id wa = avatar;
    for (NSNumber *t in @[@0.08, @0.2, @0.4, @0.7]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id a = wa; if (a) CLDShapeTTKAvatar(a);
        });
    }
}

%hook TTKInboxSkylightStoryCell
- (void)setTtk_isTransiting:(BOOL)on {
    %orig;
    @try { CLDReshapeSkylight(self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) return;
    @try { CLDReshapeSkylight(self); } @catch (__unused NSException *e) {}
}
%end

%hook TTKAvatarSocialAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil, nil);
}
%end

#pragma mark - story upload ring in the avatar shape (2.1.5)

// Owner: «при загрузке истории круг истории не под форму аватара». While a story uploads TikTok draws its own ring
// around the avatar — TTKAvatarStoryRingAnimationView (the turning ring) and a TUXCircularProgressView (the progress)
// inside TTKStoryPublishProgressView or next to an avatar. Their circle paths (CAShapeLayers) are swapped for the avatar
// shape in the same square; the layers are marked, so TikTok setting a circle again later is shaped as it comes in.
// Strokes, colours and strokeEnd (the progress) stay TikTok's.
static BOOL CLDNearAvatar(UIView *v) {
    int n = 0;
    for (UIView *x = v.superview; x && n < 6; x = x.superview, n++) {
        NSString *c = NSStringFromClass(x.class);
        if ([c containsString:@"Avatar"] || [c containsString:@"StoryPublishProgress"]) return YES;
        for (UIView *s in x.subviews) if (s != v && [NSStringFromClass(s.class) containsString:@"Avatar"]) return YES;
    }
    return NO;
}
static BOOL CLDIsCirclePath(CGPathRef p) {
    if (!p) return NO;
    CGRect b = CGPathGetBoundingBox(p);
    return b.size.width > 12 && fabs(b.size.width - b.size.height) < 1.5;
}
static void CLDShapeRingLayers(CALayer *root, int depth) {
    for (CALayer *l in root.sublayers) {
        if ([l isKindOfClass:CAShapeLayer.class]) {
            CAShapeLayer *sl = (CAShapeLayer *)l;
            if (CLDIsCirclePath(sl.path)) {
                sl.name = sl.name.length ? sl.name : @"cld.uploadRing";
                if (![sl.name isEqualToString:@"cld.uploadRing"]) continue;
                CGRect b = CGPathGetBoundingBox(sl.path);
                sl.path = CLDAvatarPath(b).CGPath;
            }
        }
        if (depth > 0) CLDShapeRingLayers(l, depth - 1);
    }
}
static void CLDShapeUploadRing(UIView *v) {
    if (!gEnabled || gShape == 0 || !v.window) return;
    CGSize s = v.bounds.size;
    if (s.width < 24 || s.width > 260 || fabs(s.width - s.height) > 3) return;
    CLDShapeRingLayers(v.layer, 3);
}

%hook TTKAvatarStoryRingAnimationView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeUploadRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook TUXCircularProgressView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDNearAvatar((UIView *)self)) CLDShapeUploadRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook CAShapeLayer
- (void)setPath:(CGPathRef)path {
    if (gEnabled && gShape != 0 && [((CAShapeLayer *)self).name isEqualToString:@"cld.uploadRing"] && CLDIsCirclePath(path)) {
        %orig(CLDAvatarPath(CGPathGetBoundingBox(path)).CGPath);
        return;
    }
    %orig;
}
%end

#pragma mark - story ring in the avatar shape

// TikTok's story rings are circles, drawn by several views: TTKAvatarRingView
// (commonColorBorder / backgroundColorBorder) in lists and the inbox, TTKStoryBorderView
// (AWEGradientBorderView + TTKStoryGradientBorderView) on the feed's side bar (UI dump
// 47.5.0). With a non-circle avatar shape, each such ring view is blanked out with an empty
// mask (its own mask / sublayers / border untouched underneath, so it comes back exactly
// on "circle") and ONE ring is drawn beside it: a gradient stroke along the avatar shape,
// in TikTok's own colours and width, following the ring view's frame and alpha.
static const void *kRingColorsKey = &kRingColorsKey;   // CGColors TikTok gave this border (ring view path)
static const void *kRingWidthKey = &kRingWidthKey;
static const void *kRingLayerKey = &kRingLayerKey;     // our gradient stroke (a sibling layer)
static const void *kRingBlankKey = &kRingBlankKey;     // our empty mask
static const void *kRingSavedKey = &kRingSavedKey;     // TikTok's mask before ours (NSNull = none)
static const void *kRingOrigKey = &kRingOrigKey;       // TikTok's own ring colours, before the accent tint

// UIColors / CGColors → CGColors (nil when none).
static NSArray *CLDCGColors(id colors) {
    NSMutableArray *cg = [NSMutableArray array];
    for (id c in [colors isKindOfClass:NSArray.class] ? colors : @[]) {
        if ([c isKindOfClass:UIColor.class]) [cg addObject:(__bridge id)((UIColor *)c).CGColor];
        else if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID()) [cg addObject:c];
    }
    return cg.count ? cg : nil;
}

// TikTok's ring colours as drawn: AWEGradientBorderView / TTKStoryGradientBorderView paint
// their `colors` in drawRect (no layer to read — 0.11 found nothing there and left the
// circle), else a gradient layer's colours, a stroke, a border, a fill.
static NSArray *CLDRingColorsOf(UIView *border) {
    NSArray *stored = objc_getAssociatedObject(border, kRingColorsKey);
    if (stored.count) return stored;
    if ([border respondsToSelector:@selector(colors)]) {
        NSArray *own = CLDCGColors(((id (*)(id, SEL))objc_msgSend)(border, @selector(colors)));
        if (own) return own;
    }
    NSMutableArray<CALayer *> *level = [NSMutableArray arrayWithObject:border.layer];
    for (int d = 0; d < 4 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (CALayer *l in level) {
            if ([l isKindOfClass:CAGradientLayer.class] && ((CAGradientLayer *)l).colors.count) return ((CAGradientLayer *)l).colors;
            if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).strokeColor) return @[ (__bridge id)((CAShapeLayer *)l).strokeColor ];
            if (l.borderWidth > 0 && l.borderColor) return @[ (__bridge id)l.borderColor ];
            [next addObjectsFromArray:l.sublayers ?: @[]];
        }
        level = next;
    }
    CGColorRef bg = border.layer.backgroundColor;   // a clear fill would draw an invisible ring
    return bg && CGColorGetAlpha(bg) > 0.05 ? @[ (__bridge id)bg ] : nil;
}

static CGFloat CLDRingWidthOf(UIView *border) {
    CGFloat w = [objc_getAssociatedObject(border, kRingWidthKey) doubleValue];
    if (w > 0) return w;
    if ([border respondsToSelector:@selector(borderWidth)]) {
        w = ((CGFloat (*)(id, SEL))objc_msgSend)(border, @selector(borderWidth));
        if (w > 0 && w < border.bounds.size.width / 3) return w;
    }
    if (border.layer.borderWidth > 0) return border.layer.borderWidth;
    for (CALayer *l in border.layer.sublayers) {
        if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).lineWidth > 0) return ((CAShapeLayer *)l).lineWidth;
        if ([l.mask isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l.mask).lineWidth > 0) return ((CAShapeLayer *)l.mask).lineWidth;
    }
    return MAX(2, round(border.bounds.size.width * 0.045 * 2) / 2);
}

// On a blanked border's layer: our empty mask, kept there while it is wanted. TikTok
// re-masks TTKStoryGradientBorderView itself when a story turns "viewed" (owner's dumps
// 0.13, profile + inbox stories: the grey circle unmasked next to our shaped ring) — the
// new mask is taken as TikTok's own (restored on "circle"), ours stays on.
static const void *kWantBlankKey = &kWantBlankKey;

%hook CALayer
- (void)setMask:(CALayer *)mask {
    // 2.1.43 (owner: «когда выходишь из истории во вкладке «Входящие», на секунду форма аватара квадратная»): TikTok's story
    // transitions take the masks off the avatars they fly; with our shape (TikTok's round clip off) the picture was a
    // bare square until its next layout. Our shape is not taken off by anyone but us: a nil mask on an avatar wearing it
    // puts the shape back, fitted to the picture's size now.
    if (!mask) {
        id d = self.delegate;
        CAShapeLayer *ours = [d isKindOfClass:UIView.class] ? objc_getAssociatedObject(d, kMaskKey) : nil;
        if (ours && CLDActive() && gShape != 0) {
            CGRect b = self.bounds;
            if (b.size.width >= 4 && b.size.height >= 4 && !CGRectEqualToRect(ours.frame, b)) {
                [CATransaction begin];
                [CATransaction setDisableActions:YES];
                ours.frame = b;
                ours.path = CLDAvatarPath(b).CGPath;
                [CATransaction commit];
            }
            mask = ours;
        }
    }
    CALayer *blank = objc_getAssociatedObject(self, kWantBlankKey);
    if (blank && mask != blank) {
        UIView *owner = [self.delegate isKindOfClass:UIView.class] ? (UIView *)self.delegate : nil;
        if (owner) objc_setAssociatedObject(owner, kRingSavedKey, mask ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        mask = blank;
    }
    %orig(mask);
}
%end

// Blank one TikTok border view (empty mask), remembering its own mask so "circle" restores it.
static void CLDBlankBorder(UIView *border, BOOL blankOn) {
    CALayer *blank = objc_getAssociatedObject(border, kRingBlankKey);
    if (!blankOn) {
        objc_setAssociatedObject(border.layer, kWantBlankKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (blank && border.layer.mask == blank) {
            id saved = objc_getAssociatedObject(border, kRingSavedKey);
            border.layer.mask = saved == NSNull.null ? nil : saved;
        }
        objc_setAssociatedObject(border, kRingSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!blank) {
        blank = [CALayer layer];   // no contents: everything under it is masked out
        blank.name = @"cld.blank";
        objc_setAssociatedObject(border, kRingBlankKey, blank, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (border.layer.mask != blank) {
        objc_setAssociatedObject(border, kRingSavedKey, border.layer.mask ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        border.layer.mask = blank;
    }
    objc_setAssociatedObject(border.layer, kWantBlankKey, blank, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// Every ring border view under a story-ring container: the gradient border views
// (AWEGradientBorderView, TTKStoryGradientBorderView, feed + skylight), and the plain-UIView
// commonColorBorder / any view we were handed ring colours for (lists / followers).
static NSArray<UIView *> *CLDRingBorders(UIView *container) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    for (UIView *v in container.subviews)
        if ([NSStringFromClass(v.class) containsString:@"GradientBorderView"] || objc_getAssociatedObject(v, kRingColorsKey))
            [out addObject:v];
    return out;
}

// The feed / comment story ring container of a user who still has stories (all watched when
// TikTok hides both ring views): TTKStoryBorderView → TTKStoryAvatarView.user →
// userAllStoryMetadata.storyLiteMetaData (the user's live stories).
// Users whose story ring was seen in colour lately (uid → time): a story lives 24 h, so a
// ring TikTok hides within that time is a WATCHED story, not "no story" — by account, not
// by guess about TikTok's state enum.
static id CLDStoryUser(UIView *container) {
    static Class borderCls, avatarCls;
    if (!borderCls) borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (!avatarCls) avatarCls = NSClassFromString(@"TTKStoryAvatarView");
    if (!borderCls || ![container isKindOfClass:borderCls] || ![container.superview isKindOfClass:avatarCls]) return nil;
    return CLDKV(container.superview, @"user");
}

static __attribute__((unused)) NSString *CLDStoryUID(id user) {
    id uid = CLDKV(user, @"userID");
    return [uid isKindOfClass:NSString.class] && [(NSString *)uid length] ? uid : nil;
}

// Stories the owner really opened (uid → time, 24 h, persisted as "story.watched"), fed by
// +[TTKStoryNetworkService reportStoryViewedWithStoryID:uid:…] (CLDGhostHook). 0.22–0.26 took
// "a colour ring we saw, now hidden" for watched — but TikTok flashes a colour ring on every
// feed author for ~1 s while a cell loads (report 0.26: four "акцент" in one millisecond,
// hidden a second later), so nearly everyone got a grey ring.
static NSMutableDictionary<NSString *, NSNumber *> *gStoryWatched;

static NSUserDefaults *CLDStoryStore(void) {
    return UnityTokPreferences();   // no change notification
}

static void CLDLoadWatched(void) {
    if (gStoryWatched) return;
    gStoryWatched = [NSMutableDictionary dictionary];
    NSUserDefaults *db = CLDStoryStore();
    [db removeObjectForKey:@"story.seen"];   // 0.22–0.26 list, polluted by the loading flash
    NSDictionary *saved = [db objectForKey:@"story.watched"];
    double now = CFAbsoluteTimeGetCurrent();
    if ([saved isKindOfClass:NSDictionary.class])
        for (NSString *k in saved) if (now - [saved[k] doubleValue] < 24 * 3600) gStoryWatched[k] = saved[k];
}

static void CLDRefreshStoryRings(void);

void CLDStoryNoteWatched(id uidObj) {
    NSString *uid = [uidObj isKindOfClass:NSString.class] ? uidObj : [uidObj respondsToSelector:@selector(stringValue)] ? [uidObj stringValue] : nil;
    if (!uid.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL me = [uid isEqualToString:[UTAccount.shared currentUID] ?: @""];
        static int logged;
        if (logged++ < 6) CLDLog(@"story ring: story viewed, uid %@%@", uid, me ? @" (это ты — не автор, пропуск)" : @"");
        if (me) return;
        CLDLoadWatched();
        gStoryWatched[uid] = @(CFAbsoluteTimeGetCurrent());
        [CLDStoryStore() setObject:[gStoryWatched copy] forKey:@"story.watched"];
        CLDRefreshStoryRings();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRefreshStoryRings(); });
    });
}

static __attribute__((unused)) BOOL CLDStoryWasWatched(NSString *uid) {
    if (!uid) return NO;
    CLDLoadWatched();
    double t = [gStoryWatched[uid] doubleValue];
    return t > 0 && CFAbsoluteTimeGetCurrent() - t < 24 * 3600;
}

static void CLDShapeContainerRing(UIView *container);

// Would TikTok's own mask let this border view show anything? (owner 0.22: comment / feed
// border views of users WITHOUT stories are visible, unhidden, with colours — and stock draws
// nothing there, so TikTok cuts the ring with its mask.) The mask TikTok set (ours replaced it,
// it is kept in kRingSavedKey) is rendered small and checked for any opaque pixel.
// -1: no mask of TikTok's (nothing to tell), 0: masked away, 1: shows.
static __attribute__((unused)) int CLDStockMaskShows(UIView *b) {
    CALayer *m = b.layer.mask;
    CALayer *blank = objc_getAssociatedObject(b, kRingBlankKey);
    if (blank && m == blank) { id saved = objc_getAssociatedObject(b, kRingSavedKey); m = saved == NSNull.null ? nil : saved; }
    if (![m isKindOfClass:CALayer.class]) return -1;
    if (m.hidden || m.opacity < 0.01) return 0;
    CGSize sz = b.bounds.size;
    if (sz.width < 2 || sz.height < 2) return 0;
    CGFloat k = MIN(1.0, 40.0 / MAX(sz.width, sz.height));
    size_t w = (size_t)ceil(sz.width * k), h = (size_t)ceil(sz.height * k);
    uint8_t *px = calloc(w * h, 1);
    if (!px) return -1;
    CGContextRef ctx = CGBitmapContextCreate(px, w, h, 8, w, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    int shows = -1;
    if (ctx) {
        CGContextTranslateCTM(ctx, 0, h);   // UIKit orientation; irrelevant for "any pixel" but keeps it sane
        CGContextScaleCTM(ctx, k, -k);
        CGContextTranslateCTM(ctx, m.frame.origin.x, m.frame.origin.y);
        [m renderInContext:ctx];
        shows = 0;
        for (size_t i = 0; i < w * h; i++) if (px[i] > 40) { shows = 1; break; }
        CGContextRelease(ctx);
    }
    free(px);
    return shows;
}

// The user a ring belongs to, for any ring container: the feed / comment TTKStoryAvatarView,
// else a user model held by the container or a view above it (lists, the inbox row's chat).
static __attribute__((unused)) id CLDRingUser(UIView *container) {
    id u = CLDStoryUser(container);
    if (u) return u;
    UIView *v = container;
    for (int up = 0; v && up < 8; up++, v = v.superview) {
        for (NSString *k in @[@"user", @"userModel", @"author", @"model", @"chat"]) {
            id o = CLDKV(v, k);
            if ([k isEqualToString:@"chat"] || [k isEqualToString:@"model"]) { id inner = CLDKV(o, @"peerUser") ?: CLDKV(o, @"user") ?: CLDKV(o, @"author"); if (inner) o = inner; }
            if (o && [o respondsToSelector:NSSelectorFromString(@"storyState")]) return o;
        }
    }
    return nil;
}

// AWEUserModel.storyState — TikTok's own answer (owner 0.20: rings on users with no story, as
// colours / visibility of the ring views did not tell "none" from "watched"). -1: unknown.
// 0 = no story; any other value = has stories (which one is watched is told by TikTok showing
// its colour ring). VERIFY ON DEVICE: the values, logged below.
static __attribute__((unused)) NSInteger CLDStoryStateOf(id user) {
    if (!user || ![user respondsToSelector:NSSelectorFromString(@"storyState")]) return -1;
    id v = CLDKV(user, @"storyState");
    return [v respondsToSelector:@selector(integerValue)] ? [v integerValue] : -1;
}

// A ring someone can see: at least one colour at 40 % opacity. Report 0.25: comment avatars
// carry a faint outline in 000000/0.17 for EVERY user — 0.20–0.24 took it for a watched
// story's grey ring and drew grey around everyone.
static __attribute__((unused)) BOOL CLDColorsVisible(NSArray *cgColors) {
    for (id c in cgColors) if (CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID() && CGColorGetAlpha((__bridge CGColorRef)c) >= 0.4) return YES;
    return NO;
}

// TikTok paints a watched story's ring grey (profile, inbox) and an unwatched one in colour.
static BOOL CLDColorsAreGrey(NSArray *cgColors) {
    for (id c in cgColors) {
        CGFloat h = 0, sat = 0, b = 0, a = 0;
        if ([[UIColor colorWithCGColor:(__bridge CGColorRef)c] getHue:&h saturation:&sat brightness:&b alpha:&a] && sat > 0.18 && a > 0.05) return NO;
    }
    return YES;
}

// One ring for a whole container: EVERY TikTok border view inside is blanked (so none is
// left as a circle — the 0.12 double-ring), and a single gradient stroke in the avatar
// shape is kept on the container, in the colours and width of whichever border is the live
// ring (visible + has colours). 0.12 drew/erased each border on its own, so one lacking
// readable colours stayed a circle next to the shaped one.
static void CLDShapeContainerRing(UIView *container) {
    if (![container isKindOfClass:UIView.class]) return;
    NSArray<UIView *> *borders = CLDRingBorders(container);
    if (!borders.count) return;
    CAGradientLayer *g = objc_getAssociatedObject(container, kRingLayerKey);
    CGSize sz = container.bounds.size;
    // The live ring: a visible border with colours (prefer the last — the gradient draws over
    // the pure-colour one); fall back to any border with colours.
    // Only with a shape picked (owner, 0.20): every stock ring is replaced by ours, accent for an
    // unwatched story, grey for a watched one; on "circle" TikTok's own rings stay untouched.
    UIView *lead = nil;
    NSArray *cols = nil;
    BOOL usable = gEnabled && gShape != 0 && sz.width > 8 && sz.width < 240 && fabs(sz.width - sz.height) < 2 && container.superview;

    // Trust TikTok's own ring visibility (owner 0.27, five layer dumps). A story ring is showing
    // exactly when TikTok keeps a gradient-border VIEW not hidden and is drawing in it (it has
    // ring colours, or its layer has contents / a border); no story → TikTok hides the border.
    // 0.19–0.27 instead guessed from storyState, a 1.2 s flash timer, a 24 h "watched" list and
    // by sampling TikTok's mask — each guess hid real rings (profile / chat / repost / scroll in
    // the five dumps) or drew phantom grey. The shape now only re-strokes what TikTok itself
    // shows, in the avatar's shape: an unviewed (coloured) border in the accent, a viewed (grey)
    // one in grey. The stock border is blanked ONLY when our own ring replaces it.
    BOOL anyRing = NO, anyColour = NO;
    if (usable) {
        for (UIView *b in borders) {
            if (b.hidden || b.alpha < 0.5) continue;
            NSArray *orig = objc_getAssociatedObject(b, kRingOrigKey);
            NSArray *src = orig.count ? orig : CLDRingColorsOf(b);
            BOOL draws = src.count > 0 || b.layer.contents != nil || b.layer.borderWidth > 0.1;
            if (!draws) continue;                       // a border view TikTok is not drawing in
            lead = b;
            anyRing = YES;
            if (src.count && !CLDColorsAreGrey(src)) anyColour = YES;
        }
    }
    // Feed / comments: once you watch a story TikTok hides BOTH border views (owner 0.28: "the
    // ring disappears instead of turning grey"). A hidden ring of an author whose story you
    // opened within 24 h (the view event, CLDStoryNoteWatched) is drawn grey. Nobody else's:
    // the 0.22–0.26 phantoms came from guessing "watched" without a real view.
    static Class borderCls;
    if (!borderCls) borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (usable && !anyRing && borderCls && [container isKindOfClass:borderCls] &&
        CLDStoryWasWatched(CLDStoryUID(CLDStoryUser(container)))) {
        anyRing = YES;   // grey, no stock lead
    }
    BOOL colour = anyRing && anyColour;     // unviewed story → accent-tone ring
    BOOL watched = anyRing && !anyColour;   // a visible but grey / plain ring, or a story you opened → grey
    if (usable) {
        // Separate budgets: in 0.32 the feed used up all 40 lines and the inbox logged nothing.
        static int loggedFeed, loggedList;
        BOOL feed = [container isKindOfClass:NSClassFromString(@"TTKStoryBorderView")];
        int *logged = feed ? &loggedFeed : &loggedList;
        if (anyRing && *logged < 20) {
            (*logged)++;
            CLDLog(@"story ring: %@ ring=%d colour=%d → %@", feed ? @"feed" : @"list",
                   anyRing, anyColour, watched ? @"серое" : colour ? @"акцент" : @"нет");
        }
    }
    if (watched) {
        id grey = (__bridge id)[UIColor colorWithWhite:0.62 alpha:0.9].CGColor;
        cols = @[ grey, grey ];
    } else if (colour) {
        UIColor *acc = CLDTheme.shared.accentBright;
        CGFloat h = 0, sat = 0, br = 0, a = 1;
        [acc getHue:&h saturation:&sat brightness:&br alpha:&a];
        UIColor *acc2 = [UIColor colorWithHue:fmod(h + 0.08, 1.0) saturation:sat brightness:MIN(1, br * 1.1) alpha:a];
        cols = @[ (__bridge id)acc.CGColor, (__bridge id)acc2.CGColor ];
    }
    BOOL on = anyRing && cols.count > 0;
    // 0.84 (owner's photo 7: a grey ring across the whole video): TikTok blows the story avatar up
    // into the story while opening it, and the ring followed that container. No ring on anything
    // bigger than an avatar.
    if (sz.width > 170 || sz.height > 170 || [container convertRect:container.bounds toView:nil].size.width > 170) on = NO;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *b in borders) CLDBlankBorder(b, on);
    if (!on) {
        [g removeFromSuperlayer];
        objc_setAssociatedObject(container, kRingLayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [CATransaction commit];
        return;
    }
    if (!g) {
        g = [CAGradientLayer layer];
        g.name = @"cld.ring";
        g.startPoint = CGPointMake(0, 0);
        g.endPoint = CGPointMake(1, 1);
        CAShapeLayer *m = [CAShapeLayer layer];
        m.fillColor = UIColor.clearColor.CGColor;
        m.strokeColor = UIColor.blackColor.CGColor;
        g.mask = m;
        objc_setAssociatedObject(container, kRingLayerKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [container.layer addSublayer:g];   // (re)attach on top of the now-blank border views
    CGFloat wdt = 0;
    if (watched && !lead) wdt = [CLDKV(container, @"inactiveBorderWidth") doubleValue] ?: [CLDKV(container, @"borderWidth") doubleValue];
    if (wdt <= 0 || wdt > sz.width / 4) wdt = lead ? CLDRingWidthOf(lead) : MAX(1.5, round(sz.width * 0.03 * 2) / 2);
    // Where TikTok actually draws its ring (0.42, owner's photo 11: on the own profile the ring
    // container is bigger than the avatar and the ring, drawn over the container's bounds, came
    // out oversized and off to the top-left). The live border's own rect, when it is a square.
    CGRect rf = container.bounds;
    if (lead) {
        CGRect lr = [lead convertRect:lead.bounds toView:container];
        if (lr.size.width > 8 && fabs(lr.size.width - lr.size.height) < 2) rf = lr;
    }
    if (wdt > rf.size.width / 4) wdt = MAX(1.5, round(rf.size.width * 0.03 * 2) / 2);
    // 0.55 (owner's photo, feed side bar): the ring came out huge — the width read from TikTok's
    // border view (its ring plus the gap, up to a third of the avatar) was taken as the stroke.
    // A story ring is thin: at most 6 % of the avatar, never under 1.5 pt.
    wdt = MIN(wdt, MAX(1.5, round(rf.size.width * 0.06 * 2) / 2));
    g.frame = rf;
    g.opacity = lead ? lead.alpha : 1;
    g.colors = cols.count == 1 ? @[cols[0], cols[0]] : cols;
    CAShapeLayer *m = (CAShapeLayer *)g.mask;
    m.frame = g.bounds;
    m.lineWidth = wdt;
    CGRect ringRect = CGRectInset(CGRectMake(0, 0, rf.size.width, rf.size.height), wdt / 2, wdt / 2);
    m.path = (gEnabled && gShape != 0 ? CLDAvatarPath(ringRect) : [UIBezierPath bezierPathWithOvalInRect:ringRect]).CGPath;
    [CATransaction commit];
    CLDSpinOn(m, g);   // the ring's mask: on the ring layer's clock (TikTok shifts its ring view's time)
    CLDTouch(container);
    // The ring is wider than the picture: no shape mask of ours on a view above may cut it
    // (a stale one from a reused row's earlier layout, see CLDShapeAvatarEx).
    UIView *up = container.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        if (!objc_getAssociatedObject(up, kMaskKey)) continue;
        CGRect r = [container convertRect:container.bounds toView:up];
        if (!CGRectContainsRect(CGRectInset(up.bounds, -0.5, -0.5), r)) {
            CLDSetMask(up, NO);
            static int logged;
            if (logged++ < 6) CLDLog(@"story ring: removed a stale shape mask above the ring (%@ %.0fx%.0f)",
                                     NSStringFromClass(up.class), up.bounds.size.width, up.bounds.size.height);
        }
    }
}

// Every feed / comment story ring on screen re-decides (after a story view).
static void CLDRefreshStoryRings(void) {
    Class borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (!borderCls) return;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:w];
            for (int d = 0; d < 40 && level.count; d++) {
                NSMutableArray *next = [NSMutableArray array];
                for (UIView *v in level) {
                    if ([v isKindOfClass:borderCls]) { @try { CLDShapeContainerRing(v); } @catch (__unused NSException *e) {} continue; }
                    if (!v.hidden) [next addObjectsFromArray:v.subviews];
                }
                level = next;
            }
        }
    }
}

// A border view asks its container to re-shape (colours / visibility just changed).
static void CLDShapeRingBorder(UIView *borderOrContainer) {
    if (![borderOrContainer isKindOfClass:UIView.class]) return;
    UIView *container = CLDRingBorders(borderOrContainer).count ? borderOrContainer : borderOrContainer.superview;
    if (container) CLDShapeContainerRing(container);
}


void CLDRingNoteOriginal(UIView *border, NSArray *colors) {
    if ([border isKindOfClass:UIView.class]) objc_setAssociatedObject(border, kRingOrigKey, CLDCGColors(colors), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void CLDRingNoteColors(UIView *border, NSArray *colors) {
    if (![border isKindOfClass:UIView.class]) return;
    objc_setAssociatedObject(border, kRingColorsKey, CLDCGColors(colors), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try { if (border.superview) CLDShapeContainerRing(border.superview); } @catch (__unused NSException *e) {}
}

%hook TTKAvatarRingView
- (void)setHidden:(BOOL)hidden {
    %orig;
    if (hidden) return;
    @try { CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    @try { if (((UIView *)self).window) CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setBorderWidth:(CGFloat)w forBorderView:(id)view {
    %orig;
    if ([view isKindOfClass:UIView.class]) objc_setAssociatedObject(view, kRingWidthKey, @(w), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)layoutSubviews {
    %orig;
    @try {
        // Lists / inbox use commonColorBorder + backgroundColorBorder; the skylight stories
        // put the gradient border views directly on the ring view — both are this container.
        CLDShapeContainerRing((UIView *)self);
        for (NSString *k in @[@"commonColorBorder", @"backgroundColorBorder"]) CLDShapeRingBorder(CLDKV(self, k));
    } @catch (__unused NSException *e) {}
}
%end

// The feed side bar's story ring.
// Story state changed (watched, new story): the ring is re-decided, grey ring included.
%hook TTKStoryAvatarView
- (void)p_refreshUIForStateChange {
    %orig;
    @try { CLDShapeContainerRing(CLDKV(self, @"border")); } @catch (__unused NSException *e) {}
}
%end

%hook TTKStoryBorderView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

// A ring view of a story avatar (feed side bar, inbox, lists), not some other gradient frame.
static BOOL CLDIsStoryRing(UIView *v) {
    static Class storyBorder, avatarRing;
    if (!storyBorder) storyBorder = NSClassFromString(@"TTKStoryBorderView");
    if (!avatarRing) avatarRing = NSClassFromString(@"TTKAvatarRingView");
    UIView *s = v.superview;
    return objc_getAssociatedObject(s, kRingLayerKey) || (storyBorder && [s isKindOfClass:storyBorder]) ||
           (avatarRing && [s isKindOfClass:avatarRing]);
}

// Its gradient views re-colour / show / hide on their own (viewed state, loading). The
// colours arrive through -setColors: with no layout pass after it (the stored stale ones
// are dropped then), so each of these re-draws our ring.
%hook AWEGradientBorderView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDIsStoryRing((UIView *)self)) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { if (objc_getAssociatedObject(self, kRingLayerKey) || (hidden == NO && CLDIsStoryRing((UIView *)self))) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setColors:(NSArray *)colors {
    %orig;
    @try {
        objc_setAssociatedObject(self, kRingColorsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (CLDIsStoryRing((UIView *)self)) CLDShapeRingBorder((UIView *)self);
    } @catch (__unused NSException *e) {}
}
%end

// The story gradient (unwatched: colourful, watched: grey) — the circle 0.11 left standing
// beside the shaped ring in the inbox, and the only ring of the feed's side bar.
%hook TTKStoryGradientBorderView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setColors:(NSArray *)colors {
    %orig;
    @try {
        objc_setAssociatedObject(self, kRingColorsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDShapeRingBorder((UIView *)self);
    } @catch (__unused NSException *e) {}
}
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    @try { if (objc_getAssociatedObject(self, kRingLayerKey)) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

// The repost bubble's avatars ("Скажите что-нибудь" / "Репост подписчикам", owner 0.20): each
// picture sits in a same-size masking wrapper of the stack.
%hook _TtC16TikTokRepostImpl24RepostStackedAvatarsView
- (void)layoutSubviews {
    %orig;
    @try {
        for (UIView *wrap in ((UIView *)self).subviews) {
            UIImageView *iv = CLDFindImageView(wrap, 2);
            if (iv && iv.bounds.size.width >= 12) CLDShapeAvatar(wrap, iv, nil);
        }
    } @catch (__unused NSException *e) {}
}
%end

// 2.1.1 version gate: a revoked version installs none of these hooks (explicit %ctor instead of Logos auto-init).

// 2.1.52 (owner's video 2: «после выхода из истории аватарка становится квадратной»): the story viewer's closing transition
// puts the profile's avatar back without its mask. When a profile comes back on screen its avatars are shaped again
// (right away and once the transition has settled).
static void CLDReshapeSoon(UIView *root) {
    if (!gEnabled || !root) return;
    __weak UIView *wr = root;
    for (NSNumber *d in @[@0.05, @0.45])
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (wr.window) CLDRelayout(wr); });
}
%hook TTKProfileHomeViewController
- (void)viewDidAppear:(BOOL)a { %orig; @try { CLDReshapeSoon(((UIViewController *)self).view); } @catch (__unused NSException *e) {} }
%end
%hook TTKProfileOtherViewController
- (void)viewDidAppear:(BOOL)a { %orig; @try { CLDReshapeSoon(((UIViewController *)self).view); } @catch (__unused NSException *e) {} }
%end

// 2.1.48 (owner: «в «Активность», если написано, что несколько человек лайкнуло, форма аватара не применяется на них»): the
// notices' stacked avatars (TikTokNoticeImpl.MultipleAvatarView) are plain image views; each gets the shape.
%hook _TtC16TikTokNoticeImpl18MultipleAvatarView
- (void)layoutSubviews {
    %orig;
    @try {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:((UIView *)self).subviews];
        for (int n = 0; q.count && n < 40; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            CGSize b = v.bounds.size;
            if ([v isKindOfClass:UIImageView.class] && b.width >= 14 && fabs(b.width - b.height) < 2) CLDShapeAvatar(v.superview ?: v, v, nil);
            else [q addObjectsFromArray:v.subviews];
        }
    } @catch (__unused NSException *e) {}
}
%end

// 2.1.48 (owner: «после нажатия на аватарку в своём профиле там не отображается рамка, а также она становится квадратной»;
// «когда зажимаешь в профиле аватарку, там должна быть кнопка «Скачать», по ней скачивается фото аватара»). TikTok's own
// avatar viewer (TTKEnlargeAvatarViewController): the picture gets the mod's shape and frame like any avatar, the frame is
// kept although the picture is big, and a «Скачать фото» pill under it saves the largest avatar picture to Photos.
static NSString *CLDLargestAvatarURL(id user) {
    for (NSString *k in @[@"avatarLarger", @"avatar1080x1080", @"avatar720x720", @"avatarMedium", @"avatarThumb"]) {
        id m = CLDKV(user, k);
        for (NSString *lk in @[@"originURLList", @"URLList", @"urlList"]) {
            id list = CLDKV(m, lk);
            if ([list isKindOfClass:NSArray.class]) for (id u in list) if ([u isKindOfClass:NSString.class] && [u hasPrefix:@"http"]) return u;
        }
    }
    return nil;
}
@interface CLDAvatarSaver : NSObject
@end
@implementation CLDAvatarSaver
+ (void)save:(UIButton *)b {
    UIViewController *vc = (UIViewController *)objc_getAssociatedObject(b, @selector(save:));
    id user = CLDKV(vc, @"user");
    NSString *url = user ? CLDLargestAvatarURL(user) : nil;
    UIImageView *iv = CLDKV(vc, @"avatarImageView");
    void (^store)(UIImage *) = ^(UIImage *img) {
        if (!img) { [b setTitle:CLDL(@"Не получилось") forState:UIControlStateNormal]; return; }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil);
        [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        [b setTitle:CLDL(@"Сохранено в «Фото»") forState:UIControlStateNormal];
    };
    [b setTitle:CLDL(@"Сохраняю…") forState:UIControlStateNormal];
    if (!url) { store([iv isKindOfClass:UIImageView.class] ? iv.image : nil); return; }
    [[NSURLSession.sharedSession dataTaskWithURL:[NSURL URLWithString:url] completionHandler:^(NSData *d, __unused NSURLResponse *r, __unused NSError *e) {
        UIImage *img = d ? [UIImage imageWithData:d] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ store(img ?: ([iv isKindOfClass:UIImageView.class] ? iv.image : nil)); });
    }] resume];
}
@end
static const void *kSaveBtnKey = &kSaveBtnKey;
%hook TTKEnlargeAvatarViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try {
        UIViewController *vc = (UIViewController *)self;
        UIView *iv = CLDKV(self, @"avatarImageView");
        if (![iv isKindOfClass:UIView.class]) return;
        objc_setAssociatedObject(iv, kEnlargeKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        id user = CLDKV(self, @"user");
        NSString *uid = user ? [UTAccount.shared uidFromUser:user] : nil;
        UIView *container = CLDKV(self, @"avatarContainerView");
        CLDShapeAvatar([container isKindOfClass:UIView.class] ? container : iv.superview, iv, uid);
        UIButton *b = objc_getAssociatedObject(self, kSaveBtnKey);
        if (!b) {
            b = [UIButton buttonWithType:UIButtonTypeSystem];
            [b setTitle:CLDL(@"Скачать фото") forState:UIControlStateNormal];
            [b setImage:[UIImage systemImageNamed:@"arrow.down.to.line"] forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
            b.tintColor = UIColor.whiteColor;
            b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.16];
            b.layer.cornerRadius = 20;
            b.layer.cornerCurve = kCACornerCurveContinuous;
            b.contentEdgeInsets = UIEdgeInsetsMake(0, 18, 0, 18);
            b.titleEdgeInsets = UIEdgeInsetsMake(0, 6, 0, -6);
            objc_setAssociatedObject(b, @selector(save:), vc, OBJC_ASSOCIATION_ASSIGN);
            [b addTarget:CLDAvatarSaver.class action:@selector(save:) forControlEvents:UIControlEventTouchUpInside];
            objc_setAssociatedObject(self, kSaveBtnKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [vc.view addSubview:b];
        }
        CGRect a = [iv convertRect:iv.bounds toView:vc.view];
        [b sizeToFit];
        CGFloat w = MAX(160, b.bounds.size.width + 12);
        b.frame = CGRectMake((vc.view.bounds.size.width - w) / 2, CGRectGetMaxY(a) + 28, w, 40);
        CLDFront(vc.view, b);
    } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
// 2.1.63 (owner, video: «при выходе из истории аватарки становятся квадратные, несмотря на форму, а потом обратно — после
// анимации выхода, где аватарка обратно летит в человека»): the flight is not the avatar itself but copies TikTok makes
// for it — the avatar's snapshot, an offscreen snapshot of the ring-only badge, the inner border placeholder. Our avatar
// has TikTok's round clip off (the mask gives the shape), and a copy without that mask is a bare square. Each copy gets
// the avatar's shape as it is made, and the real avatars get their mask again when the flight ends.
static void CLDShapeFlying(id x) {
    if (![x isKindOfClass:UIView.class] || !CLDActive() || gShape == 0) return;
    UIView *v = x;
    CGSize s = v.bounds.size;
    if (s.width < 12 || fabs(s.width - s.height) > 3) return;
    CLDSetMask(v, YES);
}
static void CLDReshapeUnder(id x) {
    if (![x isKindOfClass:UIView.class] || !CLDActive() || gShape == 0) return;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:x];
    for (int n = 0; q.count && n < 200; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (objc_getAssociatedObject(v, kMaskKey)) CLDSetMask(v, YES);
        [q addObjectsFromArray:v.subviews];
    }
}
%group StoryFly
%hook AWEStoryEntranceInteractiveShrinkTransition
- (void)setAvatarStartSnapShot:(UIView *)v { %orig; @try { CLDShapeFlying(v); } @catch (__unused NSException *e) {} }
- (void)installRingOnlyAvatarInnerBorderPlaceholderForView:(UIView *)v {
    %orig;
    @try { CLDShapeFlying(CLDSafeKV(self, @"ringOnlyAvatarBorderPlaceholder")); } @catch (__unused NSException *e) {}
}
- (void)finishAnimationWithCompletionBlock:(id)block {
    %orig;
    @try { CLDReshapeUnder(CLDSafeKV(self, @"avatarTargetView")); } @catch (__unused NSException *e) {}
}
- (void)cancelAnimationWithCompletionBlock:(id)block {
    %orig;
    @try { CLDReshapeUnder(CLDSafeKV(self, @"avatarTargetView")); } @catch (__unused NSException *e) {}
}
%end
%end
%group StoryFlyOffscreen
%hook AWEStoryEntranceShrinkTransition
- (id)ringOnlyOffscreenSnapshotForView:(UIView *)v {
    id r = %orig;
    @try { CLDShapeFlying(r); } @catch (__unused NSException *e) {}
    return r;
}
%end
%end
%group StoryFlySkylight
%hook TTKStorySkylightInteractiveShrinkTransition
- (void)setAvatarSnapshot:(UIView *)v { %orig; @try { CLDShapeFlying(v); } @catch (__unused NSException *e) {} }
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    %init;
    if (objc_getClass("AWEStoryEntranceInteractiveShrinkTransition")) %init(StoryFly);
    if (objc_getClass("AWEStoryEntranceShrinkTransition")) %init(StoryFlyOffscreen);
    if (objc_getClass("TTKStorySkylightInteractiveShrinkTransition")) %init(StoryFlySkylight);
}
