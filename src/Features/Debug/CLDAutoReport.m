// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «Отчёты о сбоях» (privacy.autoReports, on by default; 2.1.48, owner: «если есть сильные просадки, лаги, краши, мемори
// лики, лог автоматически присылается на сервер без нагрузки, потом ты их читаешь и чинишь; отправка тихая и почти не
// снижает ресурсы; можно вырубить в приватности; когда пофиксим все краши, удалим функцию полностью»).
//   • crash: a crash file CLDCrashCatch wrote in an earlier run is sent once on the next launch;
//   • hang: a watchdog thread asks the main thread to answer twice a second; no answer for 1.5 s is a hang;
//   • lag: eight answers late by more than 0.25 s within 30 s;
//   • memory: the system's memory warning, with the app's footprint.
// A report is the kind, versions, device, the screen on top, the footprint and the last 150 log lines, as JSON, sent in
// the background at utility priority. At most 6 a day leave the phone; nothing is retried. Server: POST /logs (side
// notes, api-contract-2026-12-02). REMOVE this file once the crashes are gone (owner).
#import <UIKit/UIKit.h>
#import <mach/mach.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDVersion.h"
#import "UTAccount.h"
#import "CLDLoc.h"

NSString *UTServiceBase(void);
BOOL CLDModDisabled(void);

static BOOL CLDAutoReportsOn(void) {
    // 2.1.58 (owner: «сделай нормальный детектор зависаний, который сам на сервер мгновенно всё отправляет»): on until the
    // user says «Не отправлять» (the first-start question, or the switch in «Диагностика»).
    id v = [CLDSettings.shared objectForKey:@"privacy.autoReports"];
    return !v || [v boolValue];
}
static NSString *CLDInstallID(void) {
    NSString *i = [CLDSettings.shared objectForKey:@"reports.install"];
    if (![i isKindOfClass:NSString.class] || i.length < 8) {
        i = NSUUID.UUID.UUIDString;
        [CLDSettings.shared setQuietObject:i forKey:@"reports.install"];
    }
    return i;
}
static double CLDFootprintMB(void) {
    task_vm_info_data_t info;
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &n) != KERN_SUCCESS) return 0;
    return info.phys_footprint / 1048576.0;
}
static NSString *CLDTopScreen(void) {
    UIViewController *top = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) top = w.rootViewController;
    }
    while (top.presentedViewController) top = top.presentedViewController;
    for (int i = 0; i < 6; i++) {
        if ([top isKindOfClass:UINavigationController.class]) top = ((UINavigationController *)top).topViewController;
        else if ([top isKindOfClass:UITabBarController.class]) top = ((UITabBarController *)top).selectedViewController;
        else break;
    }
    return top ? NSStringFromClass(top.class) : @"?";
}
static NSString *CLDDeviceModel(void) {
    struct utsname u;
    uname(&u);
    return @(u.machine);
}
// 6 a day at most, counted on the phone
static BOOL CLDTakeSlot(void) {
    NSString *day = [NSDateFormatter localizedStringFromDate:NSDate.date dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterNoStyle];
    NSDictionary *c = [CLDSettings.shared objectForKey:@"reports.count"];
    NSInteger n = [c isKindOfClass:NSDictionary.class] && [c[@"day"] isEqual:day] ? [c[@"n"] integerValue] : 0;
    if (n >= 6) return NO;
    [CLDSettings.shared setQuietObject:@{ @"day": day, @"n": @(n + 1) } forKey:@"reports.count"];
    return YES;
}

