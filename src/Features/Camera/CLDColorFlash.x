// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «Цветная вспышка» (camera.colorFlash, on by default; 2.1.54, owner: «добавь цветную вспышку через A/B-флаги, в TikTok она
// уже есть, но не у всех»). TikTok's camera has a selfie fill light with a colour panel (ACCRecordTorchServiceImplNew), shown
// only to the accounts its experiment picked: -p_isFillLightPanelEnabled and -p_useNewSelfieFillLight answer it. With the
// switch on both say yes; everything after that is TikTok's own panel. Not checked on a phone.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"

static BOOL CLDColorFlashOn(void) {
    id v = [CLDSettings.shared objectForKey:@"camera.colorFlash"];
    return !v || [v boolValue];
}

%hook ACCRecordTorchServiceImplNew
- (BOOL)p_isFillLightPanelEnabled { return CLDColorFlashOn() ? YES : %orig; }
- (BOOL)p_useNewSelfieFillLight { return CLDColorFlashOn() ? YES : %orig; }
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class c = objc_getClass("ACCRecordTorchServiceImplNew");
    if (c && class_getInstanceMethod(c, @selector(p_isFillLightPanelEnabled)) && class_getInstanceMethod(c, @selector(p_useNewSelfieFillLight))) %init;
}
