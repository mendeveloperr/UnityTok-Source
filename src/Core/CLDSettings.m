// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import "UnityTokPreferences.h"
#import "CLDSettings.h"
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
        gCache = [NSMutableDictionary dictionary];
        [NSNotificationCenter.defaultCenter addObserverForName:NSUserDefaultsDidChangeNotification object:nil queue:nil
                                                    usingBlock:^(__unused NSNotification *n) { CLDCacheClear(); }];
        NSUserDefaults *db = _db;
        for (NSString *n in @[@"UIApplicationDidEnterBackgroundNotification", @"UIApplicationWillTerminateNotification", @"UIApplicationWillResignActiveNotification"])
            [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(__unused NSNotification *x) { [db synchronize]; }];
    }
    return self;
}

// 2.1.40 «Режим производительности» (perf.mode; owner: «мод вырубает тяжёлые анимации и всё, что сильно влияет на
// производительность, при этом остаются лёгкие и красивые анимации»). While it is on, the heavy effects read as off, and
// what the user chose for them stays stored (the menu shows it, and it is back as soon as the mode is off):
// motion blur, motion cues, zero gravity, fake lags, Konata, the adaptive interface, the ambient glow, the flowing nicks
// and their particles, the feed's scroll effects. The glass bar drops its bent rim and the bent lens (CLDM3Hook.x).
static volatile int gPerf = -1;   // -1: not read since the last change
// 2.1.48 (owner: «у некоторых ни одна функция из «Смифно» не работает … режим производительности не должен вырубать функции,
// он должен оптимизировать их и уменьшать тяжёлые эффекты»): nothing reads as off any more. Each heavy module asks
// -perfMode itself and runs lighter (motion blur weaker at 30 Hz, ambient read once a second, konatas and zero gravity
// at 60 Hz, half the particles, the nick colour flow at 30 Hz).
static BOOL CLDHeavyBool(NSString *k) {
    return NO;
    static NSSet<NSString *> *keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        keys = [NSSet setWithArray:@[@"fun.motionBlur", @"fun.motionCues", @"fun.zeroG", @"fun.lags", @"feature.konata",
                                     @"feature.adaptiveUI", @"video.ambient"]];
    });
    return k && [keys containsObject:k];
}
static BOOL CLDHeavyInt(__unused NSString *k) { return NO; }

- (void)notifyChanged {
    gPerf = -1;
    CLDCacheClear();
    [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:self];
}

#pragma mark - Appearance

- (CLDMode)mode     { return (CLDMode)[_db integerForKey:kMode]; }
// Material retains the original domain. Other systems get isolated choices.
- (NSString *)utPaletteKey:(NSString *)base {
    NSInteger style=[_db integerForKey:@"design.style"];
    if(style==3)return [base stringByAppendingString:@".tiktok"];
    if(style==2)return [base stringByAppendingString:@".nothing"];
    if([_db boolForKey:@"theme.winter"])return [base stringByAppendingString:@".winter"];
    return base;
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
    static NSArray *prefixes, *skip;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        prefixes = @[@"cld.", @"app.", @"pip.", @"offline.", @"emoji.", @"links.", @"feature.", @"feed.", @"inbox.", @"stickers.", @"avatar.", @"font.", @"accent.", @"comments.", @"typing.", @"region.", @"videoMeta.", @"notices.", @"privacy.", @"flags.", @"sponsor.", @"chat.", @"video.", @"speed.", @"story.", @"vibe.",
                     @"oled.", @"motionBlur.", @"streak.", @"fun.", @"appIcon.", @"covers.", @"konata.", @"theme.", @"tabbar.", @"menu.", @"settings."];
        // konata.sound / konata.image name files that live only on this device.
        skip = @[@"streak.journal", @"streak.lastCheck", @"streak.state", @"streak.sent", @"streak.consent", @"streak.known",
                 @"streak.contacts", @"streak.convSent", @"streak.lastSent", @"konata.sound", @"konata.image"];
    });
    if (![k isKindOfClass:NSString.class]) return NO;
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

- (NSDictionary<NSString *, id> *)exportAll {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    NSDictionary *reg = [_db volatileDomainForName:NSRegistrationDomain];
    for (NSString *k in reg) if (CLDIsSettingKey(k) && CLDIsJSONValue(reg[k])) out[k] = reg[k];
    NSDictionary *mine = [_db persistentDomainForName:UnityTokPreferencesDomain()];
    for (NSString *k in mine) if (CLDIsSettingKey(k) && CLDIsJSONValue(mine[k])) out[k] = mine[k];
    return out;
}

- (NSUInteger)importAll:(NSDictionary<NSString *, id> *)values {
    NSUInteger n = 0;
    for (NSString *k in values) {
        id v = values[k];
        if (!CLDIsSettingKey(k) || !CLDIsJSONValue(v)) continue;
        [_db setObject:v forKey:k];
        n++;
    }
    if (n) [self notifyChanged];
    return n;
}

@end

BOOL CLDPerfMode(void) { return [CLDSettings.shared perfMode]; }