// 2.1.61: what the last report got back from the server, shown under «Отчёты о сбоях» («Диагностика»): the owner can see
// whether reports leave the phone at all.
static void CLDNoteSent(NSString *kind, NSInteger code) {
    NSString *t = [NSDateFormatter localizedStringFromDate:NSDate.date dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle];
    [CLDSettings.shared setQuietObject:[NSString stringWithFormat:@"%@ · %@ · %@", t, kind, code == 204 ? @"ok" : code ? @(code).stringValue : @"нет сети"]
                                forKey:@"reports.last"];
}
static void CLDSendReport(NSString *kind, NSString *text) {
    // 2.1.61: freezes go always (the server keeps 20 a day per phone); the 6 a day are for the rest, so a run of
    // «feature» lines can no longer use up the day before a freeze comes.
    BOOL urgent = [kind isEqualToString:@"hang"] || [text hasPrefix:@"ui "];   // 2.1.62: interface reports have their own cap
    if (!CLDAutoReportsOn() || (!urgent && !CLDTakeSlot())) return;
    NSString *base = UTServiceBase();
    if (!base) return;
    NSString *log = [CLDLogger dump] ?: @"";
    NSArray *lines = [log componentsSeparatedByString:@"\n"];
    if (lines.count > 150) log = [[lines subarrayWithRange:NSMakeRange(lines.count - 150, 150)] componentsJoinedByString:@"\n"];
    NSMutableDictionary *b = [@{
        @"install": CLDInstallID(), @"ver": CLD_VERSION, @"build": @(CLD_BUILD),
        @"tiktok": [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?",
        @"ios": UIDevice.currentDevice.systemVersion ?: @"?", @"device": CLDDeviceModel(), @"kind": kind,
        @"at": @((long long)NSDate.date.timeIntervalSince1970), @"mb": @(round(CLDFootprintMB())),
        @"text": [NSString stringWithFormat:@"%@\n\n-- log --\n%@", text ?: @"", log],
    } mutableCopy];
    NSString *uid = [UTAccount.shared currentUID];
    if (uid.length) b[@"uid"] = uid;
    NSData *body = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    if (body.length > 64 * 1024) {
        b[@"text"] = [b[@"text"] substringFromIndex:[b[@"text"] length] - 40000];
        body = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[base stringByAppendingString:@"/logs"]]];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = 30;
    req.networkServiceType = NSURLNetworkServiceTypeBackground;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = body;
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(__unused NSData *d, NSURLResponse *r, __unused NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        CLDLog(@"reports: %@ sent → %ld", kind, (long)code);
        CLDNoteSent(kind, code);
    }] resume];
}

// 2.1.52: a log line that says a function failed goes as a «feature» report: the module (the words before the first
// «:»), at most once in 12 hours each, within the 6 a day. Cheap: a few substring looks per line, the sending on the main
// queue a moment later.
void CLDAutoReportLogLine(NSString *msg) {
    if (msg.length < 8 || msg.length > 600) return;
    NSString *l = msg.lowercaseString;
    if ([l hasPrefix:@"reports:"] || [l hasPrefix:@"ambient:"]) return;
    BOOL bad = NO;
    for (NSString *w in @[@"failed", @"error", @"не удалось", @"refused", @"not there", @"unexpected", @"exception"])
        if ([l containsString:w]) { bad = YES; break; }
    if (!bad) return;
    NSRange colon = [msg rangeOfString:@":"];
    NSString *module = colon.location != NSNotFound && colon.location < 40 ? [msg substringToIndex:colon.location] : @"?";
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!CLDAutoReportsOn()) return;
        static NSMutableDictionary<NSString *, NSNumber *> *last;
        if (!last) last = [NSMutableDictionary dictionary];
        double now = NSDate.date.timeIntervalSince1970;
        if (now - last[module].doubleValue < 12 * 3600) return;
        last[module] = @(now);
        CLDSendReport(@"feature", [NSString stringWithFormat:@"%@ did not work: %@ (screen %@)", module, msg, CLDTopScreen()]);
    });
}

// Crash files of earlier runs, each sent once (their names are remembered).
NSString *CLDCrashReportText(NSUInteger maxFiles);
static void CLDSendOldCrashes(void) {
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    NSString *dir = [caches stringByAppendingPathComponent:@"UnityTok-crashes"];
    NSArray *names = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil];
    NSArray *sent = [CLDSettings.shared objectForKey:@"reports.sentCrashes"];
    NSMutableArray *done = [sent isKindOfClass:NSArray.class] ? [sent mutableCopy] : [NSMutableArray array];
    for (NSString *n in names) {
        BOOL hang = [n hasPrefix:@"hang-"];
        if ((![n hasPrefix:@"crash-"] && !hang) || [done containsObject:n]) continue;
        NSString *t = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:n] encoding:NSUTF8StringEncoding error:nil];
        if (hang) [NSFileManager.defaultManager removeItemAtPath:[dir stringByAppendingPathComponent:n] error:nil];   // the app was closed while frozen
        if (!t.length) continue;
        [done addObject:n];
        CLDSendReport(hang ? @"hang" : @"crash", [NSString stringWithFormat:@"%@\n%@", n, t]);
    }
    while (done.count > 30) [done removeObjectAtIndex:0];
    [CLDSettings.shared setQuietObject:done forKey:@"reports.sentCrashes"];
}

