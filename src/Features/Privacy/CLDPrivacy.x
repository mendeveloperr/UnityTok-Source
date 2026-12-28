// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// Privacy (2.1.4, owner's list 22.11):
//  • «Защита данных телефона» (privacy.protect): TikTok does not see the contacts, the location or which apps are
//    installed. Contacts — CNContactStore answers «denied» and never shows the system prompt; location —
//    CLLocationManager reports «denied», never starts updates, has no location; installed apps — canOpenURL: says NO
//    for every scheme but the web / phone / mail / App Store / TikTok's own (sharing to another app by its button
//    may then be missing from TikTok's share panel — that is exactly the list TikTok would otherwise read).
//  • «Пароль на TikTok» (privacy.lock): a password asked at every launch and when TikTok comes back after more
//    than a minute in the background. The code word set with it resets the lock.
//    Stored as salted SHA-256 hashes only.
//  • «Чаты под паролем» (privacy.lockedChats, @handles): opening such a chat asks the same password first.
#import <UIKit/UIKit.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <AVFoundation/AVFoundation.h>
#import "CLDSettings.h"
#import "UTAccount.h"
#import "CLDSafeKV.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
#import "CLDLoc.h"

static BOOL CLDProtectOn(void) { return [CLDSettings.shared boolForKey:@"privacy.protect"]; }

#pragma mark - data protection

%group PrivacyContacts
%hook CNContactStore
+ (NSInteger)authorizationStatusForEntityType:(NSInteger)type {
    if (CLDProtectOn()) return 2;   // CNAuthorizationStatusDenied
    return %orig;
}
- (void)requestAccessForEntityType:(NSInteger)type completionHandler:(void (^)(BOOL, NSError *))done {
    if (CLDProtectOn()) { if (done) done(NO, nil); return; }
    %orig;
}
%end
%end

%group PrivacyLocation
%hook CLLocationManager
+ (int)authorizationStatus { return CLDProtectOn() ? 2 : %orig; }      // kCLAuthorizationStatusDenied
- (int)authorizationStatus { return CLDProtectOn() ? 2 : %orig; }
+ (BOOL)locationServicesEnabled { return CLDProtectOn() ? NO : %orig; }
- (void)startUpdatingLocation { if (!CLDProtectOn()) %orig; }
- (void)requestLocation { if (!CLDProtectOn()) %orig; }
- (void)startMonitoringSignificantLocationChanges { if (!CLDProtectOn()) %orig; }
- (void)requestWhenInUseAuthorization { if (!CLDProtectOn()) %orig; }
- (void)requestAlwaysAuthorization { if (!CLDProtectOn()) %orig; }
- (id)location { return CLDProtectOn() ? nil : %orig; }
%end
%end

static BOOL CLDSchemeAllowed(NSString *scheme) {
    static NSSet *ok;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        ok = [NSSet setWithArray:@[@"http", @"https", @"tel", @"telprompt", @"mailto", @"sms", @"facetime", @"itms", @"itms-apps",
                                   @"itms-appss", @"app-settings", @"tiktok", @"snssdk1233", @"snssdk1180", @"musically", @"UnityTok"]];
    });
    return [ok containsObject:scheme.lowercaseString];
}

%group PrivacyApps
%hook UIApplication
- (BOOL)canOpenURL:(NSURL *)url {
    if (CLDProtectOn() && url.scheme.length && !CLDSchemeAllowed(url.scheme)) return NO;
    return %orig;
}
%end
%end

#pragma mark - passwords

static NSMutableSet<NSString *> *gChatsOpened;   // cleared on password removal and after the background grace period

