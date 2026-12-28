#include "UTRestorePolicy.h"
// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "UnityTokPreferences.h"
#import "CLDSettings.h"
#import "UTAccount.h"
#import "CLDFiles.h"
#import "UTAssetNames.h"
#import "CLDLogger.h"
#import <os/lock.h>
#import "CLDBrandLock.h"

// Build-integrity lock (CLDIntegrity.m): features are off on a modified / unsigned build too.
BOOL CLDIntegrityOK(void);
BOOL CLDModDisabled(void);   // 2.1.1 version gate (CLDVersionGate.m): a revoked version reads every switch as off
static inline BOOL CLDGuardOK(void) { return CLDBrandOK() && CLDIntegrityOK() && !CLDModDisabled(); }

// A feature's master switch. When the brand lock is tripped (the mod was rebranded) these
// all read as off, so every cosmetic feature quietly stops. Appearance / per-device keys
// (accent, region, konata files, …) are left alone — they do nothing on their own.
static BOOL CLDFeatureKey(NSString *k) {
    return [k hasPrefix:@"feature."] || [k hasPrefix:@"fun."];
}

NSString * const CLDSettingsDidChangeNotification = @"CLDSettingsDidChangeNotification";

static NSString * const kMode   = @"cld.mode";
static NSString * const kAccent = @"cld.accent";

// Read cache (0.57 optimisation): the hooks ask for flags on every label / layer / image change,
// and each NSUserDefaults read takes a lock and searches its domains. Values are kept in memory
// and dropped on ANY defaults change in the process (our setters, other modules writing the suite
// directly, registerDefaults) — so a read never returns something stale.
static os_unfair_lock gCacheLock = OS_UNFAIR_LOCK_INIT;
static NSMutableDictionary *gCache;
static void CLDCacheClear(void) {
    os_unfair_lock_lock(&gCacheLock);
    [gCache removeAllObjects];
    os_unfair_lock_unlock(&gCacheLock);
}

@implementation CLDSettings {
    NSUserDefaults *_db;
}

+ (instancetype)shared {
    static CLDSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CLDSettings new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _db = UnityTokPreferencesOrStandard();
        // Inspect only persisted choices. Registration defaults can hide a legacy installation.
        NSDictionary *saved = [_db persistentDomainForName:UnityTokPreferencesDomain()];
        id style = saved[@"design.style"];
        if (![style isKindOfClass:NSNumber.class] || ![@[@2,@3,@4] containsObject:style]) {
            BOOL winter = [saved[@"theme.winter"] isEqual:@YES];
            [_db setInteger:winter ? 4 : 3 forKey:@"design.style"];
            for (NSString *key in @[kAccent, @"accent.custom", @"accent.saturation"]) {
                NSString *target = [key stringByAppendingString:@".tiktok"];
                if (!saved[target] && saved[key]) [_db setObject:saved[key] forKey:target];
            }
        }
        gCache = [NSMutableDictionary dictionary];
        [NSNotificationCenter.defaultCenter addObserverForName:NSUserDefaultsDidChangeNotification object:nil queue:nil
                                                    usingBlock:^(__unused NSNotification *n) { CLDCacheClear(); }];
        NSUserDefaults *db = _db;
        for (NSString *n in @[@"UIApplicationDidEnterBackgroundNotification", @"UIApplicationWillTerminateNotification", @"UIApplicationWillResignActiveNotification"])
            [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(__unused NSNotification *x) { [db synchronize]; }];
    }
    return self;
}

// Performance mode masks runtime effects, keeping the stored choices intact.
static volatile int gPerf = -1;
static BOOL CLDHeavyBool(NSString *k) {
    static NSSet<NSString *> *keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        keys = [NSSet setWithArray:@[@"fun.motionBlur", @"fun.motionCues", @"fun.zeroG", @"fun.lags", @"feature.konata",
                                     @"feature.adaptiveUI", @"video.backdrop", @"particles.enabled", @"winter.snow",
        @"settings.floatCards", @"settings.spinChips", @"settings.touchWave", @"avatar.spin", @"settings.expandCards", @"fun.proMotion"]];
    });
    return k && [keys containsObject:k];
}
static BOOL CLDHeavyInt(NSString *k) { return [k isEqual:@"like.anim"] || [k isEqual:@"typing.style"] || [k isEqual:@"feed.themeScroll"] || [k isEqual:@"particles.kind"]; }

- (void)notifyChanged {
    gPerf = -1;
    CLDCacheClear();
    [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:self];
}

#pragma mark - Appearance

