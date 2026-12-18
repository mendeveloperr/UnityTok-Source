// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «смехуятинка🤝🤣🥶» (2.1.19, owner): three jokes, on the reference mod's mechanisms in the mod's own code.
//
// «Лаги» (fun.lags): «бешеные лаги, которые работают только в разделе рекомендации». Not a real hang: while the For You
// feed is on screen, a still picture of the screen is laid over it for 0.35–1.2 s (taps go nowhere), then it lives for
// 0.09–0.26 s, then freezes again. After 4.5–7 s a system-like alert asks what to do: «Закрыть» closes TikTok and
// switches the joke off, «Подождать» goes on for another 5.5–9 s, «Исправить» switches it off. Anywhere else than For You
// (other feeds, profiles, chats, the mod's menu) nothing happens. Which feed TikTok shows is read from its feed container
// (AWEFeedContainerViewController: the current tab's name / channel; failing that, the brightest title of its top tabs).
//
// The screamer uses its packaged artwork and sound by default, with optional custom media.
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDFiles.h"
#import "CLDLoc.h"
#import "CLDPickerHost.h"

BOOL CLDModDisabled(void);

static BOOL gKeyboard;

#pragma mark - lags

static __weak UIViewController *gFeedContainer;

static id CLDPrankCall(id o, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    if (!o || ![o respondsToSelector:s]) return nil;
    NSMethodSignature *sig = [o methodSignatureForSelector:s];
    if (sig.numberOfArguments != 2) return nil;
    const char *r = sig.methodReturnType;
    @try {
        if (r[0] == '@') return ((id (*)(id, SEL))objc_msgSend)(o, s);
        if (strchr("qQlLiIcCsSB", r[0])) return @(((long long (*)(id, SEL))objc_msgSend)(o, s));
    } @catch (__unused NSException *e) {}
    return nil;
}

static NSSet<NSString *> *CLDForYouNames(void) {
    static NSSet *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [NSSet setWithArray:@[@"рекомендации", @"для вас", @"for you", @"для тебе", @"рекомендації", @"для цябе", @"рэкамендацыі"]];
    });
    return s;
}

// The top tab TikTok shows as chosen: the most opaque of its tab titles near the top of the feed.
static NSString *CLDBrightestTopTab(UIView *root) {
    NSString *best = nil; CGFloat bestA = -1;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    for (int n = 0; q.count && n < 600; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:UILabel.class]) {
            CGRect w = [v convertRect:v.bounds toView:nil];
            NSString *t = [((UILabel *)v).text.lowercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (t.length && t.length < 24 && CGRectGetMinY(w) < 150) {
                CGFloat a = 1; [((UILabel *)v).textColor getWhite:NULL alpha:&a];
                for (UIView *p = v; p && p != root; p = p.superview) a *= p.alpha;
                if (a > bestA + 0.05) { bestA = a; best = t; }
            }
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return best;
}

static BOOL CLDOnForYouNow(void);
// Asked many times a second while the lags run: the answer is kept for half a second.
static BOOL CLDOnForYou(void) {
    static CFTimeInterval at;
    static BOOL last;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - at < 0.5) return last;
    at = now;
    last = CLDOnForYouNow();
    return last;
}
static BOOL CLDOnForYouNow(void) {
    UIViewController *c = gFeedContainer;
    if (!c.isViewLoaded || !c.view.window || c.view.hidden) return NO;
    CGRect onScreen = [c.view convertRect:c.view.bounds toView:nil];
    if (!CGRectIntersectsRect(onScreen, c.view.window.bounds) || onScreen.size.width < c.view.window.bounds.size.width * 0.8) return NO;
    if (c.presentedViewController) return NO;   // comments, share panel, a profile over it
    static int logged;
    id name = CLDPrankCall(c, @"currentTabNameForSharePlayEntrance");
    id channel = CLDPrankCall(c, @"currentFeedTabItemChannelID");
    if (logged < 4) { logged++; CLDLog(@"lags: feed tab name=%@ channel=%@ type=%@", name, channel, CLDPrankCall(c, @"currentTabItemType")); }
    for (id v in @[name ?: NSNull.null, channel ?: NSNull.null]) {
        if (![v isKindOfClass:NSString.class] || ![(NSString *)v length]) continue;
        NSString *s = [(NSString *)v lowercaseString];
        if ([s containsString:@"hot"] || [s containsString:@"foryou"] || [s containsString:@"for_you"] || [s containsString:@"recommend"]) return YES;
        if ([s containsString:@"follow"] || [s containsString:@"friend"] || [s containsString:@"stem"] || [s containsString:@"explore"]
            || [s containsString:@"shop"] || [s containsString:@"live"] || [s containsString:@"near"] || [s containsString:@"local"]) return NO;
    }
    NSString *tab = CLDBrightestTopTab(c.view);
    return tab && [CLDForYouNames() containsObject:tab];
}