static NSString *CLDHash(NSString *text) {
    if (!text.length) return nil;
    NSString *salt = [NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.salt"];
    if (!salt.length) {
        salt = NSUUID.UUID.UUIDString;
        [NSUserDefaults.standardUserDefaults setObject:salt forKey:@"cld.lock.salt"];
    }
    NSData *d = [[salt stringByAppendingString:text] dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t md[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(d.bytes, (CC_LONG)d.length, md);
    NSMutableString *h = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [h appendFormat:@"%02x", md[i]];
    return h;
}

// 2.1.22 (owner: «в меню после перезахода, даже если у тебя стоит пароль, написано, что его нету»): the lock lived only in
// the app's defaults. Its five values are now also kept in the Keychain; when the defaults come back without them the
// copy is put back first, so the menu and the lock read the same thing.
static NSArray<NSString *> *CLDLockKeys(void) { return @[@"cld.lock.salt", @"cld.lock.pass", @"cld.lock.kind", @"cld.lock.len", @"cld.lock.word"]; }
static NSDictionary *CLDLockKeychainQuery(void) {
    return @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
              (__bridge id)kSecAttrService: @"UnityTok.lock", (__bridge id)kSecAttrAccount: @"lock" };
}
static void CLDLockMirrorSave(void) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    for (NSString *k in CLDLockKeys()) { id v = [d objectForKey:k]; if (v) m[k] = v; }
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:m format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    SecItemDelete((__bridge CFDictionaryRef)CLDLockKeychainQuery());
    if (!m[@"cld.lock.pass"] || !data) return;
    NSMutableDictionary *add = [CLDLockKeychainQuery() mutableCopy];
    add[(__bridge id)kSecValueData] = data;
    add[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
}
static void CLDLockMirrorRestore(void) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    static BOOL mirrored;
    if ([[d stringForKey:@"cld.lock.pass"] length]) { if (!mirrored) { mirrored = YES; CLDLockMirrorSave(); } return; }   // a lock set before 2.1.22
    NSMutableDictionary *q = [CLDLockKeychainQuery() mutableCopy];
    q[(__bridge id)kSecReturnData] = @YES;
    q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef out = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &out) != errSecSuccess || !out) return;
    NSData *data = (__bridge_transfer NSData *)out;
    NSDictionary *m = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
    if (![m isKindOfClass:NSDictionary.class] || ![m[@"cld.lock.pass"] length]) return;
    for (NSString *k in CLDLockKeys()) if (m[k]) [d setObject:m[k] forKey:k];
    CLDLog(@"lock: put back from the Keychain copy");
}
BOOL CLDLockIsSet(void) {
    CLDLockMirrorRestore();
    return [[NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.pass"] length] > 0;
}
void CLDLockSet(NSString *password, NSString *codeWord) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if (!password.length) {
        [d removeObjectForKey:@"cld.lock.pass"];
        [d removeObjectForKey:@"cld.lock.word"];
        // Settings observers may call CLDLockIsSet immediately. Delete the old mirror first.
        CLDLockMirrorSave();
        [gChatsOpened removeAllObjects];
        [CLDSettings.shared setQuietObject:nil forKey:@"privacy.lockAliases"];
        [CLDSettings.shared setObject:@[] forKey:@"privacy.lockedChats"];
        [CLDSettings.shared setBool:NO forKey:@"privacy.lock"];
        return;
    }
    [d setObject:CLDHash(password) forKey:@"cld.lock.pass"];
    // 2.1.6: a digits-only code of 4–8 is asked on the keypad, anything else in a field.
    BOOL digits = password.length >= 4 && password.length <= 8 &&
                  [password rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location == NSNotFound;
    [d setObject:digits ? @"digits" : @"text" forKey:@"cld.lock.kind"];
    [d setInteger:(NSInteger)password.length forKey:@"cld.lock.len"];
    NSString *w = [codeWord.lowercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (w.length) [d setObject:CLDHash(w) forKey:@"cld.lock.word"];
    [CLDSettings.shared setBool:YES forKey:@"privacy.lock"];
    [d synchronize];
    CLDLockMirrorSave();
}
static BOOL CLDCheckPass(NSString *p) { CLDLockMirrorRestore(); return p.length && [CLDHash(p) isEqualToString:[NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.pass"]]; }
static BOOL CLDCheckWord(NSString *w) {
    w = [w.lowercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.word"];
    return w.length && stored.length && [CLDHash(w) isEqualToString:stored];
}

#pragma mark - nothing plays while locked

// While the lock is up (or about to be, at launch / after the grace period), TikTok's videos do not start and what played is
// paused; they go on once the password is right.
static BOOL gMediaHeld = NO;
static NSHashTable *gHeldEngines;
static void CLDLockHoldMedia(void) {
    if (gMediaHeld) return;
    gMediaHeld = YES;
    extern id CLDPlayingEngine(void);
    id e = CLDPlayingEngine();
    if (e && [e respondsToSelector:@selector(pause)]) {
        if (!gHeldEngines) gHeldEngines = [NSHashTable weakObjectsHashTable];
        [gHeldEngines addObject:e];
        ((void (*)(id, SEL))objc_msgSend)(e, @selector(pause));
    }
}
static void CLDLockReleaseMedia(void) {
    if (!gMediaHeld) return;
    gMediaHeld = NO;
    for (id e in gHeldEngines.allObjects) if ([e respondsToSelector:@selector(play)]) ((void (*)(id, SEL))objc_msgSend)(e, @selector(play));
    [gHeldEngines removeAllObjects];
}

%group LockEngine
%hook TTVideoEngine
- (void)play {
    if (gMediaHeld) {
        if (!gHeldEngines) gHeldEngines = [NSHashTable weakObjectsHashTable];
        [gHeldEngines addObject:self];
        return;
    }
    %orig;
}
%end
%end
%group LockAV
%hook AVPlayer
- (void)play {
    if (gMediaHeld) return;
    %orig;
}
%end
%end

#pragma mark - the lock screen

// 2.1.6 (owner: «для создания пароля ты там реально как будто пароль вводишь», «если у тебя стоит пароль, пока ты его
// введёшь, не должны появляться ни звук, ни реки, ничего»). The lock is a passcode screen of its own: a digit code is
// typed on a round keypad with a row of dots (as on the iPhone's own lock), a letters password in a field of dots. The
// screen is opaque — nothing of TikTok shows under it — and while it is up no video of TikTok plays (CLDLockHoldsMedia).
// Creating a code uses the same screen: «Придумайте код», then «Повторите код».
typedef NS_ENUM(NSInteger, CLDLockMode) { CLDLockUnlock = 0, CLDLockCreate, CLDLockRepeat, CLDLockWord };
static BOOL CLDStoredIsDigits(void) { return [[NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.kind"] isEqualToString:@"digits"]; }
static NSUInteger CLDStoredLen(void) { NSInteger n = [NSUserDefaults.standardUserDefaults integerForKey:@"cld.lock.len"]; return n >= 4 && n <= 8 ? (NSUInteger)n : 6; }

@interface CLDLockWindow : UIWindow <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, strong) UILabel *title, *hint;
@property (nonatomic, strong) UIButton *forgot, *cancel, *switchKind, *bio;
@property (nonatomic, strong) UIStackView *dots, *pad;
@property (nonatomic, strong) NSLayoutConstraint *kindUnderPad, *kindUnderField;
@property (nonatomic, strong) NSMutableString *typed;
@property (nonatomic) CLDLockMode mode;
@property (nonatomic) BOOL digits;
@property (nonatomic) NSUInteger length;
@property (nonatomic, copy) NSString *first;   // create: the code typed the first time
@property (nonatomic, copy) void (^unlocked)(void);
@property (nonatomic, copy) void (^cancelled)(void);
@property (nonatomic, copy) void (^created)(NSString *code);
@property (nonatomic) BOOL cancellable;
@property (nonatomic) BOOL bioAsking;
@end

static CLDLockWindow *gLock;

// 2.1.48 (owner: «сделай, что код-пароль можно и по Face ID разблокировать (только если на телефоне он есть)»): the password
// window also offers the phone's own Face ID / Touch ID (privacy.lockBio, on by default), asked as soon as the window is
// up and again from its button; the code word and the password keep working as before.
static LAContext *CLDBioContext(void) { return [LAContext new]; }
BOOL CLDLockBioAvailable(void) {
    NSError *err = nil;
    return [CLDBioContext() canEvaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics error:&err];
}
NSString *CLDLockBioName(void) {
    LAContext *c = CLDBioContext();
    [c canEvaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics error:nil];
    return c.biometryType == LABiometryTypeTouchID ? @"Touch ID" : @"Face ID";
}
static BOOL CLDLockBioOn(void) {
    id v = [CLDSettings.shared objectForKey:@"privacy.lockBio"];
    return (v ? [v boolValue] : YES) && CLDLockBioAvailable();
}

@implementation CLDLockWindow
- (UIColor *)utKeyFill {
    CLDTheme *t = CLDTheme.shared;
    return t.design == CLDDesignNothing ? t.surface2 : [t.accentBright colorWithAlphaComponent:.14];
}
- (UIButton *)keyFor:(NSString *)digit letters:(NSString *)letters {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    BOOL nothing = CLDTheme.shared.design == CLDDesignNothing;
    b.backgroundColor = self.utKeyFill;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    b.layer.cornerRadius = nothing ? 16 : 34;
    b.layer.borderWidth = nothing ? 1 : 0;
    b.layer.borderColor = [CLDTheme.shared.textMuted colorWithAlphaComponent:.36].CGColor;
    [b.widthAnchor constraintEqualToConstant:78].active = YES;
    [b.heightAnchor constraintEqualToConstant:78].active = YES;
    UILabel *d = [UILabel new];
    d.text = digit;
    d.font = nothing ? [UIFont monospacedSystemFontOfSize:32 weight:UIFontWeightMedium] : [CLDTheme.shared displayFontOfSize:34 weight:UIFontWeightSemibold];
    d.textColor = CLDTheme.shared.textPrimary;
    UILabel *l = [UILabel new];
    l.text = letters;
    l.font = nothing ? [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightMedium] : [CLDTheme.shared bodyFontOfSize:10 weight:UIFontWeightBold];
    l.textColor = CLDTheme.shared.textMuted;
    UIStackView *st = [[UIStackView alloc] initWithArrangedSubviews:letters.length ? @[d, l] : @[d]];
    st.axis = UILayoutConstraintAxisVertical;
    st.alignment = UIStackViewAlignmentCenter;
    st.spacing = -2;
    st.userInteractionEnabled = NO;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [b addSubview:st];
    [NSLayoutConstraint activateConstraints:@[[st.centerXAnchor constraintEqualToAnchor:b.centerXAnchor], [st.centerYAnchor constraintEqualToAnchor:b.centerYAnchor]]];
    b.accessibilityLabel = digit;
    [b addTarget:self action:@selector(keyDown:) forControlEvents:UIControlEventTouchDown];
    [b addTarget:self action:@selector(keyUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [b addTarget:self action:@selector(keyTapped:) forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)keyDown:(UIButton *)b {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    [UIView animateWithDuration:0.1 delay:0 options:UIViewAnimationOptionAllowUserInteraction|UIViewAnimationOptionBeginFromCurrentState animations:^{
        b.transform = CGAffineTransformMakeScale(.93,.93);
        b.backgroundColor = [CLDTheme.shared.accentBright colorWithAlphaComponent:0.45]; } completion:nil];
}
- (void)keyUp:(UIButton *)b {
    [UIView animateWithDuration:0.4 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{ b.transform = CGAffineTransformIdentity; b.backgroundColor = self.utKeyFill; } completion:nil];
}
- (void)build {
    CLDTheme *t = CLDTheme.shared;
    UIViewController *vc = [UIViewController new];
    self.rootViewController = vc;
    vc.view.backgroundColor = [t.bg colorWithAlphaComponent:1];   // opaque: nothing of TikTok under it
    CAGradientLayer *glow = [CAGradientLayer layer];
    glow.type = kCAGradientLayerRadial;
    glow.startPoint = CGPointMake(0.5, 0.0);
    glow.endPoint = CGPointMake(1.3, 0.75);
    glow.colors = @[ (id)[t.accentBright colorWithAlphaComponent:0.28].CGColor, (id)UIColor.clearColor.CGColor ];
    glow.frame = UIScreen.mainScreen.bounds;
    if (t.design != CLDDesignNothing) [vc.view.layer addSublayer:glow];
    else {
        UIBezierPath *grid = [UIBezierPath bezierPath];
        for (NSInteger x=10; x<CGRectGetWidth(glow.frame); x+=18)
            for (NSInteger y=8; y<CGRectGetHeight(glow.frame); y+=18)
                [grid appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x,y,2,2)]];
        CAShapeLayer *matrix = [CAShapeLayer layer];
        matrix.frame = glow.frame;
        matrix.path = grid.CGPath;
        matrix.fillColor = [t.accentBright colorWithAlphaComponent:.15].CGColor;
        [vc.view.layer addSublayer:matrix];
    }
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.fill"
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightSemibold]]];
    icon.tintColor = CLDTheme.shared.accentBright;
    self.title = [UILabel new];
    self.title.font = t.design == CLDDesignNothing ? [UIFont monospacedSystemFontOfSize:20 weight:UIFontWeightMedium] : [t displayFontOfSize:24 weight:UIFontWeightSemibold];
    self.title.textColor = CLDTheme.shared.textPrimary;
    self.title.textAlignment = NSTextAlignmentCenter;
    self.hint = [UILabel new];
    self.hint.font = [CLDTheme.shared bodyFontOfSize:14 weight:UIFontWeightRegular];
    self.hint.textColor = t.textMuted;
    self.hint.textAlignment = NSTextAlignmentCenter;
    self.hint.numberOfLines = 0;
    self.dots = [UIStackView new];
    self.dots.spacing = 16;
    self.dots.alignment = UIStackViewAlignmentCenter;
    self.field = [UITextField new];
    self.field.backgroundColor = CLDTheme.shared.surface2;
    self.field.textColor = CLDTheme.shared.textPrimary;
    self.field.tintColor = t.accentBright;
    self.field.layer.cornerRadius = t.design == CLDDesignNothing ? 10 : 26;
    self.field.layer.borderWidth = 1;
    self.field.layer.borderColor = t.accentBright.CGColor;
    self.field.layer.cornerCurve = kCACornerCurveContinuous;
    self.field.textAlignment = NSTextAlignmentCenter;
    self.field.font = [CLDTheme.shared bodyFontOfSize:22 weight:UIFontWeightSemibold];
    self.field.returnKeyType = UIReturnKeyGo;
    self.field.autocorrectionType = UITextAutocorrectionTypeNo;
    self.field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.field.delegate = self;
    // The keypad: 1–9 with their letters, then 0; «⌫» to its right.
    NSArray *letters = @[@"", @"ABC", @"DEF", @"GHI", @"JKL", @"MNO", @"PQRS", @"TUV", @"WXYZ"];
    self.pad = [UIStackView new];
    self.pad.axis = UILayoutConstraintAxisVertical;
    self.pad.spacing = 16;
    self.pad.alignment = UIStackViewAlignmentCenter;
    for (int r = 0; r < 4; r++) {
        UIStackView *row = [UIStackView new];
        row.spacing = 26;
        for (int c = 0; c < 3; c++) {
            UIView *k = nil;
            if (r < 3) k = [self keyFor:[NSString stringWithFormat:@"%d", r * 3 + c + 1] letters:letters[r * 3 + c]];
            else if (c == 1) k = [self keyFor:@"0" letters:@""];
            else if (c == 2) {
                UIButton *del = [UIButton buttonWithType:UIButtonTypeSystem];
                [del setImage:[UIImage systemImageNamed:@"delete.left" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
                del.tintColor = CLDTheme.shared.accentBright;
                del.accessibilityLabel = CLDL(@"Стереть");
                [del addTarget:self action:@selector(deleteTapped) forControlEvents:UIControlEventTouchUpInside];
                k = del;
            } else k = [UIView new];
            [k.widthAnchor constraintEqualToConstant:78].active = YES;
            [k.heightAnchor constraintEqualToConstant:78].active = YES;
            [row addArrangedSubview:k];
        }
        [self.pad addArrangedSubview:row];
    }
    self.forgot = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.forgot setTitle:CLDL(@"Забыли пароль?") forState:UIControlStateNormal];
    [self.forgot setTitleColor:CLDTheme.shared.accentBright forState:UIControlStateNormal];
    self.forgot.titleLabel.font = [CLDTheme.shared bodyFontOfSize:16 weight:UIFontWeightMedium];
    [self.forgot addTarget:self action:@selector(forgotTapped) forControlEvents:UIControlEventTouchUpInside];
    self.cancel = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.cancel setTitle:CLDL(@"Отмена") forState:UIControlStateNormal];
    [self.cancel setTitleColor:CLDTheme.shared.accentBright forState:UIControlStateNormal];
    self.cancel.titleLabel.font = [CLDTheme.shared bodyFontOfSize:16 weight:UIFontWeightMedium];
    [self.cancel addTarget:self action:@selector(cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    self.switchKind = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.switchKind setTitleColor:t.accentBright forState:UIControlStateNormal];
    self.switchKind.titleLabel.font = [CLDTheme.shared bodyFontOfSize:15 weight:UIFontWeightMedium];
    [self.switchKind addTarget:self action:@selector(switchKindTapped) forControlEvents:UIControlEventTouchUpInside];
    self.bio = [UIButton buttonWithType:UIButtonTypeSystem];
    LAContext *bc = CLDBioContext();
    [bc canEvaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics error:nil];
    [self.bio setImage:[UIImage systemImageNamed:bc.biometryType == LABiometryTypeTouchID ? @"touchid" : @"faceid"
                                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightRegular]] forState:UIControlStateNormal];
    self.bio.tintColor = CLDTheme.shared.accentBright;
    self.bio.accessibilityLabel = CLDLockBioName();
    [self.bio addTarget:self action:@selector(bioTapped) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[icon, self.title, self.hint, self.dots, self.field, self.pad, self.forgot, self.cancel, self.switchKind, self.bio]) {
        v.translatesAutoresizingMaskIntoConstraints = NO;
        [vc.view addSubview:v];
    }
    UILayoutGuide *g = vc.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [icon.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [icon.topAnchor constraintEqualToAnchor:g.topAnchor constant:40],
        [self.title.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:14],
        [self.title.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],
        [self.title.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],
        [self.hint.topAnchor constraintEqualToAnchor:self.title.bottomAnchor constant:6],
        [self.hint.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:32],
        [self.hint.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-32],
        [self.dots.topAnchor constraintEqualToAnchor:self.hint.bottomAnchor constant:26],
        [self.dots.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [self.dots.heightAnchor constraintEqualToConstant:16],
        [self.field.topAnchor constraintEqualToAnchor:self.hint.bottomAnchor constant:22],
        [self.field.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:40],
        [self.field.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-40],
        [self.field.heightAnchor constraintEqualToConstant:54],
        [self.pad.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [self.pad.topAnchor constraintEqualToAnchor:self.dots.bottomAnchor constant:44],
        [self.switchKind.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [self.forgot.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:36],
        [self.forgot.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-14],
        [self.cancel.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-36],
        [self.cancel.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-14],
        [self.bio.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [self.bio.centerYAnchor constraintEqualToAnchor:self.forgot.centerYAnchor],
        [self.bio.widthAnchor constraintEqualToConstant:52],
        [self.bio.heightAnchor constraintEqualToConstant:52],
    ]];
    self.kindUnderPad = [self.switchKind.topAnchor constraintEqualToAnchor:self.pad.bottomAnchor constant:18];
    self.kindUnderField = [self.switchKind.topAnchor constraintEqualToAnchor:self.field.bottomAnchor constant:14];
    if (self.mode == CLDLockCreate) { self.digits = YES; self.length = 6; }
    else { self.digits = CLDStoredIsDigits(); self.length = CLDStoredLen(); }
    [self showMode:self.mode];
}
- (void)layoutDots {
    for (UIView *v in self.dots.arrangedSubviews) { [self.dots removeArrangedSubview:v]; [v removeFromSuperview]; }
    for (NSUInteger i = 0; i < self.length; i++) {
        UIView *d = [UIView new];
        d.layer.cornerRadius = CLDTheme.shared.design == CLDDesignNothing ? 2 : 7;
        d.layer.borderWidth = 1.5;
        d.layer.borderColor = CLDTheme.shared.accentBright.CGColor;
        [d.widthAnchor constraintEqualToConstant:14].active = YES;
        [d.heightAnchor constraintEqualToConstant:14].active = YES;
        [self.dots addArrangedSubview:d];
    }
}
- (void)fillDots {
    NSUInteger n = self.typed.length;
    for (NSUInteger i = 0; i < self.dots.arrangedSubviews.count; i++) {
        UIView *d = self.dots.arrangedSubviews[i];
        BOOL on = i < n;
        BOOL was = d.backgroundColor != nil && ![d.backgroundColor isEqual:UIColor.clearColor];
        d.backgroundColor = on ? CLDTheme.shared.accentBright : UIColor.clearColor;
        if (on && !was) {   // the dot that just filled pops
            d.transform = CGAffineTransformMakeScale(1.35, 1.35);
            [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.5 initialSpringVelocity:0.5 options:0 animations:^{ d.transform = CGAffineTransformIdentity; } completion:nil];
        }
    }
}
- (void)showMode:(CLDLockMode)mode {
    self.mode = mode;
    self.typed = [NSMutableString string];
    BOOL word = mode == CLDLockWord;
    BOOL pad = self.digits && !word;
    switch (mode) {
        case CLDLockUnlock: self.title.text = CLDL(@"Введите пароль"); self.hint.text = CLDL(@"TikTok защищён паролем UnityTok"); break;
        case CLDLockCreate: self.title.text = CLDL(@"Придумайте код"); self.hint.text = pad ? [NSString stringWithFormat:CLDL(@"%lu цифр, его спросят при каждом входе в TikTok"), (unsigned long)self.length] : CLDL(@"не меньше 4 символов"); break;
        case CLDLockRepeat: self.title.text = CLDL(@"Повторите код"); self.hint.text = CLDL(@"ещё раз, чтобы не ошибиться"); break;
        case CLDLockWord: self.title.text = CLDL(@"Кодовое слово"); self.hint.text = CLDL(@"Правильное кодовое слово снимет пароль с TikTok"); break;
    }
    self.dots.hidden = !pad;
    self.pad.hidden = !pad;
    self.field.hidden = pad;
    self.field.text = @"";
    self.field.secureTextEntry = !word;
    self.field.placeholder = word ? CLDL(@"кодовое слово") : CLDL(@"пароль");
    self.forgot.hidden = mode != CLDLockUnlock || ![[NSUserDefaults.standardUserDefaults stringForKey:@"cld.lock.word"] length];
    self.cancel.hidden = !self.cancellable && mode == CLDLockUnlock;
    self.bio.hidden = mode != CLDLockUnlock || !CLDLockBioOn();
    self.switchKind.hidden = mode != CLDLockCreate;
    [self.switchKind setTitle:self.digits ? CLDL(@"Пароль из букв и цифр") : CLDL(@"Код из 6 цифр") forState:UIControlStateNormal];
    // «Пароль из букв» sits under the keypad, or under the field (above the keyboard) in the letters mode.
    self.kindUnderPad.active = pad;
    self.kindUnderField.active = !pad;
    if (pad) { [self layoutDots]; [self fillDots]; [self.field resignFirstResponder]; }
    else [self.field becomeFirstResponder];
}
- (void)switchKindTapped {
    self.digits = !self.digits;
    [self showMode:CLDLockCreate];
}
- (void)keyTapped:(UIButton *)b {
    if (self.typed.length >= self.length) return;
    [self.typed appendString:b.accessibilityLabel ?: @""];
    [self fillDots];
    if (self.typed.length == self.length) {
        NSString *code = [self.typed copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self submit:code]; });
    }
}
- (void)deleteTapped {
    if (!self.typed.length) return;
    [self.typed deleteCharactersInRange:NSMakeRange(self.typed.length - 1, 1)];
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [self fillDots];
}
- (void)submit:(NSString *)code {
    switch (self.mode) {
        case CLDLockUnlock:
            if (CLDCheckPass(code)) [self closeUnlocked:YES]; else [self shake];
            break;
        case CLDLockCreate:
            if (code.length < 4) { [self shake]; break; }
            self.first = code;
            [self showMode:CLDLockRepeat];
            break;
        case CLDLockRepeat:
            if ([code isEqualToString:self.first]) {
                [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
                void (^created)(NSString *) = self.created;
                self.created = nil;
                [self closeUnlocked:YES];
                if (created) created(code);
            } else { [self shake]; self.first = nil; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self showMode:CLDLockCreate]; }); }
            break;
        case CLDLockWord:
            if (CLDCheckWord(code)) { CLDLockSet(nil, nil); CLDLog(@"lock: reset by the code word"); [self closeUnlocked:YES]; }
            else [self shake];
            break;
    }
}
- (void)bioTapped {
    if (self.mode != CLDLockUnlock || !CLDLockBioOn() || self.bioAsking) return;
    self.bioAsking = YES;
    LAContext *c = CLDBioContext();
    c.localizedFallbackTitle = CLDL(@"Ввести пароль");
    __weak typeof(self) ws = self;
    [c evaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics localizedReason:CLDL(@"Открыть TikTok без пароля UnityTok")
                reply:^(BOOL ok, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDLockWindow *w = ws;
            w.bioAsking = NO;
            if (!w || w.hidden) return;
            if (ok && w.mode == CLDLockUnlock) {
                [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
                CLDLog(@"lock: unlocked by %@", CLDLockBioName());
                [w closeUnlocked:YES];
            } else if (err && err.code != LAErrorUserCancel && err.code != LAErrorUserFallback && err.code != LAErrorSystemCancel) {
                CLDLog(@"lock: %@ refused (%ld)", CLDLockBioName(), (long)err.code);
            }
        });
    }];
}
- (void)forgotTapped { [self showMode:CLDLockWord]; }
- (void)cancelTapped { if (self.mode == CLDLockWord) { [self showMode:CLDLockUnlock]; return; } [self closeUnlocked:NO]; }
- (void)shake {
    [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
    CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    a.values = @[@0, @-18, @16, @-10, @6, @0];
    a.duration = 0.42;
    [(self.dots.hidden ? (UIView *)self.field : self.dots).layer addAnimation:a forKey:@"shake"];
    self.field.text = @"";
    self.typed = [NSMutableString string];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self fillDots]; });
}
- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [self submit:tf.text ?: @""];
    return NO;
}
- (void)closeUnlocked:(BOOL)ok {
    [self.field resignFirstResponder];
    void (^done)(void) = ok ? self.unlocked : self.cancelled;
    if (!ok && self.mode == CLDLockCreate) done = self.cancelled;
    [UIView animateWithDuration:0.25 animations:^{ self.alpha = 0; self.transform = CGAffineTransformMakeScale(1.04, 1.04); } completion:^(__unused BOOL f) {
        self.hidden = YES;
        if (gLock == self) gLock = nil;
        CLDLockReleaseMedia();
        if (done) done();
    }];
}
@end

static void CLDShowLockMode(CLDLockMode mode, BOOL cancellable, void (^unlocked)(void), void (^cancelled)(void), void (^created)(NSString *)) {
    if (gLock) return;
    UIWindowScene *scene = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
        if ([sc isKindOfClass:UIWindowScene.class]) { scene = (UIWindowScene *)sc; if (sc.activationState == UISceneActivationStateForegroundActive) break; }
    if (!scene) return;
    CLDLockWindow *w = [[CLDLockWindow alloc] initWithWindowScene:scene];
    w.windowLevel = UIWindowLevelAlert + 950;
    w.cancellable = cancellable;
    w.mode = mode;
    w.unlocked = unlocked;
    w.cancelled = cancelled;
    w.created = created;
    [w build];
    w.hidden = NO;
    [w makeKeyAndVisible];
    gLock = w;
    if (mode == CLDLockUnlock) CLDLockHoldMedia();
    // asked at once, once TikTok is in front (Face ID refuses an app that is not active)
    if (mode == CLDLockUnlock && CLDLockBioOn()) {
        __weak CLDLockWindow *ww = w;
        __block int tries = 0;
        __block void (^ask)(void);
        void (^tryAsk)(void) = ^{
            CLDLockWindow *s2 = ww;
            if (!s2 || s2.hidden) return;
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) { [s2 bioTapped]; return; }
            if (++tries < 20) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ask);
        };
        ask = tryAsk;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), tryAsk);
    }
}
static void CLDShowLock(BOOL cancellable, void (^unlocked)(void), void (^cancelled)(void)) {
    CLDShowLockMode(CLDLockUnlock, cancellable, unlocked, cancelled, nil);
}

