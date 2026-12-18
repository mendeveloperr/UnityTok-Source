#pragma once
#import <Foundation/Foundation.h>

// Keep the existing domain so updates and rollbacks share the same data.
static inline NSString *UnityTokPreferencesDomain(void) {
    return @"com.claudetok.ios.settings";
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