static UIViewController *CLDPrankTop(void);
static BOOL CLDPrankMenuOpen(void);

// One session of lags: a still of the screen over it, on and off, and the alert now and then.
static UIView *gLagCover;
static UIAlertController *gLagAlert;
static CFTimeInterval gLagNext, gLagAlertAt;
static BOOL gLagFrozen;

static double CLDPrankBetween(double lo, double hi) { return lo + (hi - lo) * (arc4random_uniform(10000) / 10000.0); }

static void CLDLagThaw(void) {
    [gLagCover removeFromSuperview];
    gLagCover = nil;
    gLagFrozen = NO;
}
static void CLDLagStop(void) {
    CLDLagThaw();
    gLagNext = gLagAlertAt = 0;
    if (gLagAlert.presentingViewController) [gLagAlert dismissViewControllerAnimated:NO completion:nil];
    gLagAlert = nil;
}

static UIWindow *CLDPrankKeyWindow(void) {
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class] || s.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) return w;
    }
    return nil;
}

static void CLDLagAsk(void) {
    UIViewController *top = CLDPrankTop();
    if (!top || gLagAlert) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:CLDL(@"TikTok не отвечает")
                                                               message:CLDL(@"Подождать, пока приложение очнётся, или закрыть его?")
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:CLDL(@"Закрыть") style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x) {
        [CLDSettings.shared setBool:NO forKey:@"fun.lags"];   // saved before TikTok goes, so it does not come back on
        CLDLagStop();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ exit(0); });
    }]];
    [a addAction:[UIAlertAction actionWithTitle:CLDL(@"Подождать") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x) {
        gLagAlert = nil;
        CLDLagThaw();
        CFTimeInterval now = CACurrentMediaTime();
        gLagNext = now + 0.4;
        gLagAlertAt = now + CLDPrankBetween(5.5, 9.0);
    }]];
    [a addAction:[UIAlertAction actionWithTitle:CLDL(@"Исправить") style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *x) {
        [CLDSettings.shared setBool:NO forKey:@"fun.lags"];
        CLDLagStop();
    }]];
    gLagAlert = a;
    [top presentViewController:a animated:YES completion:nil];
}

static void CLDLagTick(void) {
    if (![CLDSettings.shared boolForKey:@"fun.lags"]) { if (gLagCover || gLagAlert || gLagNext) CLDLagStop(); return; }
    if (gLagAlert) return;   // the question is up: the still stays under it
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || gKeyboard || CLDPrankMenuOpen() || !CLDOnForYou()) {
        if (gLagCover || gLagNext) CLDLagStop();
        return;
    }
    CFTimeInterval now = CACurrentMediaTime();
    if (!gLagNext) { gLagNext = now + 0.6; gLagAlertAt = now + CLDPrankBetween(4.5, 7.0); return; }
    if (now >= gLagAlertAt) { if (!gLagCover) gLagNext = now; else { CLDLagAsk(); return; } }
    if (now < gLagNext) return;
    if (gLagFrozen) {
        CLDLagThaw();
        gLagNext = now + CLDPrankBetween(0.09, 0.26);
        return;
    }
    UIWindow *w = CLDPrankKeyWindow();
    UIView *still = [w snapshotViewAfterScreenUpdates:NO];
    if (!still) { gLagNext = now + 0.3; return; }
    still.frame = w.bounds;
    still.userInteractionEnabled = YES;   // a frozen screen takes no taps
    [w addSubview:still];
    // 2.1.48 (owner: «при включённых лагах сделай также, что интерфейс съезжает, дёргается и потом обратно»): about every
    // other freeze the frozen picture slides off a little (sometimes tilted) and shudders; on the thaw it is back in place.
    if (arc4random_uniform(100) < 55) {
        CGFloat dx = CLDPrankBetween(-16, 16), dy = CLDPrankBetween(-22, 22);
        CGFloat tilt = arc4random_uniform(100) < 30 ? CLDPrankBetween(-0.035, 0.035) : 0;
        [UIView animateWithDuration:0.07 animations:^{
            still.transform = CGAffineTransformRotate(CGAffineTransformMakeTranslation(dx, dy), tilt);
        }];
        CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"position.x"];
        shake.values = @[@0, @-5, @4, @-3, @2, @0];
        shake.additive = YES;
        shake.duration = 0.22;
        shake.beginTime = CACurrentMediaTime() + 0.08;
        [still.layer addAnimation:shake forKey:@"cld.lagShake"];
    }
    gLagCover = still;
    gLagFrozen = YES;
    gLagNext = now + CLDPrankBetween(0.35, 1.2);
    static int told;
    if (told++ < 2) CLDLog(@"lags: frozen over For You");
}

