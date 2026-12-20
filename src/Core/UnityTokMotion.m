#import "UnityTokMotion.h"

@implementation UnityTokMotion {
    NSHashTable<UIView<UnityTokMotionTarget> *> *_views;
    CADisplayLink *_clock;
}
+ (void)observe:(UIView<UnityTokMotionTarget> *)view active:(BOOL)active {
    static UnityTokMotion *driver;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        driver=[UnityTokMotion new];
        driver->_views=[NSHashTable weakObjectsHashTable];
    });
    if(active)[driver->_views addObject:view];
    else [driver->_views removeObject:view];
    [driver synchronizeClock];
}
- (void)synchronizeClock {
    if(!_views.count){
        [_clock invalidate];_clock=nil;
    }else if(!_clock){
        _clock=[CADisplayLink displayLinkWithTarget:self selector:@selector(step:)];
        _clock.preferredFramesPerSecond=60;
        [_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}
- (void)step:(CADisplayLink *)clock {
    if(!_views.count){[self synchronizeClock];return;}
    [CATransaction begin];[CATransaction setDisableActions:YES];
    for(UIView<UnityTokMotionTarget> *view in _views){
        if(!view.window || view.hidden || view.superview.hidden || CGRectIsEmpty(view.bounds))continue;
        [view unityTokFrame:clock.timestamp];
    }
    [CATransaction commit];
}
@end
