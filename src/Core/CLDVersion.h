// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// Display version for the menu and log. The package uses a hyphen before beta.
#define CLD_VERSION @"1.1.8 beta 1"
#define CLD_BUILD 201

// Update display name (shown in the patcher and the mod's menu footer), owner @nebeesny.
#define CLD_UPDATE_NAME @"UnityTok"
// Base TikTok version this build is adapted to.
#define CLD_TIKTOK_VERSION @"48.1.0"
#define CLD_OWNER @"@nebeesny"

// 2.1.1 (owner: «в новой версии патчера я сам перед выпуском в релиз выбираю версию и название»): the version and the
// update's name the owner gives a release on promote are written by SkyStore into the app's Info.plist
// (UnityTokDisplayVersion / UnityTokUpdateName) when it builds the IPA. They win over the compiled ones wherever the
// mod shows or compares its version (menu, update check, version gate). Info.plist is outside the signed __TEXT,
// so the integrity signature is unaffected.
#import <Foundation/Foundation.h>
static inline NSString *CLDVersionString(void) {
    id v = [NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokDisplayVersion"];
    return [v isKindOfClass:NSString.class] && [(NSString *)v length] && [(NSString *)v length] < 24 ? v : CLD_VERSION;
}
static inline NSString *CLDUpdateName(void) {
    id v = [NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokUpdateName"];
    return [v isKindOfClass:NSString.class] && [(NSString *)v length] && [(NSString *)v length] < 60 ? v : CLD_UPDATE_NAME;
}

static inline NSString *CLDTikTokVersionString(void) {
    id version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return [version isKindOfClass:NSString.class] && [version length] ? version : CLD_TIKTOK_VERSION;
}