- (CLDMode)mode     { return (CLDMode)[_db integerForKey:kMode]; }
// Keep the original Expressive palette suffix across upgrades.
- (NSString *)utPaletteKey:(NSString *)base {
    NSInteger style=[_db integerForKey:@"design.style"];
    if(style==2)return [base stringByAppendingString:@".nothing"];
    if(style==4)return [base stringByAppendingString:@".winter"];
    return [base stringByAppendingString:@".tiktok"];
}
- (CLDAccent)accent {
    NSString *key=[self utPaletteKey:kAccent];
    id saved=[_db objectForKey:key];
    if([saved isKindOfClass:NSNumber.class] && [saved integerValue]>=0 && [saved integerValue]<=CLDAccentGraphite)
        return (CLDAccent)[saved integerValue];
    return [key hasSuffix:@".winter"] ? CLDAccentGreen : CLDAccentGraphite;
}
- (void)setMode:(CLDMode)mode {
    [_db setInteger:mode forKey:kMode];
    [self notifyChanged];
}
- (void)setAccent:(CLDAccent)accent {
    [_db setInteger:accent forKey:[self utPaletteKey:kAccent]];
    [self notifyChanged];
}

#pragma mark - Generic flags

// The raw stored object (NSNull = unset), through the cache.
// 2.1.52: the server's config (CLDRemoteConfig.m): «off:<key>» switches a feature off for everyone, «default:<key>» is
// the value while the user has not chosen one. Looked at only when the config has flags at all.
BOOL CLDRemoteHasFlags(void);
id CLDRemoteFlag(NSString *name);
static BOOL CLDRemoteOff(NSString *key) {
    if (!CLDRemoteHasFlags() || !key) return NO;
    id v = CLDRemoteFlag([@"off:" stringByAppendingString:key]);
    return [v respondsToSelector:@selector(boolValue)] && [v boolValue];
}
- (id)cachedObjectForKey:(NSString *)key {
    if (!key) return nil;
    if (CLDRemoteHasFlags()) {
        id v = [self cachedObjectForKeyRaw:key];
        if (v) return v;
        id d = CLDRemoteFlag([@"default:" stringByAppendingString:key]);
        return [d isKindOfClass:NSNull.class] ? nil : d;
    }
    return [self cachedObjectForKeyRaw:key];
}
- (id)cachedObjectForKeyRaw:(NSString *)key {
    if (!key) return nil;
    os_unfair_lock_lock(&gCacheLock);
    id v = gCache[key];
    os_unfair_lock_unlock(&gCacheLock);
    if (v) return v == NSNull.null ? nil : v;
    v = [_db objectForKey:key];
    os_unfair_lock_lock(&gCacheLock);
    if (gCache.count > 600) [gCache removeAllObjects];
    gCache[key] = v ?: NSNull.null;
    os_unfair_lock_unlock(&gCacheLock);
    return v;
}

// 2.1.16 (owner: «без рекламы, без повторов, копировать без @, репост комментариев, прочитать всё, счётчик лайков,
// переливание ников, частицы у бейджей работают всегда, убери переключатели»): these are always on, whatever was stored.
static BOOL CLDAlwaysOn(NSString *key) {
    static NSSet<NSString *> *keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        keys = [NSSet setWithArray:@[@"feature.hideAds", @"feed.noRepeats", @"comments.copyNoAt", @"comments.repost",
                                     @"feature.readAll", @"story.likeCount"]];
    });
    return key && [keys containsObject:key];
}
- (BOOL)perfMode {
    int p = gPerf;
    if (p < 0) {
        id v = [self cachedObjectForKey:@"perf.mode"];
        p = [v respondsToSelector:@selector(boolValue)] && [v boolValue] ? 1 : 0;
        gPerf = p;
    }
    return p == 1;
}
- (BOOL)storedBoolForKey:(NSString *)key {
    if (CLDFeatureKey(key) && !CLDGuardOK()) return NO;
    if (CLDRemoteOff(key)) return NO;
    if (CLDAlwaysOn(key)) return YES;
    id v = [self cachedObjectForKey:key];
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : NO;
}
- (BOOL)boolForKey:(NSString *)key {
    if (gPerf != 0 && [self perfMode] && CLDHeavyBool(key)) return NO;
    return [self storedBoolForKey:key];
}
- (NSInteger)integerForKey:(NSString *)key {
    if (CLDRemoteOff(key)) return 0;
    if (gPerf != 0 && [self perfMode] && CLDHeavyInt(key)) return 0;
    id v = [self cachedObjectForKey:key];
    return [v respondsToSelector:@selector(integerValue)] ? [v integerValue] : 0;
}