static BOOL CLDAppLockOn(void) { return [CLDSettings.shared boolForKey:@"privacy.lock"] && CLDLockIsSet(); }
static CFAbsoluteTime gLeftAt = 0;
// 2.1.45 (owner: «пароль запрашивается слишком часто, даже когда шторку смахнул»): asked again only after TikTok has been
// away (in the background, not just behind a shade or Control Center) for more than a minute; a chat opened with the
// password stays open until then, however often TikTok builds its screen anew.
static const CFTimeInterval kLockGrace = 60;
static NSHashTable<UIViewController *> *gVisibleChats;

// 2.1.45 (owner: «сделай, что пароль для чата задаётся по зажатию, как и добавление в папку; в меню мода убери это»)
static NSArray<NSString *> *CLDLockedHandles(void) {
    id list = [CLDSettings.shared objectForKey:@"privacy.lockedChats"];
    return [list isKindOfClass:NSArray.class] ? list : @[];
}
// Retain the last known handle for screens which do not yet have a peer ID.
static NSString *UTChatLockKey(NSString *handle, NSString *peer) {
    NSString *h = handle.lowercaseString;
    if (peer.longLongValue > 0) return [@"uid:" stringByAppendingString:peer];
    if (!h.length) return nil;
    NSDictionary *aliases = [CLDSettings.shared objectForKey:@"privacy.lockAliases"];
    return [aliases isKindOfClass:NSDictionary.class] ? ([aliases allKeysForObject:h].firstObject ?: h) : h;
}
static void UTRememberLockName(NSString *key, NSString *name) {
    if (![key hasPrefix:@"uid:"]) return;
    NSMutableDictionary *aliases = [[CLDSettings.shared objectForKey:@"privacy.lockAliases"] mutableCopy] ?: [NSMutableDictionary dictionary];
    if (name.length) aliases[key] = name.lowercaseString;
    else [aliases removeObjectForKey:key];
    [CLDSettings.shared setQuietObject:aliases forKey:@"privacy.lockAliases"];
}
BOOL CLDChatIsLocked(NSString *handle, NSString *peer) {
    NSString *key = UTChatLockKey(handle, peer);
    if (!key.length || !CLDLockIsSet()) return NO;
    NSArray *keys = CLDLockedHandles();
    if ([keys containsObject:key]) {
        if (handle.length) UTRememberLockName(key, handle);
        return YES;
    }
    if (!handle.length || ![keys containsObject:handle.lowercaseString]) return NO;
    // Upgrade a legacy lock only when the old handle and the immutable ID are known together.
    if (peer.longLongValue > 0) {
        NSMutableArray *updated = [keys mutableCopy];
        [updated removeObject:handle.lowercaseString];
        [updated addObject:key];
        [CLDSettings.shared setQuietObject:updated forKey:@"privacy.lockedChats"];
        UTRememberLockName(key,handle);
    }
    return YES;
}
static NSString *UTChatSession(NSString *key) {
    return [NSString stringWithFormat:@"%@/%@",UTAccount.shared.currentUID ?: @"",key];
}
static NSString *CLDPeerHandleOfChatVC(UIViewController *vc, NSString **peer) {
    NSString *handle = nil;
    for (NSString *path in @[@"viewModel.chat", @"chatModel", @"conversation", @"viewModel.conversationModel", @"chat", @"viewModel"]) {
        id model = nil;
        @try { model = [vc valueForKeyPath:path]; } @catch (__unused NSException *e) { continue; }
        id user = CLDSafeKV(model,@"peerUser");
        NSString *uid = [UTAccount.shared uidFromUser:user];
        if (!uid.longLongValue) uid = [CLDSafeKV(model,@"peerID") description];
        if (!*peer && uid.longLongValue > 0) *peer = uid;
        for (NSString *k in @[@"uniqueID",@"customID",@"uniqueId",@"uniqueIDForShow"]) {
            id h = CLDSafeKV(user,k);
            if (!handle && [h isKindOfClass:NSString.class] && [h length]) handle = [h lowercaseString];
        }
        if (*peer && handle) break;
    }
    return handle;
}

