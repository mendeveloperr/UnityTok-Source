// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import <UIKit/UIKit.h>

// 2.1.26 (owner: «сделай красивее кастомные пикеры цветов везде»): the mod's own colour window, as the reference's —
// a sample with its #RRGGBB, a saturation × brightness square, a hue strip and a row of ready colours.
@interface CLDColorPicker : NSObject
+ (void)showWithTitle:(NSString *)title initial:(UIColor *)initial onPick:(void (^)(UIColor *color))onPick onCancel:(void (^)(void))onCancel;
@end