- (void)setBool:(BOOL)value forKey:(NSString *)key {
    id cur = [_db objectForKey:key];
    if ([cur isKindOfClass:NSNumber.class] && [cur boolValue] == value && [cur integerValue] == (value ? 1 : 0)) return;
    [_db setBool:value forKey:key];
    [self notifyChanged];
}
- (void)setInteger:(NSInteger)value forKey:(NSString *)key {
    id cur = [_db objectForKey:key];
    if ([cur isKindOfClass:NSNumber.class] && [cur integerValue] == value) return;
    [_db setInteger:value forKey:key];
    [self notifyChanged];
}

- (id)objectForKey:(NSString *)key {
    if ([key isEqualToString:@"accent.custom"] || [key isEqualToString:@"accent.saturation"]) key=[self utPaletteKey:key];
    // «unset = on» features read the raw object; hand them an explicit off when locked.
    if (CLDFeatureKey(key) && !CLDGuardOK()) return @NO;
    if (CLDRemoteOff(key)) return @NO;
    if (gPerf != 0 && [self perfMode] && (CLDHeavyBool(key) || CLDHeavyInt(key))) return @NO;
    return [self cachedObjectForKey:key];
}
- (void)setObject:(id)value forKey:(NSString *)key {
    if ([key isEqualToString:@"accent.custom"] || [key isEqualToString:@"accent.saturation"]) key=[self utPaletteKey:key];
    if (value) [_db setObject:value forKey:key]; else [_db removeObjectForKey:key];
    [self notifyChanged];
}
// 2.1.47 (owner: «мод нагревает телефон»): a data cache (the badge server's lists, a count, what was seen last) is
// written without telling the whole app that its settings changed: every listener re-styled its screens for it,
// every 30-90 s. An unchanged value is not written at all.
- (void)setQuietObject:(id)value forKey:(NSString *)key {
    if ([key isEqualToString:@"accent.custom"] || [key isEqualToString:@"accent.saturation"]) key=[self utPaletteKey:key];
    if (!key) return;
    id cur = [_db objectForKey:key];
    if (cur == value || (value && [cur isEqual:value])) return;
    if (value) [_db setObject:value forKey:key]; else [_db removeObjectForKey:key];
    os_unfair_lock_lock(&gCacheLock);
    [gCache removeObjectForKey:key];
    os_unfair_lock_unlock(&gCacheLock);
}

// 2.1.6 (owner: «свой цвет интерфейса после перезапуска меняется на другой»): NSUserDefaults writes its file a little
// later; the mod's restart (exit right after a change) and a quick swipe-away could lose the last values. The suite
// is written out before every exit the mod makes and whenever TikTok leaves the screen.
- (void)flush { [_db synchronize]; }

- (void)registerDefaults:(NSDictionary<NSString *,id> *)defaults {
    [_db registerDefaults:defaults];
    CLDCacheClear();
}

#pragma mark - JSON export / import

// Ours by prefix; journals / caches / per-device state are not settings.
static BOOL CLDIsSettingKey(NSString *k) {
    if ([k isEqual:@"feed.mirror"] || [k isEqual:@"profile.quickSwitch"]) return NO;
    static NSArray *prefixes, *skip;
    static NSSet *portable;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        portable = [NSSet setWithArray:@[@"oled.blackUI", @"oled.intensity", @"oled.black", @"fx.press", @"camera.colorFlash", @"repost.own", @"design.style", @"ut.quick.order", @"ut.section.order",
            @"ut.eye", @"ut.hideLike", @"ut.hideShare", @"ut.hideCollect", @"ut.hideAvatar", @"ut.hideComment",
            @"ut.inboxName", @"ut.profile", @"ut.profileShapes", @"ut.ping", @"ut.stickers",
            @"ut.noShapes", @"ut.shape", @"ut.size", @"ut.tint", @"hide.tako", @"hide.topTabs", @"topTabs.new"]];
        prefixes = @[@"ghost.", @"autoScroll.", @"loader.", @"download.", @"like.", @"winter.", @"ut.decor.", @"perf.", @"profile.", @"particles.", @"cld.", @"app.", @"pip.", @"offline.", @"emoji.", @"links.", @"feature.", @"feed.", @"inbox.", @"stickers.", @"avatar.", @"font.", @"accent.", @"comments.", @"typing.", @"region.", @"videoMeta.", @"notices.", @"privacy.", @"flags.", @"sponsor.", @"chat.", @"video.", @"speed.", @"story.", @"vibe.",
                     @"motionBlur.", @"streak.", @"fun.", @"appIcon.", @"covers.", @"konata.", @"theme.", @"tabbar.", @"menu.", @"settings."];
        // konata.sound / konata.image name files that live only on this device.
        skip = @[@"streak.journal", @"streak.lastCheck", @"streak.state", @"streak.sent", @"streak.consent", @"streak.known",
                 @"streak.contacts", @"streak.convSent", @"streak.lastSent", @"konata.sound", @"konata.image"];
    });
    if (![k isKindOfClass:NSString.class]) return NO;
    if ([k hasPrefix:@"privacy.lock"] || [k hasPrefix:@"cld.lock."] || [k isEqual:@"app.icon"] ||
        [k hasPrefix:@"streak.lvl."] || [k hasPrefix:@"streak.ledger."] || [k hasPrefix:@"streak.petDay."] ||
        [k hasPrefix:@"streak.selected."] || [k hasPrefix:@"streak.excluded."] || [k hasPrefix:@"chat.folders"]) return NO;
    if ([portable containsObject:k]) return YES;
    for (NSString *s in skip) if ([k hasPrefix:s]) return NO;
    for (NSString *p in prefixes) if ([k hasPrefix:p]) return YES;
    return NO;
}