// Track the chat itself, including when a tab, custom container or modal owns its navigation stack.
// A controller can live across many background cycles. Only gChatsOpened carries authorization.
static void CLDCheckVisibleChats(BOOL appUnlocked) {
    if (gLock || !CLDLockedHandles().count) return;
    for (UIViewController *vc in gVisibleChats.allObjects) {
        if (!vc.viewIfLoaded.window) continue;
        NSString *peer = nil;
        NSString *h = CLDPeerHandleOfChatVC(vc,&peer);
        if (!CLDChatIsLocked(h,peer)) continue;
        NSString *session = UTChatSession(UTChatLockKey(h,peer));
        if ([gChatsOpened containsObject:session]) continue;
        if (appUnlocked) {
            [gChatsOpened addObject:session];
            continue;
        }
        __weak UIViewController *ws = vc;
        UIView *cover = [[UIView alloc] initWithFrame:vc.view.bounds];
        cover.backgroundColor = UIColor.blackColor;
        cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [vc.view addSubview:cover];
        UINavigationController *nav = vc.navigationController;
        BOOL canPop = nav.viewControllers.count > 1;
        CLDShowLock(canPop || vc.presentingViewController != nil, ^{
            [cover removeFromSuperview];
            if (CLDChatIsLocked(h,peer)) [gChatsOpened addObject:session];
            CLDCheckVisibleChats(NO);
        }, ^{
            if (canPop) [ws.navigationController popViewControllerAnimated:NO];
            else [ws dismissViewControllerAnimated:NO completion:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                CLDCheckVisibleChats(NO);
                [cover removeFromSuperview];
            });
        });
        if (!gLock) [cover removeFromSuperview];   // no scene yet, retry when active
        return;
    }
}

