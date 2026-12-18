// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import <objc/runtime.h>
#import "CLDSurfaceView.h"
#import "CLDTheme.h"
#import "CLDGlassPlate.h"

// A card of the mod's UI in the design system chosen (0.85):
//  Material 3   — a tonal accent fill (the look up to 0.84, unchanged);
//  Liquid Glass — no fill at all: a glass material (Apple's UIGlassEffect on iOS 26+, the system's live
//                 thin material before) shows what is behind it, with a specular rim — light on the
//                 top-left edge, fading round the card — so it reads as a lens, not a grey plate;
//  Nothing UI   — a flat monochrome card, a 1 px hairline, no shadow, tighter corners.
// Only the look: the card's frame and its content never move.
@implementation CLDSurfaceView {
    UIView *_content;
    UIVisualEffectView *_glass;
    CAGradientLayer *_glassFill;   // 2.1.9: the light card's veil (no backdrop)
    CLDGlassPlate *_plate;         // 2.1.48: the light card's glass (shared capture)
    CAGradientLayer *_rim;
    CAShapeLayer *_rimMask;
    NSInteger _builtFor;
}
@synthesize contentView = _content;

- (instancetype)initWithRadius:(CGFloat)radius {
    if ((self = [super initWithFrame:CGRectZero])) {
        _radius = radius;
        _builtFor = -1;
        _content = [[UIView alloc] init];
        _content.backgroundColor = UIColor.clearColor;
        _content.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_content];
        [NSLayoutConstraint activateConstraints:@[
            [_content.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_content.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        ]];
        [self applyTheme];
    }
    return self;
}

- (void)setRadius:(CGFloat)radius { _radius = radius; [self setNeedsLayout]; [self applyTheme]; }
- (void)setElevated:(BOOL)elevated { _elevated = elevated; [self applyTheme]; }

- (void)setLight:(BOOL)light { _light = light; [self applyTheme]; }
- (void)setBare:(BOOL)bare { _bare = bare; [self applyTheme]; }