%hook AWEFeedContainerViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    gFeedContainer = (UIViewController *)self;
}
- (void)viewDidLayoutSubviews {
    %orig;
    if (!gFeedContainer) gFeedContainer = (UIViewController *)self;
}
%end

#pragma mark - screamers

static NSURL *CLDScreamerFile(NSString *key) {
    NSString *name = [CLDSettings.shared objectForKey:key];
    if (![name isKindOfClass:NSString.class] || !name.length) return nil;
    NSURL *u = [CLDFilesDir(@"screamer") URLByAppendingPathComponent:name];
    return [NSFileManager.defaultManager fileExistsAtPath:u.path] ? u : nil;
}
BOOL CLDScreamerHasImage(void) { return CLDScreamerFile(@"screamer.image") != nil; }
UIImage *CLDScreamerPreviewImage(void) {
    NSURL *u = CLDScreamerFile(@"screamer.image");
    UIImage *img = u ? [UIImage imageWithContentsOfFile:u.path] : nil;
    return img ?: [UIImage imageNamed:@"ut_nightmare"];
}
BOOL CLDScreamerHasSound(void) { return CLDScreamerFile(@"screamer.sound") != nil; }

static UIWindow *gScreamWindow;
static AVAudioPlayer *gScreamPlayer;
static CFAbsoluteTime gNextScream;

static void CLDScreamClose(void) {
    UIWindow *w = gScreamWindow;
    if (!w) return;
    gScreamWindow = nil;
    [UIView animateWithDuration:0.18 animations:^{ w.alpha = 0; } completion:^(__unused BOOL f) { w.hidden = YES; }];
    [gScreamPlayer stop];
    gScreamPlayer = nil;
}

@interface CLDScreamTarget : NSObject
@end
@implementation CLDScreamTarget
+ (void)tap { CLDScreamClose(); }
@end

void CLDScreamerShowNow(void) {
    if (gScreamWindow) return;
    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class] && s.activationState == UISceneActivationStateForegroundActive) { scene = (UIWindowScene *)s; break; }
    if (!scene) return;
    NSURL *iu = CLDScreamerFile(@"screamer.image");
    UIImage *img = iu ? [UIImage imageWithContentsOfFile:iu.path] : nil;
    if (!img) img = [UIImage imageNamed:@"ut_nightmare"];
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:scene];
    w.windowLevel = UIWindowLevelAlert + 950;
    w.backgroundColor = UIColor.blackColor;
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.blackColor;
    UIImageView *iv = [[UIImageView alloc] initWithImage:img];
    iv.frame = vc.view.bounds;
    iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    iv.contentMode = UIViewContentModeScaleAspectFill;
    iv.clipsToBounds = YES;
    [vc.view addSubview:iv];
    [vc.view addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:CLDScreamTarget.class action:@selector(tap)]];
    w.rootViewController = vc;
    w.hidden = NO;
    gScreamWindow = w;
    // it jumps at you: 0.3 → 1.25 in 0.16 s, then settles to 1.1 for the rest of its 1.3 s
    iv.transform = CGAffineTransformMakeScale(0.3, 0.3);
    [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        iv.transform = CGAffineTransformMakeScale(1.25, 1.25);
    } completion:^(__unused BOOL f) {
        [UIView animateWithDuration:1.14 delay:0 options:UIViewAnimationOptionCurveLinear animations:^{
            iv.transform = CGAffineTransformMakeScale(1.1, 1.1);
        } completion:nil];
    }];
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy] impactOccurred];
    NSURL *su = CLDScreamerFile(@"screamer.sound");
    NSData *snd = su ? [NSData dataWithContentsOfURL:su] : nil;
    NSError *err = nil;
    gScreamPlayer = [[AVAudioPlayer alloc] initWithData:snd ?: [NSData dataWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"ut_nightmare" withExtension:@"wav"]] error:&err];
    gScreamPlayer.volume = 0.65;
    [gScreamPlayer prepareToPlay];
    [gScreamPlayer play];
    if (!gScreamPlayer) CLDLog(@"screamer: no sound (%@)", err.localizedDescription);
    CLDLog(@"screamer: shown (%@, %@)", iu ? @"own picture" : @"nightmare", su ? @"own sound" : @"nightmare sound");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gScreamWindow == w) CLDScreamClose();
    });
}

// 2.1.48 (owner: «убери настройку частоты скримеров, аварийки, оно само появляется, желательно часто»): one pace, often,
// with no setting: every 1.5–4 minutes at a random moment.
static NSTimeInterval CLDScreamGap(void) {
    return 90 + 150 * (arc4random_uniform(10000) / 10000.0);
}

