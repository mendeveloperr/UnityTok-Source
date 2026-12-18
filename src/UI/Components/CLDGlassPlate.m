// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import "CLDGlassPlate.h"
#import "CLDTheme.h"
#import <objc/message.h>

@interface CLDGlassBackdrop : UIView
@end
@implementation CLDGlassBackdrop
+ (Class)layerClass { return NSClassFromString(@"CABackdropLayer") ?: CALayer.class; }
@end

@implementation CLDGlassPlate {
    CLDGlassBackdrop *_backdrop;
    UIView *_tint;
    CAGradientLayer *_rim;
    CAShapeLayer *_rimMask, *_clip;
    CGSize _laidFor;
    UIBezierPath *_laidShape;
    CGFloat _laidRadius;
}

- (instancetype)initWithGroup:(NSString *)group {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _tintAlpha = 0x2E / 255.0;
        _backdrop = [CLDGlassBackdrop new];
        _backdrop.userInteractionEnabled = NO;
        Class bd = NSClassFromString(@"CABackdropLayer"), F = NSClassFromString(@"CAFilter");
        SEL make = NSSelectorFromString(@"filterWithType:");
        if (bd && F && [_backdrop.layer isKindOfClass:bd] && [F respondsToSelector:make]) {
            @try {
                id blur = ((id (*)(id, SEL, id))objc_msgSend)(F, make, @"gaussianBlur");
                [blur setValue:@2.3 forKey:@"inputRadius"];   // the tab bar's light blur
                [blur setValue:@YES forKey:@"inputNormalizeEdges"];
                if (blur) _backdrop.layer.filters = @[blur];
                [_backdrop.layer setValue:@0.25 forKey:@"scale"];
                if (group.length) [_backdrop.layer setValue:group forKey:@"groupName"];
            } @catch (__unused NSException *e) {}
        }
        [self addSubview:_backdrop];
        _tint = [UIView new];
        _tint.userInteractionEnabled = NO;
        [self addSubview:_tint];
        _rim = [CAGradientLayer layer];
        _rim.startPoint = CGPointMake(0, 0);
        _rim.endPoint = CGPointMake(1, 1);
        // 2.1.55 (owner: «стекло со странными острыми рамками»): the rim was a bright 55 % white hairline, half of it cut by the
        // clip, which read as a sharp frame. It is a soft 1 pt light now (at most 20 %), and on iOS 26+ (the system draws its
        // own edge light on glass) there is none.
        _rim.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.20].CGColor, (id)[UIColor colorWithWhite:1 alpha:0.03].CGColor,
                        (id)[UIColor colorWithWhite:1 alpha:0.10].CGColor];
        _rimMask = [CAShapeLayer layer];
        _rimMask.fillColor = UIColor.clearColor.CGColor;
        _rimMask.strokeColor = UIColor.blackColor.CGColor;
        _rimMask.lineWidth = 2;   // half of it inside the clip: 1 pt seen
        if (CLDTheme.hasNativeGlass) { _rimOff = YES; _rim.hidden = YES; }
        _rim.mask = _rimMask;
        [self.layer addSublayer:_rim];
        [self paintTint];
    }
    return self;
}
- (void)paintTint {
    _tint.backgroundColor = [(_lightUI ? [UIColor colorWithWhite:0.93 alpha:1] : [UIColor colorWithWhite:0.07 alpha:1]) colorWithAlphaComponent:_tintAlpha];
}
- (void)setTintAlpha:(CGFloat)a { _tintAlpha = a; [self paintTint]; }
- (void)setLightUI:(BOOL)l { _lightUI = l; [self paintTint]; }
- (void)setRimOff:(BOOL)off { _rimOff = off; _rim.hidden = off; }
- (void)setRadius:(CGFloat)r { _radius = r; if (!_shape) self.layer.cornerRadius = r; [self setNeedsLayout]; }
- (void)setShape:(UIBezierPath *)shape {
    if (shape == _shape || [shape isEqual:_shape]) return;
    _shape = [shape copy];
    if (_shape) {
        self.layer.cornerRadius = 0;
        if (!_clip) _clip = [CAShapeLayer layer];
        self.layer.mask = _clip;
    } else {
        self.layer.mask = nil;
        self.layer.cornerRadius = _radius;
    }
    _laidFor = CGSizeZero;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    if (CGSizeEqualToSize(b.size, _laidFor) && fabs(_laidRadius - _radius) < 0.01 && _laidShape == _shape) return;   // nothing moved inside
    _laidFor = b.size;
    _laidRadius = _radius;
    _laidShape = _shape;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _backdrop.frame = b;
    _tint.frame = b;
    _rim.frame = b;
    _rimMask.frame = b;
    if (_shape) {
        _clip.frame = b;
        _clip.path = _shape.CGPath;
        _rimMask.path = _shape.CGPath;   // stroked on the outline; the outer half is clipped away
        _rimMask.lineWidth = 1.6;
    } else {
        CGFloat r = MIN(_radius, MIN(b.size.width, b.size.height) / 2);
        _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(b, 0.4, 0.4) cornerRadius:MAX(0, r - 0.4)].CGPath;
        _rimMask.lineWidth = 0.8;
    }
    [CATransaction commit];
}
@end
