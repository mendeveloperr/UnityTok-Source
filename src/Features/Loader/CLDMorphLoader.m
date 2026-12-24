// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "CLDMorphLoader.h"

#import "UnityTokMotion.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "UTIndicatorMath.h"

@interface CLDMorphLoader () <UnityTokMotionTarget>
@end
@implementation CLDMorphLoader {
    CAShapeLayer *_track;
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
        _track=[CAShapeLayer layer];
        _orbit=[CAShapeLayer layer];
        for(CAShapeLayer *layer in @[_track,_orbit]){
            layer.lineCap=kCALineCapRound;
            layer.lineJoin=kCALineJoinRound;
            layer.fillColor=UIColor.clearColor.CGColor;
            [self.layer addSublayer:layer];
        }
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
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _style=[CLDSettings.shared integerForKey:@"loader.style"];
    if(_style<0 || _style>2)_style=0;
    for(CAShapeLayer *layer in @[_track,_orbit]){
        layer.transform=CATransform3DIdentity;
        layer.frame=self.bounds;
        layer.lineWidth=MAX(1.5,size*(_style==1?.067:.093));
        layer.strokeStart=0;layer.strokeEnd=1;
    }
    _track.hidden=_style==2;
    if(_style==0){
        CGRect ring=CGRectInset(_orbit.bounds,size*.087,size*.087);
        _track.path=_orbit.path=[UIBezierPath bezierPathWithOvalInRect:ring].CGPath;
    }
    [self refreshColor];
    [self unityTokFrame:CACurrentMediaTime()];
    [CATransaction commit];
}
- (void)refreshColor {
    UIColor *ink=CLDTheme.shared.accentBright ?: UIColor.labelColor;
    ink=[ink resolvedColorWithTraitCollection:self.traitCollection];
    _track.strokeColor=[ink colorWithAlphaComponent:.23].CGColor;
    _orbit.strokeColor=(_style==2?UIColor.clearColor:ink).CGColor;
    _orbit.fillColor=(_style==2?ink:UIColor.clearColor).CGColor;
}
- (void)unityTokFrame:(CFTimeInterval)time {
    CGFloat size=MIN(_orbit.bounds.size.width,_orbit.bounds.size.height);
    if(size<2)return;
    CGPoint mid=CGPointMake(CGRectGetMidX(_orbit.bounds),CGRectGetMidY(_orbit.bounds));
    if(_style==1){
        // Travelling wave, separated rounded track and terminal stop.
        CGFloat width=_orbit.bounds.size.width-_orbit.lineWidth;
        CGFloat end=.51-.24*cos(2*M_PI*time/2.6);
        CGFloat left=mid.x-width*.5;
        UIBezierPath *path=[UIBezierPath bezierPath];
        for(int j=0;j<=64;j++){
            CGFloat x=end*j/64;
            CGPoint point=CGPointMake(left+width*x,mid.y+size*.064*sin(2*M_PI*(3.25*x-time)));
            if(j)[path addLineToPoint:point];else [path moveToPoint:point];
        }
        UIBezierPath *track=[UIBezierPath bezierPath];
        [track moveToPoint:CGPointMake(left+width*end+_orbit.lineWidth*1.6,mid.y)];
        [track addLineToPoint:CGPointMake(left+width,mid.y)];
        [path moveToPoint:CGPointMake(left+width-.01,mid.y)];
        [path addLineToPoint:CGPointMake(left+width,mid.y)];
        _track.path=track.CGPath;_orbit.path=path.CGPath;
    }else if(_style==2){
        double step=time/1.30, f=step-floor(step);
        int shape=(int)fmod(floor(step),7.);
        CGFloat blend=(1-cos(M_PI*f))*.5;
        UIBezierPath *path=[UIBezierPath bezierPath];
        for(int j=0;j<144;j++){
            CGFloat a=2*M_PI*j/144, r=.45*size*((1-blend)*UTShapeRadius(shape,a)+blend*UTShapeRadius((shape+1)%7,a));
            CGPoint p=CGPointMake(mid.x+r*sin(a),mid.y-r*cos(a));
            if(j)[path addLineToPoint:p];else [path moveToPoint:p];
        }
        [path closePath];
        _orbit.path=path.CGPath;
        _orbit.transform=CATransform3DMakeRotation(2*M_PI*fmod(time,6.8)/6.8,0,0,1);
    }else{
        CGFloat phase=2*M_PI*fmod(time,1.8)/1.8;
        CGFloat length=.395-.295*cos(phase);
        _orbit.strokeEnd=length;
        _track.strokeStart=length+.055;_track.strokeEnd=.945;
        _track.transform=_orbit.transform=CATransform3DMakeRotation(phase-M_PI_2,0,0,1);
    }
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
