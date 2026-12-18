// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.48 (owner: «вкладкам ликвид глас в меню мода добавь тоже эффект стекла, как на таббаре, пооптимизируй хорошо»;
// «новый вид чатов сделай и под ликвид глас»): the tab bar's glass as a plate for any surface — a light live blur of what
// is behind it, a thin tint and the bright rim. Plates of one `group` share one capture of the screen (CABackdropLayer's
// group name): ten cards cost about as much as one.
#import <UIKit/UIKit.h>

@interface CLDGlassPlate : UIView
- (instancetype)initWithGroup:(NSString *)group;
@property (nonatomic) CGFloat radius;          // corner radius of the plate (continuous)
@property (nonatomic) CGFloat tintAlpha;       // 0x2E / 255 by default, as the tab bar
@property (nonatomic) BOOL lightUI;            // light appearance: a white tint, else a black one
@property (nonatomic) BOOL rimOff;             // no bright edge
@property (nonatomic, copy) UIBezierPath *shape;   // an outline of its own (in the plate's bounds) instead of the radius
@end