static void CLDScreamTick(void) {
    if (![CLDSettings.shared boolForKey:@"fun.screamer"]) { gNextScream = 0; return; }
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || gKeyboard || CLDPrankMenuOpen()) return;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (!gNextScream) { gNextScream = now + CLDScreamGap(); return; }
    if (now < gNextScream) return;
    gNextScream = now + CLDScreamGap();
    CLDScreamerShowNow();
}

#pragma mark - Screen context

static UIViewController *CLDPrankTop(void) {
    UIViewController *top = CLDPrankKeyWindow().rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}
// The mod's own menu (or a sheet of it) is up: the jokes wait, the menu stays usable — its switches included.
static BOOL CLDPrankMenuOpen(void) {
    for (UIViewController *v = CLDPrankKeyWindow().rootViewController; v; v = v.presentedViewController) {
        UIViewController *x = [v isKindOfClass:UINavigationController.class] ? ((UINavigationController *)v).viewControllers.firstObject : v;
        if ([NSStringFromClass(x.class) hasPrefix:@"CLD"] || [NSStringFromClass(v.class) hasPrefix:@"CLD"]) return YES;
    }
    return NO;
}

// Own picture / sound for the screamer (the menu's rows).
void CLDScreamerSaveImage(UIImage *img) {
    NSData *png = img ? UIImagePNGRepresentation(img) : nil;
    NSURL *dir = CLDFilesDir(@"screamer");
    if (!png.length || ![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil]) return;
    if ([png writeToURL:[dir URLByAppendingPathComponent:@"image.png"] atomically:YES]) [CLDSettings.shared setObject:@"image.png" forKey:@"screamer.image"];
}
void CLDScreamerReset(void) {
    [CLDSettings.shared setObject:@"" forKey:@"screamer.image"];
    [CLDSettings.shared setObject:@"" forKey:@"screamer.sound"];
    [NSFileManager.defaultManager removeItemAtURL:CLDFilesDir(@"screamer") error:nil];
}

@interface CLDScreamSoundPicker : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, copy) void (^done)(NSString *);
@end
static CLDScreamSoundPicker *gSoundPicker;
@implementation CLDScreamSoundPicker
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *src = urls.firstObject;
    void (^d)(NSString *) = self.done;
    gSoundPicker = nil;
    NSString *status = CLDL(@"Не удалось прочитать этот звук");
    AVAudioPlayer *probe = src ? [[AVAudioPlayer alloc] initWithContentsOfURL:src error:nil] : nil;
    if (probe) {
        NSURL *dir = CLDFilesDir(@"screamer");
        [NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *name = [@"sound." stringByAppendingString:src.pathExtension.length ? src.pathExtension.lowercaseString : @"m4a"];
        NSURL *dst = [dir URLByAppendingPathComponent:name];
        [NSFileManager.defaultManager removeItemAtURL:dst error:nil];
        if ([NSFileManager.defaultManager copyItemAtURL:src toURL:dst error:nil]) {
            [CLDSettings.shared setObject:name forKey:@"screamer.sound"];
            status = [NSString stringWithFormat:CLDL(@"Свой звук: %.1f с"), MIN(probe.duration, 99.0)];
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{ if (d) d(status); });
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)c { gSoundPicker = nil; }
@end
void CLDScreamerPickSound(UIViewController *host, void (^done)(NSString *)) {
    gSoundPicker = [CLDScreamSoundPicker new];
    gSoundPicker.done = done;
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
    p.delegate = gSoundPicker;
    [CLDPickerHost present:p from:host];
}

@interface CLDPrankClock : NSObject
@end
@implementation CLDPrankClock
+ (void)lag:(__unused NSTimer *)t { @try { CLDLagTick(); } @catch (__unused NSException *e) {} }
+ (void)scream:(__unused NSTimer *)t {
    @try { CLDScreamTick(); } @catch (__unused NSException *e) {}
}
@end

%ctor {
    if (CLDModDisabled()) return;
    %init;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:UIKeyboardWillShowNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) { gKeyboard = YES; }];
        [nc addObserverForName:UIKeyboardWillHideNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) { gKeyboard = NO; }];
        NSTimer *lag = [NSTimer timerWithTimeInterval:0.05 target:CLDPrankClock.class selector:@selector(lag:) userInfo:nil repeats:YES];
        [NSRunLoop.mainRunLoop addTimer:lag forMode:NSRunLoopCommonModes];
        NSTimer *scream = [NSTimer timerWithTimeInterval:5 target:CLDPrankClock.class selector:@selector(scream:) userInfo:nil repeats:YES];
        scream.tolerance = 1;
        [NSRunLoop.mainRunLoop addTimer:scream forMode:NSRunLoopCommonModes];
    });
}
