// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import <UIKit/UIKit.h>
#import "CLDVersion.h"
#import "CLDLogger.h"
#import "CLDSettings.h"

static NSString *const kLastCheck = @"unitytok.release.lastCheck";
static int gState = -1;
static NSString *CLDGateKey(void) {
    return [@"unitytok.release.revoked." stringByAppendingString:CLDVersionString()];
}
BOOL CLDModDisabled(void) {
    if (gState < 0) gState = [NSUserDefaults.standardUserDefaults boolForKey:CLDGateKey()] ? 1 : 0;
    return gState == 1;
}
void CLDVersionGateShow(void) {
    if (!CLDModDisabled()) return;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow) continue;
            UIViewController *host = window.rootViewController;
            while (host.presentedViewController) host = host.presentedViewController;
            if (!host || [host isKindOfClass:UIAlertController.class]) return;
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"UnityTok"
                message:@"Эта версия мода больше не поддерживается." preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:nil]];
            [host presentViewController:alert animated:YES completion:nil];
            return;
        }
    }
}
static void CLDVersionGateApply(BOOL revoked) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    (void)CLDModDisabled();   // reads gState
    BOOL was = gState == 1;   // the version's own state (the beta ticket has its own)
    [d setObject:@(NSDate.date.timeIntervalSince1970) forKey:kLastCheck];
    if (revoked == was) return;
    [d setBool:revoked forKey:CLDGateKey()];
    gState = revoked ? 1 : 0;
    CLDLog(@"version gate: %@ %@", CLDVersionString(), revoked ? @"REVOKED — mod off" : @"active again (features back after relaunch)");
    // Feature switches read the gate: tell every module to re-read them now.
    [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSettingsDidChangeNotification" object:nil];
    if (revoked) CLDVersionGateShow();
}

static void CLDVersionGateCheck(void) {
    NSString *kStatusURL = [NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokReleaseStatusURL"];
    if (!kStatusURL.length) return;
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:kStatusURL]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        id json = (data && code == 200) ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![json isKindOfClass:NSDictionary.class]) {
            if (code != 404) CLDLog(@"version gate: status not read (%ld %@) — keeping last known", (long)code, err.localizedDescription ?: @"");
            return;   // 404 = the server has no list yet: nothing is revoked, nothing to change
        }
        id list = json[@"revoked"];
        BOOL revoked = NO;
        // The release's own version (as the owner named it) or the one it was built as — either revokes it.
        if ([list isKindOfClass:NSDictionary.class]) revoked = list[CLDVersionString()] != nil || list[CLD_VERSION] != nil;
        else if ([list isKindOfClass:NSArray.class]) revoked = [list containsObject:CLDVersionString()] || [list containsObject:CLD_VERSION];
        dispatch_async(dispatch_get_main_queue(), ^{ CLDVersionGateApply(revoked); });
    }] resume];
}

__attribute__((constructor)) static void UTReleaseStatusInit(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (NSDate.date.timeIntervalSince1970 - [NSUserDefaults.standardUserDefaults doubleForKey:kLastCheck] > 6 * 3600)
                CLDVersionGateCheck();
        }];
}
