// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDPreviewArt — live pictures at the top of a menu group (2.1.30, the reference's settings art). Each one reads the
// switches it shows and moves to their new state when one of them changes, while the menu stays open.
#import <UIKit/UIKit.h>

// The user's avatar, large: in the shape chosen (avatar.shape, turning with avatar.spin) and in their frame when they
// have one.
@interface CLDAvatarArt : UIView
@property (nonatomic, strong) UIImage *picture;
@property (nonatomic) BOOL framed;   // the «Ангельское свечение» frame around it
@property (nonatomic, copy) NSString *frameID;   // 2.1.62: any frame worn («rays», «catears», «tilkayo», «lace»…)
+ (instancetype)art;
@end
