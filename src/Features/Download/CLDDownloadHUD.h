// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDDownloadHUD — a themed bottom card showing download progress, mirroring the
// "Видео · без водяного знака · N%" row from the styleguide. Lives in its own window.
#import <UIKit/UIKit.h>

@interface CLDDownloadHUD : NSObject

+ (instancetype)showInKeyWindow;

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle;
- (void)setProgress:(double)fraction;                 // 0.0 … 1.0
- (void)finishWithTitle:(NSString *)title subtitle:(NSString *)subtitle;  // success → auto-dismiss
- (void)failWithTitle:(NSString *)title;              // error → auto-dismiss

@end
