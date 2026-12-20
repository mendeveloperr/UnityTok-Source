#pragma once
#import <UIKit/UIKit.h>

@protocol UnityTokMotionTarget <NSObject>
- (void)unityTokFrame:(CFTimeInterval)time;
@end

@interface UnityTokMotion : NSObject
+ (void)observe:(UIView<UnityTokMotionTarget> *)view active:(BOOL)active;
@end
