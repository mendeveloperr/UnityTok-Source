#pragma once
#import <Foundation/Foundation.h>

// Reuse a unique legacy mod suite on upgrades. Fresh installs use UnityTok.
static inline NSString *UnityTokPreferencesDomain(void) {
    static NSString *domain;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        domain = @"com.unitytok.ios.settings";
        NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences"];
        NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil];
        if ([files containsObject:[domain stringByAppendingPathExtension:@"plist"]]) return;
        NSString *candidate = nil;
        for (NSString *file in files) {
            if (![file hasPrefix:@"com."] || ![file hasSuffix:@"tok.ios.settings.plist"] ||
                [file componentsSeparatedByString:@"."].count != 5) continue;
            if (candidate) return;
            candidate = file.stringByDeletingPathExtension;
        }
        if (candidate) domain = [candidate copy];
    });
    return domain;
}

static inline NSUserDefaults *UnityTokPreferences(void) {
    return [[NSUserDefaults alloc] initWithSuiteName:UnityTokPreferencesDomain()];
}

static inline NSUserDefaults *UnityTokPreferencesOrStandard(void) {
    return UnityTokPreferences() ?: NSUserDefaults.standardUserDefaults;
}

// Only report numeric display options. New settings are private by default.
static inline NSString *UnityTokDisplayDiagnostics(void) {
    NSDictionary *values = [UnityTokPreferences() persistentDomainForName:UnityTokPreferencesDomain()];
    NSMutableString *result = [NSMutableString string];
    for (NSString *name in @[@"avatar.spin", @"feed.pauseEnabled", @"feed.seekEnabled",
                             @"font.scalePct", @"settings.hapticsEnabled", @"settings.radius",
                             @"settings.spinChips", @"settings.touchWave", @"theme.winter",
                             @"video.ambient", @"video.dynamic"]) {
        id value = values[name];
        if ([value isKindOfClass:NSNumber.class]) [result appendFormat:@"%@=%@\n", name, value];
    }
    return result;
}