static void CLDShowAppLock(void) {
    CLDShowLock(NO, ^{ CLDCheckVisibleChats(YES); }, nil);
}

%group PrivacyChats
%hook AWEIMMessageListViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [gVisibleChats addObject:(UIViewController *)self];
    CLDCheckVisibleChats(NO);
}
- (void)viewDidDisappear:(BOOL)animated {
    [gVisibleChats removeObject:(UIViewController *)self];
    %orig;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    if (objc_getClass("CNContactStore")) %init(PrivacyContacts);
    if (objc_getClass("CLLocationManager")) %init(PrivacyLocation);
    %init(PrivacyApps);
    gVisibleChats = [NSHashTable weakObjectsHashTable];
    gChatsOpened = [NSMutableSet set];
    if (objc_getClass("AWEIMMessageListViewController")) %init(PrivacyChats);
    if (objc_getClass("TTVideoEngine")) %init(LockEngine);
    %init(LockAV);
    // 2.1.6: locked from the very first moment — nothing plays until the password is right.
    if (CLDAppLockOn()) gMediaHeld = YES;
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue
                usingBlock:^(__unused NSNotification *n) { gLeftAt = CFAbsoluteTimeGetCurrent(); }];
    [nc addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:NSOperationQueue.mainQueue
                usingBlock:^(__unused NSNotification *n) {
        BOOL away = gLeftAt > 0 && CFAbsoluteTimeGetCurrent() - gLeftAt > kLockGrace;
        if (away) {
            [gChatsOpened removeAllObjects];
            if (CLDAppLockOn()) { CLDLockHoldMedia(); CLDShowAppLock(); }
            else CLDCheckVisibleChats(NO);
        }
    }];
    void (^showIfDue)(NSNotification *) = ^(__unused NSNotification *n) {
        static BOOL first = YES;
        BOOL due = first || (gLeftAt > 0 && CFAbsoluteTimeGetCurrent() - gLeftAt > kLockGrace);
        gLeftAt = 0;   // a shade pulled over TikTok afterwards is not «away»
        if (due && CLDAppLockOn()) { CLDShowAppLock(); if (gLock) first = NO; }
        else first = NO;
        if (!gLock) CLDCheckVisibleChats(NO);
    };
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:showIfDue];
    // As soon as TikTok's first window is on screen (before its feed starts), not only once the app is active.
    [nc addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
        static BOOL done;
        if (done || [n.object isKindOfClass:CLDLockWindow.class]) return;
        done = YES;
        if (CLDAppLockOn()) CLDShowAppLock();
    }];
}

