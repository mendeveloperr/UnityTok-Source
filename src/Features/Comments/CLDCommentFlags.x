// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import <UIKit/UIKit.h>
#import <os/lock.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
%hook TTKABTest
+ (long long)enableCommentRepost {
    return [CLDSettings.shared boolForKey:@"comments.repost"] ? 1 : %orig;
}
+ (BOOL)commentRepostEnabledAnyMode {
    return [CLDSettings.shared boolForKey:@"comments.repost"] ? YES : %orig;
}
%end

@interface BDABTestManager : NSObject
+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure;
@end

// 2.1.4 «Редактор флагов TikTok» (owner: «включение скрытых функций TikTok через его флаги»): every key TikTok asks
// the experiment SDK for is remembered with its value (CLDFlagsSeen, for the editor), and an override the user set
// (flags.overrides {key: value}) is answered instead. Only keys TikTok really reads — nothing is invented.
static NSMutableDictionary<NSString *, id> *gFlagsSeen;
static NSMutableSet<NSString *> *gFlagsFresh;   // 2.1.7: asked in THIS run (the rest is remembered from earlier runs)
static os_unfair_lock gFlagsLock = OS_UNFAIR_LOCK_INIT;
// 2.1.7 (owner: «добавь встроенный редактор A/B-флагов»): the editor was empty until TikTok had been used for a while in
// this run. The keys and values are kept on disk now (Caches, written when TikTok goes to the background), so the list
// is there at once; keys TikTok asked for in this run are marked.
static NSString *CLDFlagsFile(void) {
    return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"UnityTok-flags.plist"];
}
static void CLDFlagsLoad(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:CLDFlagsFile()];
        os_unfair_lock_lock(&gFlagsLock);
        if (!gFlagsSeen) gFlagsSeen = [NSMutableDictionary dictionary];
        if (!gFlagsFresh) gFlagsFresh = [NSMutableSet set];
        if ([saved isKindOfClass:NSDictionary.class])
            for (NSString *k in saved) if ([k isKindOfClass:NSString.class] && !gFlagsSeen[k]) gFlagsSeen[k] = saved[k];
        os_unfair_lock_unlock(&gFlagsLock);
    });
}
static void CLDFlagsSave(void) {
    os_unfair_lock_lock(&gFlagsLock);
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *k in gFlagsSeen) {
        id v = gFlagsSeen[k];
        // Only what a property list can hold (numbers, strings, plain arrays / dictionaries); NSNull → empty string.
        if (v == NSNull.null) v = @"";
        if ([NSPropertyListSerialization propertyList:v isValidForFormat:NSPropertyListBinaryFormat_v1_0]) out[k] = v;
    }
    os_unfair_lock_unlock(&gFlagsLock);
    [out writeToFile:CLDFlagsFile() atomically:YES];
}
NSDictionary<NSString *, id> *CLDFlagsSeen(void) {
    CLDFlagsLoad();
    os_unfair_lock_lock(&gFlagsLock);
    NSDictionary *d = [gFlagsSeen copy] ?: @{};
    os_unfair_lock_unlock(&gFlagsLock);
    return d;
}
BOOL CLDFlagFresh(NSString *key) {
    os_unfair_lock_lock(&gFlagsLock);
    BOOL f = [gFlagsFresh containsObject:key];
    os_unfair_lock_unlock(&gFlagsLock);
    return f;
}
static id CLDFlagOverride(NSString *key) {
    static NSDictionary *cache; static CFTimeInterval at;
    CFTimeInterval now = CACurrentMediaTime();
    if (!cache || now - at > 2) {
        id o = [CLDSettings.shared objectForKey:@"flags.overrides"];
        cache = [o isKindOfClass:NSDictionary.class] ? o : @{};
        at = now;
    }
    return cache.count ? cache[key] : nil;
}

%hook BDABTestManager
+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure {
    id v = %orig;
    @try {
        if ([key isKindOfClass:NSString.class]) {
            os_unfair_lock_lock(&gFlagsLock);
            if (!gFlagsSeen) gFlagsSeen = [NSMutableDictionary dictionary];
            if (!gFlagsFresh) gFlagsFresh = [NSMutableSet set];
            if (gFlagsSeen.count < 8000 || gFlagsSeen[key]) { gFlagsSeen[key] = v ?: NSNull.null; [gFlagsFresh addObject:key]; }
            os_unfair_lock_unlock(&gFlagsLock);
            id o = CLDFlagOverride(key);
            if (o) return o;
            // 2.1.12 (the reference's way): two of the mod's functions are TikTok's own, switched on through its experiments.
            //  enable_self_repost — «Репост своих видео»: TikTok itself offers and makes the repost of your own video;
            //  profile_left_align — «Новый вид профиля»: TikTok's own left-aligned profile header (avatar on the left).
            if ([key isEqualToString:@"enable_self_repost"]) {
                id on = [CLDSettings.shared objectForKey:@"repost.own"];
                if (!on || [on boolValue]) return @1;
            } else if ([key isEqualToString:@"profile_left_align"] && ([CLDSettings.shared boolForKey:@"feature.m3Profile"] || [CLDSettings.shared boolForKey:@"ut.profile"])) {
                return @1;
            }
        }
        // 2.1.55 (owner: «через A/B-флаги принудительно вруби цветную вспышку»; the reference's value): TikTok's selfie fill
        // light with its colour and brightness choice.
        if ([key isEqualToString:@"studio_selfie_fill_light_config"]) {
            id on = [CLDSettings.shared objectForKey:@"camera.colorFlash"];
            if (!on || [on boolValue])
                return @"{\"support_selfie_light_adjust\":true,\"selfie_fill_light_persist_memory\":true,\"selfie_fill_light_tab_memory\":true,"
                       @"\"selfie_fill_light_shutter_ring_shadow_order_fix\":true,\"lazy_load_flash_front_scene\":true,\"auto_adjust_full_brightness\":true}";
        }
        // 2.1.55 (owner: «принудительно вруби функции репостов комментов, отправку комментов, как в эталоне»): the three
        // keys the reference answers — the repost entry under the older and the newer flag, and a voice comment's repost.
        // On unless switched off (comments.repost).
        id cr = [CLDSettings.shared objectForKey:@"comments.repost"];
        if (![key isKindOfClass:NSString.class] || (cr && ![cr boolValue])) return v;
        static int logged;
        if ([key isEqualToString:@"tt_comment_repost"] || [key isEqualToString:@"tt_comment_repost_interaction"] || [key isEqualToString:@"tt_audio_comment_repost"]) {
            if ([v respondsToSelector:@selector(integerValue)] && [v integerValue] == 1) return v;
            if (logged++ < 6) CLDLog(@"repost ab: %@ asked (TikTok: %@) → 1", key, v);
            return @1;
        }
    } @catch (__unused NSException *e) {}
    return v;
}
%end

// 2.1.1 version gate: a revoked version installs none of these hooks (explicit %ctor instead of Logos auto-init).
BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *n) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ CLDFlagsLoad(); CLDFlagsSave(); });
    }];
}