// 2.1.54 (owner: «мод в рандом момент зависает»; the server got no hang at all): a hang the user ends by closing the app
// never reached the «main thread is back» report. Now the watchdog samples the main thread's stack itself at 2.5 s and
// 6 s of silence and writes it to a file at once; the file goes as a «hang» report when the thread comes back, or on the
// next launch. While the thread is suspended only its registers and frames are copied (no allocation, no locks).
static thread_t gMainThread;
static NSString *CLDHangDir(void) {
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return [caches stringByAppendingPathComponent:@"UnityTok-crashes"];
}
static void CLDTrimHangFiles(void) {   // the newest 5 stay
    NSArray *names = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:CLDHangDir() error:nil] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH 'hang-'"]];
    names = [names sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [b compare:a options:NSNumericSearch]; }];
    for (NSUInteger i = 5; i < names.count; i++) [NSFileManager.defaultManager removeItemAtPath:[CLDHangDir() stringByAppendingPathComponent:names[i]] error:nil];
}
static NSString *CLDSampleMain(void) {
#if defined(__arm64__)
    if (!gMainThread) return nil;
    uintptr_t pcs[48];
    int n = 0;
    if (thread_suspend(gMainThread) != KERN_SUCCESS) return nil;
    arm_thread_state64_t st;
    mach_msg_type_number_t cnt = ARM_THREAD_STATE64_COUNT;
    if (thread_get_state(gMainThread, ARM_THREAD_STATE64, (thread_state_t)&st, &cnt) == KERN_SUCCESS) {
        const uintptr_t mask = 0x0000000FFFFFFFFFULL;
        pcs[n++] = (uintptr_t)arm_thread_state64_get_pc(st) & mask;
        pcs[n++] = (uintptr_t)arm_thread_state64_get_lr(st) & mask;
        uintptr_t fp = (uintptr_t)arm_thread_state64_get_fp(st) & mask;
        while (fp && n < 48) {
            uintptr_t frame[2];
            vm_size_t got = 0;
            if (vm_read_overwrite(mach_task_self(), fp, sizeof frame, (vm_address_t)frame, &got) != KERN_SUCCESS || got != sizeof frame) break;
            uintptr_t next = frame[0] & mask, ret = frame[1] & mask;
            if (!ret) break;
            pcs[n++] = ret;
            if (next <= fp) break;
            fp = next;
        }
    }
    thread_resume(gMainThread);
    NSMutableString *out = [NSMutableString string];
    for (int i = 0; i < n; i++) {
        Dl_info d;
        if (dladdr((void *)pcs[i], &d) && d.dli_fname) {
            const char *img = strrchr(d.dli_fname, '/');
            [out appendFormat:@"%2d %s +0x%lx %s\n", i, img ? img + 1 : d.dli_fname, (unsigned long)(pcs[i] - (uintptr_t)d.dli_fbase), d.dli_sname ?: ""];
        } else [out appendFormat:@"%2d 0x%lx\n", i, (unsigned long)pcs[i]];
    }
    return out;
#else
    return nil;
#endif
}