// The menu asks these.
void CLDLockPrompt(void (^unlocked)(void)) { CLDShowLock(YES, unlocked, nil); }
// 2.1.6: creating the code on the same passcode screen; `done` gets it (nil when cancelled).
void CLDLockCreateCode(void (^done)(NSString *code)) {
    CLDShowLockMode(CLDLockCreate, YES, nil, ^{ if (done) done(nil); }, ^(NSString *code) { if (done) done(code); });
}

// 2.1.45: a chat's password from its long-press menu (CLDChatLockMenu.x): on asks for the code (made first if there is none),
// off asks for the password.
void CLDToggleChatLock(NSString *handle, NSString *peer) {
    NSString *h = UTChatLockKey(handle,peer);
    if (!h.length) return;
    BOOL locked = CLDChatIsLocked(handle,peer);
    void (^save)(BOOL) = ^(BOOL lock) {
        NSMutableArray *now = [CLDLockedHandles() mutableCopy];
        [now removeObject:h];
        if (handle.length) [now removeObject:handle.lowercaseString];
        if (lock) [now addObject:h];
        UTRememberLockName(h,lock ? handle : nil);
        [CLDSettings.shared setObject:now forKey:@"privacy.lockedChats"];
        [gChatsOpened removeObject:UTChatSession(h)];
    };
    if (locked) { CLDShowLock(YES, ^{ save(NO); }, nil); return; }
    if (CLDLockIsSet()) { save(YES); return; }
    CLDShowLockMode(CLDLockCreate, YES, nil, nil, ^(NSString *code) {
        if (!code.length) return;
        BOOL appLock = [CLDSettings.shared boolForKey:@"privacy.lock"];
        CLDLockSet(code, nil);   // the password itself (it also turns the app's lock on: put back as it was)
        if (!appLock) [CLDSettings.shared setBool:NO forKey:@"privacy.lock"];
        save(YES);
    });
}
