// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDBrandHook — swaps TikTok's in-app splash logo for the Claudetok cloud.
// The static system launch screen is handled at repack time (patched nib +
// loose cld_splash_logo_cloud PNGs, see build/repack.sh); this covers the
// fake launch view TikTok draws on top while the feed loads.
// VERIFY ON DEVICE: assumes the view reads -logoImage when it builds its
// image view; if it uses an asset name directly, the TikTok logo stays.
#import <UIKit/UIKit.h>

%hook AWESplashFakeLaunchScreenView
- (UIImage *)logoImage {
    return [UIImage imageNamed:@"cld_logo"] ?: %orig;
}
%end

// 2.1.1 version gate: a revoked version installs none of these hooks (explicit %ctor instead of Logos auto-init).
BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