// 2.1.58: a freeze is sent from the watchdog's own thread while the main thread is still stuck (a frozen app is
// usually closed by the user or killed by iOS before it comes back). Everything it needs is read on the main thread
// beforehand (gHangInfo, refreshed every minute); the log's last lines are taken only if they come within 0.3 s.
static NSDictionary *gHangInfo;
static void CLDRefreshHangInfo(void) {
    NSMutableDictionary *d = [@{
        @"install": CLDInstallID(), @"ver": CLD_VERSION, @"build": @(CLD_BUILD),
        @"tiktok": [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?",
        @"ios": UIDevice.currentDevice.systemVersion ?: @"?", @"device": CLDDeviceModel(),
        @"screen": CLDTopScreen(), @"on": @(CLDAutoReportsOn()),
    } mutableCopy];
    NSString *base = UTServiceBase();
    if (base) d[@"base"] = base;
    NSString *uid = [UTAccount.shared currentUID];
    if (uid.length) d[@"uid"] = uid;
    gHangInfo = d;
}
static NSString *gHangHeadline;   // 2.1.64: set by the busy detector for its own words (watchdog queue only)
static void CLDSendHangNow(NSString *stacks, double wait, BOOL still) {
    NSDictionary *info = gHangInfo;
    if (![info[@"on"] boolValue] || !info[@"base"]) return;
    static int sentThisRun;
    if (sentThisRun >= 6) return;
    NSUserDefaults *ud = NSUserDefaults.standardUserDefaults;   // thread-safe, no lock of ours
    NSString *day = [NSString stringWithFormat:@"%ld", (long)(NSDate.date.timeIntervalSince1970 / 86400)];
    NSInteger n = [[ud stringForKey:@"UnityTok.hangDay"] isEqualToString:day] ? [ud integerForKey:@"UnityTok.hangCount"] : 0;
    if (n >= 12) return;
    [ud setObject:day forKey:@"UnityTok.hangDay"];
    [ud setInteger:n + 1 forKey:@"UnityTok.hangCount"];
    sentThisRun++;
    __block NSString *log = @"";
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *all = [CLDLogger dump] ?: @"";
        NSArray *lines = [all componentsSeparatedByString:@"\n"];
        if (lines.count > 120) all = [[lines subarrayWithRange:NSMakeRange(lines.count - 120, 120)] componentsJoinedByString:@"\n"];
        log = all;
        dispatch_semaphore_signal(sem);
    });
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)));
    NSMutableDictionary *b = [info mutableCopy];
    [b removeObjectForKey:@"base"]; [b removeObjectForKey:@"on"]; [b removeObjectForKey:@"screen"];
    b[@"kind"] = @"hang";
    b[@"at"] = @((long long)NSDate.date.timeIntervalSince1970);
    b[@"mb"] = @(round(CLDFootprintMB()));
    NSString *head = gHangHeadline ?: [NSString stringWithFormat:@"main thread silent %.1f s%@", wait, still ? @", still frozen" : @""];
    b[@"text"] = [NSString stringWithFormat:@"%@ on %@ (sent from the watchdog)\n%@\n-- log --\n%@",
                  head, info[@"screen"] ?: @"?", stacks ?: @"", log];
    NSData *body = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    if (body.length > 60000) {
        b[@"text"] = [b[@"text"] substringToIndex:MIN([b[@"text"] length], (NSUInteger)50000)];
        body = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[info[@"base"] stringByAppendingString:@"/logs"]]];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = 20;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = body;
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(__unused NSData *d, NSURLResponse *r, __unused NSError *e) {
        CLDNoteSent(@"hang", [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0);
    }] resume];
}

// 2.1.61 (owner: «ты просто не можешь нажимать ничего, те же частицы дождя идут»): a screen that takes no touch while the
// main thread still answers is not a freeze for the watchdog. CLDTouchWatch.x sends what it found here.
// 2.1.62 (owner: «сделай возможность в моде прямо баг отправлять, с фото, на сервер»): POST /bug — the words, the
// photo as JPEG (≤ 1.5 MB), the versions; the server keeps it and the bot hands it to the owner. 5 a day per install.
void CLDSendBugReport(NSString *text, UIImage *photo, void (^done)(BOOL ok, NSString *msg)) {
    NSString *base = UTServiceBase();
    if (!base) { done(NO, @"no server"); return; }
    NSMutableDictionary *b = [@{ @"install": CLDInstallID(), @"ver": CLD_VERSION, @"build": @(CLD_BUILD),
                                 @"text": [NSString stringWithFormat:@"%@\n\n— iOS %@, %@, TikTok %@, screen %@", text.length > 1800 ? [text substringToIndex:1800] : text,
                                           UIDevice.currentDevice.systemVersion ?: @"?", CLDDeviceModel(),
                                           [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?", CLDTopScreen()] } mutableCopy];
    NSString *uid = [UTAccount.shared currentUID];
    if (uid.length) b[@"uid"] = uid;
    if (photo) {
        CGFloat k = MIN(1.0, 1400 / MAX(photo.size.width, photo.size.height));
        UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
        f.scale = 1; f.opaque = YES;
        UIImage *small = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(photo.size.width * k, photo.size.height * k) format:f]
                          imageWithActions:^(__unused UIGraphicsImageRendererContext *c) { [photo drawInRect:CGRectMake(0, 0, photo.size.width * k, photo.size.height * k)]; }];
        NSData *jpg = UIImageJPEGRepresentation(small, 0.75);
        for (CGFloat q = 0.6; jpg.length > 1400000 && q > 0.2; q -= 0.15) jpg = UIImageJPEGRepresentation(small, q);
        if (jpg.length) b[@"photo"] = [jpg base64EncodedStringWithOptions:0];
    }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[base stringByAppendingString:@"/bug"]]];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = 40;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(__unused NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        CLDLog(@"reports: bug report → %ld", (long)code);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (code == 204 || code == 200) done(YES, nil);
            else done(NO, code == 429 ? CLDL(@"Сегодня уже отправлено пять отчётов. Завтра можно ещё.") : code == 413 ? CLDL(@"Фото слишком большое")
                         : (e.localizedDescription ?: [NSString stringWithFormat:@"%ld", (long)code]));
        });
    }] resume];
}

