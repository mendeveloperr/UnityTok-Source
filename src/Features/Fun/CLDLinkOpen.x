// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// A TikTok web address handed to TikTok's own universal-link handling, as if iOS had delivered it (used by the feed
// buttons, CLDFeedButtons.x). 2.1.56 (owner: «функцию ссылок не делай вообще, удали всё»): the tiktok://cld/<link>
// route that opened outside links in UnityTok is gone.
#import <UIKit/UIKit.h>
#import "CLDLogger.h"

void CLDOpenTikTokURL(NSURL *url) {
    NSUserActivity *ua = [[NSUserActivity alloc] initWithActivityType:NSUserActivityTypeBrowsingWeb];
    ua.webpageURL = url;
    UIApplication *app = UIApplication.sharedApplication;
    for (UIScene *sc in app.connectedScenes) {
        id d = sc.delegate;
        if ([d respondsToSelector:@selector(scene:continueUserActivity:)]) {
            [d scene:sc continueUserActivity:ua];
            CLDLog(@"links: opened %@ via scene", url.host);
            return;
        }
    }
    id ad = app.delegate;
    if ([ad respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]) {
        [ad application:app continueUserActivity:ua restorationHandler:^(__unused NSArray *r) {}];
        CLDLog(@"links: opened %@ via app delegate", url.host);
    }
}
