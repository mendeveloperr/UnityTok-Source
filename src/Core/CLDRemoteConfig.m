// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// Small updates without a new build (2.1.52, owner: «сделай также, что мелкие обновления приходят без обновления
// приложения»). The server's /config.json ({"v", "flags", "strings"}) is read at launch and every 30 minutes while the app
// is in front, and kept on the phone for the next launch. It carries no code, only data:
//   • strings: a Russian menu line → its new wording, one string or one per language {ru, en, uk, be, kk};
//   • flags "default:<setting>": the value a setting has while the user has not chosen one;
//   • flags "off:<setting>": a feature switched off for everyone at once (a crash found after release), until removed.
// Everything is read from one immutable dictionary swapped in whole, so the lookups on the hot paths cost a hash look.
#import <UIKit/UIKit.h>
#import <os/lock.h>
#import "CLDSettings.h"
#import "CLDLogger.h"

NSString *UTServiceBase(void) {
    return [NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokServiceURL"];
}
static NSDictionary *gCfg;   // {"flags": {...}, "strings": {...}}
static os_unfair_lock gCfgLock = OS_UNFAIR_LOCK_INIT;

static NSDictionary *CLDCfg(void) {
    os_unfair_lock_lock(&gCfgLock);
    NSDictionary *c = gCfg;
    os_unfair_lock_unlock(&gCfgLock);
    return c;
}
static void CLDCfgSet(NSDictionary *c) {
    os_unfair_lock_lock(&gCfgLock);
    gCfg = c;
    os_unfair_lock_unlock(&gCfgLock);
}

static volatile BOOL gHasFlags;
BOOL CLDRemoteHasFlags(void) { return gHasFlags; }
// A flag the server sets (nil when there is none).
id CLDRemoteFlag(NSString *name) {
    NSDictionary *f = CLDCfg()[@"flags"];
    return [f isKindOfClass:NSDictionary.class] && name ? f[name] : nil;
}
// The server's wording for a Russian line in `lang` (nil: keep the built-in one).
NSString *CLDRemoteString(NSString *ru, NSString *lang) {
    NSDictionary *s = CLDCfg()[@"strings"];
    if (![s isKindOfClass:NSDictionary.class] || !s.count || !ru) return nil;
    id v = s[ru];
    if ([v isKindOfClass:NSString.class]) return [lang isEqualToString:@"ru"] ? v : nil;   // one string: the Russian text
    if ([v isKindOfClass:NSDictionary.class]) { id t = v[lang]; return [t isKindOfClass:NSString.class] && [t length] ? t : nil; }
    return nil;
}

static NSURL *CLDCfgFile(void) {
    NSURL *dir = [NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
    return [dir URLByAppendingPathComponent:@"UnityTok-config.json"];
}
static void CLDCfgAdopt(NSData *d, BOOL save) {
    id j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
    if (![j isKindOfClass:NSDictionary.class]) return;
    NSNumber *v = [j[@"v"] isKindOfClass:NSNumber.class] ? j[@"v"] : @0;
    NSNumber *had = CLDCfg()[@"v"];
    CLDCfgSet(j);
    gHasFlags = [j[@"flags"] isKindOfClass:NSDictionary.class] && [j[@"flags"] count] > 0;
    if (save) [d writeToURL:CLDCfgFile() atomically:YES];
    if (![had isEqual:v]) {
        CLDLog(@"config: v%@ (%lu flags, %lu strings)", v, (unsigned long)[j[@"flags"] count], (unsigned long)[j[@"strings"] count]);
        dispatch_async(dispatch_get_main_queue(), ^{ [CLDSettings.shared notifyChanged]; });   // the menu and the features read it again
    }
}
static void CLDCfgFetch(void) {
    NSString *base = UTServiceBase();
    if (!base) return;
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[base stringByAppendingString:@"/config.json"]]];
    r.timeoutInterval = 15;
    r.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    [[NSURLSession.sharedSession dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *resp, __unused NSError *e) {
        if ([resp isKindOfClass:NSHTTPURLResponse.class] && ((NSHTTPURLResponse *)resp).statusCode == 200) CLDCfgAdopt(d, YES);
    }] resume];
}

BOOL CLDModDisabled(void);
__attribute__((constructor)) static void CLDRemoteConfigInit(void) {
    if (CLDModDisabled()) return;
    if (!UTServiceBase().length) return;
    CLDCfgAdopt([NSData dataWithContentsOfURL:CLDCfgFile()], NO);   // last known, at once
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CLDCfgFetch();
        NSTimer *t = [NSTimer scheduledTimerWithTimeInterval:1800 repeats:YES block:^(__unused NSTimer *x) {
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) CLDCfgFetch();
        }];
        t.tolerance = 120;
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            static CFTimeInterval last;
            if (CACurrentMediaTime() - last < 600) return;
            last = CACurrentMediaTime();
            CLDCfgFetch();
        }];
    });
}