// 2.1.62: what CLDUICheck.m found drawn wrong (4 a run)
void CLDAutoReportUI(NSString *kind, NSString *text) {
    static int sent;
    CLDLog(@"ui check: %@ — %@", kind, [text componentsSeparatedByString:@"\n"].firstObject);
    if (sent >= 4) return;
    sent++;
    CLDSendReport(@"feature", [NSString stringWithFormat:@"ui %@: %@", kind, text]);
}
void CLDAutoReportTouches(NSString *text) {
    static int sent;
    if (sent >= 3) return;
    sent++;
    CLDSendReport(@"hang", text);
}

// The watchdog: a utility thread pings the main thread every 0.5 s.
static volatile double gPingAt, gPongAt;
static volatile BOOL gAppActive = YES;   // 2.1.64: read by the watchdog thread (UIApplication may not be asked there)
static void CLDWatchdog(void) {
    dispatch_queue_t q = dispatch_queue_create("UnityTok.reports", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
    dispatch_source_set_timer(t, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), NSEC_PER_SEC / 2, NSEC_PER_SEC / 10);
    static NSMutableArray<NSNumber *> *late;
    static double hangSince, lastReport;
    late = [NSMutableArray array];
    dispatch_source_set_event_handler(t, ^{
        double now = CACurrentMediaTime();
        if (gPingAt > gPongAt) {   // the last ping has no answer yet
            double wait = now - gPingAt;
            static int samples;
            static NSString *hangFile;
            static NSMutableString *stacks;
            // 2.1.64 (owner: «сделай прям очень сильный автодетект зависаний»): a stack at 1 s too — a short freeze that ends
            // before 2.5 s goes with it once the thread is back (see below); 2.5 s and 6 s go at once as before.
            static BOOL sentNow;
            if ((wait > 1.0 && samples == 0) || (wait > 2.5 && samples == 1) || (wait > 6 && samples == 2)) {
                samples++;
                NSString *st = CLDSampleMain();
                // 2.1.61: a freeze goes even when its stack could not be read
                if (!st.length) st = [NSString stringWithFormat:@"(main thread stack not readable at %.1f s)\n", wait];
                {
                    if (!stacks) stacks = [NSMutableString string];
                    [stacks appendFormat:@"-- main thread at %.1f s --\n%@", wait, st];
                    if (!hangFile) hangFile = [CLDHangDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"hang-%lld.txt", (long long)NSDate.date.timeIntervalSince1970]];
                    [NSFileManager.defaultManager createDirectoryAtPath:CLDHangDir() withIntermediateDirectories:YES attributes:nil error:nil];
                    [[NSString stringWithFormat:@"%@ (%d) main thread silent %.1f s\n%@", CLD_VERSION, CLD_BUILD, wait, stacks]
                        writeToFile:hangFile atomically:YES encoding:NSUTF8StringEncoding error:nil];
                    if (samples >= 2) { CLDSendHangNow(stacks, wait, samples == 3); sentNow = YES; }   // at once, without waiting for the main thread
                }
            }
            if (wait > 1.5 && !hangSince) {
                hangSince = gPingAt;
                double since = hangSince;
                dispatch_async(dispatch_get_main_queue(), ^{   // reported once the main thread is back
                    double took = CACurrentMediaTime() - since;
                    __block NSString *file = nil, *text = nil;
                    __block BOOL wentAlready = NO;
                    dispatch_sync(q, ^{ file = hangFile; text = [stacks copy]; hangFile = nil; stacks = nil; samples = 0; wentAlready = sentNow; sentNow = NO; });
                    CLDLog(@"reports: main thread blocked %.1f s on %@%@", took, CLDTopScreen(), file ? @" (stack kept)" : @"");
                    if (!CLDAutoReportsOn()) { CLDTrimHangFiles(); return; }   // kept on the phone for the report
                    if (file) [NSFileManager.defaultManager removeItemAtPath:file error:nil];
                    if (text.length && wentAlready) return;   // its stack already went from the watchdog (CLDSendHangNow)
                    if (text.length) {   // 2.1.64: a short freeze (1–2.5 s) with its 1 s stack, at most one in two minutes
                        static double lastShort;
                        if (CACurrentMediaTime() - lastShort < 120) return;
                        lastShort = CACurrentMediaTime();
                        CLDSendReport(@"hang", [NSString stringWithFormat:@"main thread blocked %.1f s on %@\n%@", took, CLDTopScreen(), text]);
                        return;
                    }
                    if (took > 2.5 || CACurrentMediaTime() - lastReport > 300) {
                        lastReport = CACurrentMediaTime();
                        CLDSendReport(@"hang", [NSString stringWithFormat:@"main thread blocked %.1f s on %@\n%@", took, CLDTopScreen(), text ?: @""]);
                    }
                });
            }
            return;
        }
        hangSince = 0;
        // 2.1.64: the main thread answering yet busy — a layout that never settles, a heavy timer — freezes every touch
        // without ever being «silent». Its CPU is read every half second; 85 % or more for 6 s in a row while the app is in
        // front: four stacks a quarter of a second apart go at once (once in 10 minutes).
#if defined(__arm64__)
        {
            static int busy;
            static double lastBusy;
            thread_basic_info_data_t bi;
            mach_msg_type_number_t bc = THREAD_BASIC_INFO_COUNT;
            if (gMainThread && gAppActive && thread_info(gMainThread, THREAD_BASIC_INFO, (thread_info_t)&bi, &bc) == KERN_SUCCESS) {
                busy = bi.cpu_usage >= TH_USAGE_SCALE * 85 / 100 ? busy + 1 : 0;
                if (busy >= 12 && now - lastBusy > 600) {
                    busy = 0;
                    lastBusy = now;
                    NSMutableString *st = [NSMutableString string];
                    for (int i = 0; i < 4; i++) {
                        NSString *one = CLDSampleMain();
                        [st appendFormat:@"-- main thread, sample %d --\n%@", i + 1, one.length ? one : @"(not readable)\n"];
                        usleep(250000);
                    }
                    gHangHeadline = [NSString stringWithFormat:@"main thread busy (CPU %d%%) for 6 s while answering", bi.cpu_usage * 100 / TH_USAGE_SCALE];
                    CLDSendHangNow(st, 6, NO);
                    gHangHeadline = nil;
                }
            } else busy = 0;
        }
#endif
        double sent = now;
        gPingAt = sent;
        dispatch_async(dispatch_get_main_queue(), ^{
            double back = CACurrentMediaTime();
            gPongAt = back;
            if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
            if (back - sent > 0.25) [late addObject:@(back)];
            while (late.count && back - late.firstObject.doubleValue > 30) [late removeObjectAtIndex:0];
            if (late.count >= 8 && back - lastReport > 300) {
                lastReport = back;
                [late removeAllObjects];
                CLDSendReport(@"lag", [NSString stringWithFormat:@"8 late frames of the main thread (>0.25 s) in 30 s on %@", CLDTopScreen()]);
            }
        });
    });
    dispatch_resume(t);
}

__attribute__((constructor)) static void CLDAutoReportInit(void) {
    if (CLDModDisabled()) return;
    if (NSThread.isMainThread) gMainThread = mach_thread_self();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CLDRefreshHangInfo();
        NSTimer *ti = [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(__unused NSTimer *x) { CLDRefreshHangInfo(); }];   // the screen on top stays fresh
        ti.tolerance = 1;
        // 2.1.55 (owner: «найди точную причину зависаний»): the watchdog runs always and keeps the frozen stacks on the
        // phone (they go into «Отчёт для разработчика»); only sending waits for the user's yes.
        CLDWatchdog();
        for (NSString *n in @[UIApplicationDidBecomeActiveNotification, UIApplicationWillResignActiveNotification])
            [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *x) {
                gAppActive = [x.name isEqualToString:UIApplicationDidBecomeActiveNotification];
            }];
        if (!CLDAutoReportsOn()) return;
        CLDSendOldCrashes();
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil
                                                         queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) {
            static double last;
            if (CACurrentMediaTime() - last < 600) return;
            last = CACurrentMediaTime();
            CLDSendReport(@"memory", [NSString stringWithFormat:@"memory warning at %.0f MB on %@", CLDFootprintMB(), CLDTopScreen()]);
        }];
    });
}
