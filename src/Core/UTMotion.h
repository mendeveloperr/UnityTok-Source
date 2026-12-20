#pragma once
#import <UIKit/UIKit.h>
#import "CLDSettings.h"
static inline NSInteger UTFeel(void) {
    return (CLDPerfMode() || UIAccessibilityIsReduceMotionEnabled())?2:[CLDSettings.shared integerForKey:@"settings.motionStyle"];
}
static inline CGFloat UTTime(CGFloat base) {
    if (UTFeel()==2) return 0;
    NSInteger speed=[CLDSettings.shared integerForKey:@"settings.motionRate"];
    return base*(speed==1?.78:speed==2?1.26:.96);
}
static inline CGFloat UTDrag(CGFloat normal) { return UTFeel()==1?1.:MIN(1.,.62+.31*normal); }
