// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "CLDMorphLoader.h"

#import "UnityTokMotion.h"
#import "CLDSettings.h"

@interface CLDMorphLoader () <UnityTokMotionTarget>
@end
@implementation CLDMorphLoader {
    NSArray<CAShapeLayer *> *_faces;
    CAShapeLayer *_orbit;
    BOOL _active;
    NSInteger _style;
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
        _orbit.strokeEnd = 0.14;
        _orbit.name=@"cld.UnityTok.orbit";
        [self.layer addSublayer:_orbit];
        NSMutableArray *layers = [NSMutableArray arrayWithCapacity:3];
        for (NSInteger i = 0; i < 3; i++) {
            CAShapeLayer *face = [CAShapeLayer layer];
            [self.layer addSublayer:face];
            [layers addObject:face];
        }
        _faces = layers;
        for (NSString *event in @[CLDSettingsDidChangeNotification,UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification]) {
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
    UIBezierPath *path=[UIBezierPath bezierPath];
    for(int i=0;i<2;i++){
        [path addArcWithCenter:center radius:size*.44 startAngle:-M_PI_2 endAngle:M_PI*1.5 clockwise:YES];
    }
    _style=[CLDSettings.shared integerForKey:@"loader.style"];
    if(_style<0 || _style>2)_style=0;
    for(CAShapeLayer *face in _faces)face.hidden=_style==1;
    _orbit.transform=CATransform3DIdentity;
    _orbit.lineJoin=kCALineJoinRound;
    if(_style==2){
        path=[UIBezierPath bezierPath];
        for(int i=0;i<180;i++){
            CGFloat a=i*M_PI/90, radius=size*(.408+.046*cos(7*a));
            CGPoint p=CGPointMake(center.x+radius*cos(a),center.y+radius*sin(a));
            if(i)[path addLineToPoint:p];else [path moveToPoint:p];
        }
        [path closePath];
    }
    _orbit.path=path.CGPath;
    [self unityTokFrame:CACurrentMediaTime()];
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

- (void)unityTokFrame:(CFTimeInterval)time {
    CGFloat phase=fmod(time,1.15)/1.15;
    if(_style==1){
        CGFloat size=MIN(self.bounds.size.width,self.bounds.size.height);
        UIBezierPath *wave=[UIBezierPath bezierPath];
        for(int j=0;j<=64;j++){
            CGFloat x=j/64.;
            CGPoint p=CGPointMake(CGRectGetMidX(_orbit.bounds)+size*.89*(x-.5),CGRectGetMidY(_orbit.bounds)+size*.16*sin(2*M_PI*(2*x-phase))*sin(M_PI*x));
            if(j)[wave addLineToPoint:p];else [wave moveToPoint:p];
        }
        _orbit.path=wave.CGPath;_orbit.strokeStart=0;_orbit.strokeEnd=1;
        return;
    }
    if(_style==2){
        _orbit.strokeStart=0;_orbit.strokeEnd=1;
        _orbit.transform=CATransform3DMakeRotation(phase*2*M_PI,0,0,1);
    }else{
    _orbit.strokeStart=phase*.5;
    _orbit.strokeEnd=phase*.5+.15+.04*sin(phase*2*M_PI);
    }
    for (NSUInteger i=0;i<_faces.count;i++)
        _faces[i].opacity=.84+.16*cos(phase*2*M_PI-i*2*M_PI/3);
}
- (void)utLoaderState:(NSNotification *)note {
    [self setNeedsLayout];
    BOOL active=_active && !CLDPerfMode() && self.window && ![note.name isEqualToString:UIApplicationWillResignActiveNotification] &&
        UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground;
    [UnityTokMotion observe:self active:active];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self utLoaderState:nil];
}
- (void)startAnimating {
    self.hidden=NO;
    if(_active)return;
    _active=YES;
    [self utLoaderState:nil];
}
- (void)stopAnimating {
    self.hidden=YES;
    if(!_active)return;
    _active=NO;
    [UnityTokMotion observe:self active:NO];
}
@end
