// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDBurnInGuard — OLED anti burn-in (feature.oledShift): the static elements over the video (feed buttons and caption,
// tab bar) drift a couple of points every 20 s and dim while nothing is touched. Windows are never moved.
#import <Foundation/Foundation.h>

@interface CLDBurnInGuard : NSObject
+ (instancetype)shared;
- (void)refresh;   // start or stop based on current settings
- (void)holdForSheet;   // kept for callers; nothing to hold since 2.1.48 (windows are not moved)
@end

// Any touch in the app (from the window's sendEvent hook): dimmed elements light up again.
void CLDBurnInTouched(void);
