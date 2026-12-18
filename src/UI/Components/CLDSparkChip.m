// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import "CLDSparkChip.h"
#import "CLDTheme.h"
#import "CLDShapes.h"

// A row's icon chip (0.85: per design system — the frame never changes):
//  Material 3   — the accent «spark» shape (as before);
//  Liquid Glass — a round accent-tinted lens with a light rim, white glyph;
//  Nothing UI   — no fill: a hairline ring, a monochrome glyph.
// Build the outline in a unit square, then fit it inside the row chip.
static UIBezierPath *UTMaterialOutline(NSInteger kind, CGRect rect) {
    if (kind == 6 || kind == 7) {
        CGFloat radius = rect.size.width * (kind == 6 ? .28 : .48);
        UIRectCorner corners = kind == 6 ? UIRectCornerAllCorners :
            (UIRectCornerTopLeft | UIRectCornerBottomRight);
        return [UIBezierPath bezierPathWithRoundedRect:rect byRoundingCorners:corners
                                          cornerRadii:CGSizeMake(radius,radius)];
    }
    // Rounded triangle, pentagon, hexagon, diamond, four-point spark,
    // star, three-petal bloom, flower, sunburst.
    static const NSInteger sides[] = {3,5,6,4,4,5,3,5,10};
    static const CGFloat valleys[] = {1,1,1,1,.41,.58,.55,.63,.74};
    static const CGFloat rounding[] = {.25,.23,.22,.19,.16,.17,.43,.42,.23};
    NSInteger index = kind - 8;
    NSInteger count = sides[index] * (valleys[index] < 1 ? 2 : 1);
    CGPoint points[20];
    for (NSInteger i=0; i<count; i++) {
        CGFloat theta = i * 2 * M_PI / count - M_PI_2;
        CGFloat radius = i % 2 ? valleys[index] : 1;
        points[i] = CGPointMake(cos(theta)*radius, sin(theta)*radius);
    }
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGFloat t = rounding[index];
    for (NSInteger i=0; i<count; i++) {
        CGPoint a = points[(i+count-1)%count], b = points[i], c = points[(i+1)%count];
        CGPoint start = CGPointMake(b.x+t*(a.x-b.x),b.y+t*(a.y-b.y));
        CGPoint end = CGPointMake(b.x+t*(c.x-b.x),b.y+t*(c.y-b.y));
        if (i) [path addLineToPoint:start]; else [path moveToPoint:start];
        [path addQuadCurveToPoint:end controlPoint:b];
    }
    [path closePath];
    CGRect box = CGPathGetPathBoundingBox(path.CGPath);
    CGFloat scale = MIN(rect.size.width/box.size.width,rect.size.height/box.size.height);
    [path applyTransform:CGAffineTransformMake(scale,0,0,scale,
        CGRectGetMidX(rect)-scale*CGRectGetMidX(box),CGRectGetMidY(rect)-scale*CGRectGetMidY(box))];
    return path;
}

@implementation CLDSparkChip {
    CAShapeLayer *_mask;
    CAShapeLayer *_ring;
    UIImageView *_glyph;
}
@synthesize glyph = _glyph;

- (instancetype)initWithSymbol:(NSString *)symbol soft:(BOOL)soft {
    if ((self = [super initWithFrame:CGRectZero])) {
        _soft = soft;
        _mask = [CAShapeLayer layer];
        self.layer.mask = _mask;
        _ring = [CAShapeLayer layer];
        _ring.fillColor = UIColor.clearColor.CGColor;
        _ring.name = @"cld.chipRing";
        [self.layer addSublayer:_ring];
        _glyph = [[UIImageView alloc] init];
        _glyph.contentMode = UIViewContentModeScaleAspectFit;
        _glyph.image = [UIImage systemImageNamed:symbol ?: @"circle"];
        [self addSubview:_glyph];
        [self applyTheme];
        // 2.1.45 (owner: «формы Material 3 в меню мода часто не под цвет акцента»): the shape took the accent once, when its
        // row was made; a new accent (or the adaptive interface's live one) left it in the old colour. It follows now.
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applyTheme) name:@"CLDSettingsDidChangeNotification" object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applyTheme) name:@"CLDAdaptiveDidChangeNotification" object:nil];
    }
    return self;
}

- (void)setSoft:(BOOL)soft { _soft = soft; [self applyTheme]; }
- (void)setShapeKind:(NSInteger)k { _shapeKind = k; [self setNeedsLayout]; }

- (void)applyTheme {
    CLDTheme *t = CLDTheme.shared;
    switch (t.design) {
        case CLDDesignGlass:
            self.backgroundColor = [t.accentBright colorWithAlphaComponent:_soft ? 0.22 : 0.42];
            _glyph.tintColor = UIColor.whiteColor;
            _ring.strokeColor = [UIColor colorWithWhite:1 alpha:0.35].CGColor;
            _ring.lineWidth = 1;
            break;
        case CLDDesignNothing:
            self.backgroundColor = _soft ? UIColor.clearColor : [t.textPrimary colorWithAlphaComponent:0.06];
            _glyph.tintColor = t.textPrimary;
            _ring.strokeColor = t.hairline.CGColor;
            _ring.lineWidth = 1.2;
            break;
        default:
            self.backgroundColor = _soft ? [t.accentBright colorWithAlphaComponent:0.32] : t.accentBright;
            _glyph.tintColor     = _soft ?  t.accentBright : t.accentPillFg;
            _ring.lineWidth = 0;
            _ring.strokeColor = UIColor.clearColor.CGColor;
            break;
    }
    [self setNeedsLayout];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window) [self applyTheme];   // a row kept from before shows the accent of now
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CLDDesign d = CLDTheme.shared.design;
    UIBezierPath *shape = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds, 2, 2)];
    if (d == CLDDesignMaterial) {
        // 2.1.8 (owner: «в меню мода иконки разделов обрезаются, формы Material 3 обрезаются»): the shapes keep 1.5 pt
        // off the chip's edge (a parent's clip no longer shaves the lobes), the deep four-lobe one is shallower, and the
        // glyph below fits inside the shape's inner circle.
        static const NSInteger lobes[] = { 8, 9, 4, 8, 6, 12 };
        static const CGFloat amps[] = { 0.09, 0.06, 0.11, 0.08, 0.09, 0.045 };
        NSInteger k = _shapeKind >= 0 && _shapeKind <= UTMaterialRowShapeCount ? _shapeKind : 0;
        CGRect r = CGRectInset(self.bounds, 1.5, 1.5);
        shape = k >= 6 ? UTMaterialOutline(k,r) : k == 0 ? [CLDShapes chipSparkInRect:r] : [CLDShapes sparkPathInRect:r lobes:lobes[k] amplitude:amps[k]];
    }
    _mask.path = shape.CGPath;
    _ring.frame = self.bounds;
    _ring.path = d == CLDDesignMaterial ? nil : [UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds, 2.6, 2.6)].CGPath;
    CGFloat g = self.bounds.size.width * (d == CLDDesignNothing ? 0.44 : d == CLDDesignMaterial ? 0.42 : 0.5);
    _glyph.frame = CGRectMake((self.bounds.size.width - g) / 2, (self.bounds.size.height - g) / 2, g, g);
}
@end