- (void)dropGlass {
    [_plate removeFromSuperview]; _plate = nil;
    [_glassFill removeFromSuperlayer]; _glassFill = nil;
    [_glass removeFromSuperview]; _glass = nil;
    [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;
}

// 2.1.19: glass cards are rounder than the other styles' (as round as the card allows).
- (CGFloat)shownRadius {
    if(CLDTheme.shared.design==CLDDesignTikTok)return MIN(9,_radius);
    if (CLDTheme.shared.design != CLDDesignGlass) return UTCornerRadius(_radius);
    CGFloat r = _radius > 0 ? _radius + 10 : 0;
    CGFloat h = self.bounds.size.height;
    return h > 1 ? MIN(r, h / 2) : r;
}

- (void)applyTheme {
    CLDTheme *t = CLDTheme.shared;
    CLDDesign d = t.design;
    self.layer.cornerRadius = [self shownRadius];
    self.layer.cornerCurve = kCACornerCurveContinuous;
    if (d != CLDDesignGlass) [self dropGlass];
    // 2.1.38 (owner: «понижение прозрачности не должно влиять»): iOS makes Apple's glass opaque with «Понижение
    // прозрачности», so the menu's cards are the drawn veil again (2.1.36 used Apple's glass on iOS 26+).
    if (d == CLDDesignGlass && _light) {
        // 2.1.9 (owner: «очень хорошо оптимизируй жидкое стекло»): a card in a long list (the menu's sections) is
        // frosted glass drawn without sampling what is under it — a light veil, a sheen from the top left and the bright
        // rim. Over the menu's calm background it looks the same and costs nothing per frame; with real glass every
        // card re-blurred the screen under it on each frame of a scroll.
        [_glass removeFromSuperview]; _glass = nil;
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = 0;
        CGFloat ink = 1;
        [t.textPrimary getWhite:&ink alpha:NULL];
        BOOL lightUI = ink < 0.5;   // dark text: the light appearance
        // 2.1.48 (owner: «вкладкам ликвид глас в меню мода добавь тоже эффект стекла, как на таббаре, пооптимизируй
        // хорошо»): the tab bar's glass (light live blur + rim) on every card; all the menu's cards share one capture
        [_glassFill removeFromSuperlayer]; _glassFill = nil;
        if (!_plate) {
            _plate = [[CLDGlassPlate alloc] initWithGroup:@"cld.menu.glass"];
            [self insertSubview:_plate atIndex:0];
        }
        _plate.lightUI = YES;
        _plate.tintAlpha = lightUI ? 0.55 : 0.10;
        _plate.radius = [self shownRadius];
        [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;

    } else if (d == CLDDesignGlass) {
        [_glassFill removeFromSuperlayer]; _glassFill = nil;
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        if (!_glass) {
            _glass = [[UIVisualEffectView alloc] initWithEffect:[CLDTheme glassEffectTint:nil clear:NO interactive:NO]];
            _glass.userInteractionEnabled = NO;
            _glass.clipsToBounds = YES;
            _glass.layer.cornerCurve = kCACornerCurveContinuous;
            [self insertSubview:_glass atIndex:0];
        }
        [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;
        // 2.1.62 (owner: «на ликвид глас меню, которые вылазят, слишком прозрачные, и то, что на них написано, не видно»):
        // a surface that pops up over the app (a sheet, a menu) gets a dense veil of the page's colour inside its glass.
        {
            CGFloat ink = 1;
            [t.textPrimary getWhite:&ink alpha:NULL];
            BOOL lightUI = ink < 0.5;
            UIColor *veil = _elevated ? [UIColor colorWithWhite:lightUI ? 0.98 : 0.07 alpha:lightUI ? 0.74 : 0.66] : nil;
            UIColor *had = objc_getAssociatedObject(_glass, @selector(effect));
            if (!(veil == had || [veil isEqual:had])) {
                _glass.effect = [CLDTheme glassEffectTint:veil clear:NO interactive:NO];
                objc_setAssociatedObject(_glass, @selector(effect), veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        _glass.layer.cornerRadius = [self shownRadius];
        self.layer.shadowOpacity = _elevated ? 0.22 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 22;
            self.layer.shadowOffset = CGSizeMake(0, 10);
        }
    } else if (d == CLDDesignNothing) {
        self.backgroundColor = t.surface;
        self.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale * 1.5;
        self.layer.borderColor = t.hairline.CGColor;
        self.layer.shadowOpacity = _elevated ? 0.12 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 10;
            self.layer.shadowOffset = CGSizeMake(0, 4);
        }
    } else if (_bare) {
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = 0;
    } else {
        self.backgroundColor = t.surface;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = _elevated ? 0.30 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 16;
            self.layer.shadowOffset = CGSizeMake(0, 8);
        }
    }
    _builtFor = d;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_builtFor != CLDTheme.shared.design) [self applyTheme];   // the style changed while we were off screen
    CGFloat R = [self shownRadius];
    if (fabs(self.layer.cornerRadius - R) > 0.1) { self.layer.cornerRadius = R; _glass.layer.cornerRadius = R; _glassFill.cornerRadius = R; }
    if (_plate) {
        if (!CGRectEqualToRect(_plate.frame, self.bounds)) _plate.frame = self.bounds;
        if (fabs(_plate.radius - R) > 0.1) _plate.radius = R;
    }
    if (self.layer.shadowOpacity > 0)   // 2.1.9: from the outline (no offscreen pass per frame)
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:R].CGPath;
    if (_glassFill) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _glassFill.frame = self.bounds;
        _rim.frame = self.bounds;
        _rimMask.frame = self.bounds;
        _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.6, 0.6) cornerRadius:MAX(0, R - 0.6)].CGPath;
        [CATransaction commit];
    }
    if (_glass) {
        _glass.frame = self.bounds;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _rim.frame = self.bounds;
        _rimMask.frame = self.bounds;
        _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.6, 0.6) cornerRadius:MAX(0, R - 0.6)].CGPath;
        [CATransaction commit];
        [self sendSubviewToBack:_glass];
    }
    [self bringSubviewToFront:_content];
}
@end