static BOOL CLDIsJSONValue(id v) {
    if ([v isKindOfClass:NSString.class] || [v isKindOfClass:NSNumber.class]) return YES;
    if ([v isKindOfClass:NSArray.class]) { for (id x in v) if (!CLDIsJSONValue(x)) return NO; return YES; }
    if ([v isKindOfClass:NSDictionary.class]) {
        for (id k in v) if (![k isKindOfClass:NSString.class] || !CLDIsJSONValue(v[k])) return NO;
        return YES;
    }
    return NO;
}

static BOOL UTTextList(id v) {
    if (![v isKindOfClass:NSArray.class]) return NO;
    for (id item in v) if (![item isKindOfClass:NSString.class]) return NO;
    return YES;
}

static NSString *UTRecipientOwner(void) {
    NSString *uid = UTAccount.shared.currentUID;
    return uid.length && uid.longLongValue > 0 ? uid : nil;
}
static BOOL UTExistingBackground(id name) {
    if (![name isKindOfClass:NSString.class] || ![name hasPrefix:@"comments-"] || ![name isEqual:[name lastPathComponent]]) return NO;
    NSURL *file = [CLDFilesDir(@"background") URLByAppendingPathComponent:name];
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];
    return [attrs[NSFileType] isEqual:NSFileTypeRegular] && [attrs[NSFileSize] unsignedLongLongValue] > 0;
}
static BOOL UTRecipientList(id list) {
    if (!UTTextList(list)) return NO;
    for (NSString *uid in list)
        if (!uid.length || [uid rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound) return NO;
    return YES;
}
static BOOL UTRestoreStreak(NSDictionary *values, NSString *owner) {
    if (!owner) return NO;
    return UTCanRestoreRecipients([values[@"recipientOwner"] isEqual:owner],
        UTRecipientList(values[[@"streak.selected." stringByAppendingString:owner]]),
        UTRecipientList(values[[@"streak.excluded." stringByAppendingString:owner]]),
        [@[@0,@1] containsObject:values[@"streak.recipient.mode"] ?: NSNull.null]);
}
static BOOL CLDValidSetting(NSString *key, id v, id expected) {
    if (!CLDIsJSONValue(v)) return NO;
    if ([key isEqual:@"comments.bg"]) return UTExistingBackground(v);
    if ([key isEqual:@"font.custom"]) return [v isEqual:@""] || UTValidTextFont(v);
    if ([key isEqual:@"emoji.font"]) return UTValidEmojiChoice(v);
    if ([key isEqual:@"konata.effect"]) return [v isEqual:@""] || [v isEqual:@"effect.png"];
    if ([key isEqual:@"konata.tapImage"]) return [v isEqual:@""] || [v isEqual:@"tap.png"];
    if ([key isEqual:@"design.style"]) return [@[@0,@2,@3,@4] containsObject:v];
    if ([key isEqual:@"konata.presets"]) {
        if (![v isKindOfClass:NSArray.class] || [v count] > 12) return NO;
        NSMutableSet *ids = [NSMutableSet set];
        for (NSDictionary *preset in v) {
            if (!UTValidPreset(preset) || [ids containsObject:preset[@"id"]]) return NO;
            [ids addObject:preset[@"id"]];
        }
        return YES;
    }
    if ([key isEqual:@"menu.sizes"] || [key isEqual:@"flags.overrides"]) {
        if (![v isKindOfClass:NSDictionary.class]) return NO;
        for (id item in [v allValues]) if (![item isKindOfClass:NSNumber.class] &&
            !([key isEqual:@"flags.overrides"] && [item isKindOfClass:NSString.class])) return NO;
        return YES;
    }
    if ([@[@"ut.quick.order", @"ut.section.order", @"hide.topTabs", @"menu.order", @"menu.pinned",
           @"privacy.lockedChats", @"avatar.myFiles", @"feed.blockedAuthors", @"feed.hashtags",
           @"konata.phrases", @"sponsor.extra", @"sponsor.phrases"] containsObject:key]) return UTTextList(v);
    if ([expected isKindOfClass:NSString.class] || [key hasPrefix:@"accent.custom"] ||
        [key hasPrefix:@"profile.stop"] || [@[@"ut.inboxName", @"comments.bg", @"app.icon",
        @"font.customCyrillic", @"konata.waveColor"] containsObject:key])
        return [v isKindOfClass:NSString.class];
    return [v isKindOfClass:NSNumber.class];
}

- (NSDictionary<NSString *, id> *)exportAll {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    NSDictionary *reg = [_db volatileDomainForName:NSRegistrationDomain];
    for (NSString *k in reg) if (CLDIsSettingKey(k) && CLDIsJSONValue(reg[k])) out[k] = reg[k];
    NSDictionary *mine = [_db persistentDomainForName:UnityTokPreferencesDomain()];
    for (NSString *k in mine) if (CLDIsSettingKey(k) && CLDIsJSONValue(mine[k])) out[k] = mine[k];
    NSString *owner = UTRecipientOwner();
    if (owner) {
        out[@"recipientOwner"] = owner;
        NSString *selected = [@"streak.selected." stringByAppendingString:owner];
        NSString *excluded = [@"streak.excluded." stringByAppendingString:owner];
        out[selected] = mine[selected] ?: @[];
        out[excluded] = mine[excluded] ?: mine[@"streak.consent"] ?: @[];
        out[@"streak.recipient.mode"] = mine[@"streak.recipient.mode"] ?: @0;
    }
    return out;
}

- (NSUInteger)importAll:(NSDictionary<NSString *, id> *)values {
    if (![values isKindOfClass:NSDictionary.class]) return 0;
    NSDictionary *defaults = [_db volatileDomainForName:NSRegistrationDomain];
    NSUInteger n = 0;
    NSString *owner = UTRecipientOwner();
    BOOL restoreRecipients = UTRestoreStreak(values,owner);
    if (restoreRecipients) {
        for (NSString *prefix in @[@"streak.selected.", @"streak.excluded."]) {
            NSString *key = [prefix stringByAppendingString:owner];
            [_db setObject:values[key] forKey:key];
            n++;
        }
        [_db setObject:values[@"streak.recipient.mode"] forKey:@"streak.recipient.mode"];
    }
    for (NSString *k in values) {
        if ([k isEqual:@"streak.recipient.mode"]) continue;
        id v = values[k];
        if (!CLDIsSettingKey(k) || !CLDValidSetting(k, v, defaults[k])) continue;
        if (!restoreRecipients && ([k isEqual:@"feature.streak"] || [k isEqual:@"streak.levelUp"])) v = @NO;
        [_db setObject:v forKey:k];
        n++;
    }
    // Older backups only carried theme.winter and the unqualified palette.
    id style = values[@"design.style"];
    if (n && (!style || CLDValidSetting(@"design.style",style,nil)) &&
        (style || [values[@"theme.winter"] isKindOfClass:NSNumber.class])) {
        BOOL legacy = !style || [style isEqual:@0];
        BOOL winter = legacy ? [values[@"theme.winter"] isEqual:@YES] : [style isEqual:@4];
        [_db setInteger:winter ? 4 : [style isEqual:@2] ? 2 : 3 forKey:@"design.style"];
        [_db setBool:winter forKey:@"theme.winter"];
        if (legacy) for (NSString *key in @[kAccent, @"accent.custom", @"accent.saturation"]) {
            NSString *target = [key stringByAppendingString:@".tiktok"];
            if (!values[target] && CLDValidSetting(key, values[key], defaults[key]))
                [_db setObject:values[key] forKey:target];
        }
    }
    if (n) {
        [self notifyChanged];
        [NSNotificationCenter.defaultCenter postNotificationName:@"UTBackupRestored" object:self];
    }
    return n;
}

@end

BOOL CLDPerfMode(void) { return [CLDSettings.shared perfMode]; }
