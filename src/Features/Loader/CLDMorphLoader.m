// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "CLDMorphLoader.h"

@interface CLDMorphLoader ()
- (void)utDrawOrbit:(CFTimeInterval)time;
@end

// One clock for visible loaders. Never retain a recycled TikTok view.
@interface UTOrbitClock : NSObject
@end
static NSHashTable<CLDMorphLoader *> *utSpinners;
static CADisplayLink *utOrbitLink;
@implementation UTOrbitClock
+ (void)tick:(CADisplayLink *)link {
    if (!utSpinners.count) {
        [link invalidate];
        utOrbitLink=nil;
        return;
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CLDMorphLoader *loader in utSpinners) {
        if (!loader.hidden && !loader.superview.hidden && loader.window)
            [loader utDrawOrbit:link.timestamp];
    }
    [CATransaction commit];
}
@end

@implementation CLDMorphLoader {
    NSArray<CAShapeLayer *> *_faces;
    CAShapeLayer *_orbit;
    BOOL _active;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.hidden = YES;
        self.accessibilityLabel = @"Загрузка";
        self.isAccessibilityElement = YES;
        _orbit = [CAShapeLayer layer];
        _orbit.fillColor = UIColor.clearColor.CGColor;
        _orbit.lineWidth = 1.5;
        _orbit.lineCap = kCALineCapRound;
        _orbit.strokeEnd = 0.28;
        [self.layer addSublayer:_orbit];
        NSMutableArray *layers = [NSMutableArray arrayWithCapacity:3];
        for (NSInteger i = 0; i < 3; i++) {
            CAShapeLayer *face = [CAShapeLayer layer];
            [self.layer addSublayer:face];
            [layers addObject:face];
        }
        _faces = layers;
        for (NSString *event in @[UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification,UIAccessibilityReduceMotionStatusDidChangeNotification]) {
            [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(utLoaderState:) name:event object:nil];
        }
        [self refreshColor];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat size = MIN(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds));
    if (size <= 0) return;
    CGFloat scale = size * 0.56 / 215;
    CGPoint origin = CGPointMake(CGRectGetMidX(self.bounds) - 191 * scale / 2, CGRectGetMidY(self.bounds) - 215 * scale / 2);
    const CGPoint points[][10] = {
        {{0,51},{87,0},{87,37},{51,63},{95,93},{140,63},{104,37},{104,0},{191,51},{95,106}},
        {{0,51},{95,106},{95,215},{10,166},{35,151},{78,176},{78,115},{34,90},{34,137},{0,156}},
        {{95,106},{191,51},{191,156},{158,137},{158,90},{113,115},{113,176},{157,151},{181,166},{95,215}},
    };
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (NSUInteger i = 0; i < _faces.count; i++) {
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSUInteger j = 0; j < 10; j++) {
            CGPoint point = CGPointMake(origin.x + points[i][j].x * scale, origin.y + points[i][j].y * scale);
            if (j == 0) [path moveToPoint:point]; else [path addLineToPoint:point];
        }
        [path closePath];
        _faces[i].path = path.CGPath;
    }
    _orbit.bounds = (CGRect){CGPointZero,self.bounds.size};
    _orbit.position = CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
    _orbit.lineWidth = MIN(2.5,MAX(1.25,size*.065));
    CGPoint center = CGPointMake(CGRectGetMidX(_orbit.bounds), CGRectGetMidY(_orbit.bounds));
    _orbit.path = [UIBezierPath bezierPathWithArcCenter:center radius:size * 0.44
                                          startAngle:-M_PI_2 endAngle:M_PI * 1.5 clockwise:YES].CGPath;
    [CATransaction commit];
    [self refreshColor];
}

- (void)refreshColor {
    UIColor *ink = [UIColor.labelColor resolvedColorWithTraitCollection:self.traitCollection];
    _orbit.strokeColor = [ink colorWithAlphaComponent:0.9].CGColor;
    for (NSUInteger i = 0; i < _faces.count; i++) {
        _faces[i].fillColor = [ink colorWithAlphaComponent:1 - i * 0.18].CGColor;
    }
}

- (void)utDrawOrbit:(CFTimeInterval)time {
    CGFloat phase=fmod(time,1.25)*(2*M_PI/1.25);
    _orbit.transform=CATransform3DMakeRotation(phase,0,0,1);
    for (NSUInteger i=0;i<_faces.count;i++)
        _faces[i].opacity=0.84+0.16*cos(phase-i*2*M_PI/3);
}

- (void)utLoaderState:(NSNotification *)note {
    BOOL running=_active && self.window && !UIAccessibilityIsReduceMotionEnabled() &&
        ![note.name isEqualToString:UIApplicationWillResignActiveNotification] &&
        UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground;
    if (!running) {
        [utSpinners removeObject:self];
        if (!utSpinners.count) { [utOrbitLink invalidate]; utOrbitLink=nil; }
        [CATransaction begin];[CATransaction setDisableActions:YES];
        _orbit.transform=CATransform3DIdentity;
        for (CALayer *face in _faces) face.opacity=1;
        [CATransaction commit];
        return;
    }
    if (!utSpinners) utSpinners=[NSHashTable weakObjectsHashTable];
    [utSpinners addObject:self];
    if (!utOrbitLink) {
        utOrbitLink=[CADisplayLink displayLinkWithTarget:UTOrbitClock.class selector:@selector(tick:)];
        utOrbitLink.preferredFramesPerSecond=60;
        [utOrbitLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self utLoaderState:nil];
}
- (void)startAnimating {
    self.hidden=NO;
    if (_active && [utSpinners containsObject:self]) return;
    _active=YES;
    [self utLoaderState:nil];
}
- (void)stopAnimating {
    self.hidden=YES;
    if (!_active) return;
    _active=NO;
    [self utLoaderState:nil];
}
@end
