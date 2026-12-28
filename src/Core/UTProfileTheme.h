#pragma once
#import "CLDTheme.h"
#import "CLDSettings.h"

// Keep the user's Material configuration intact when temporarily using Nothing.
static inline BOOL UTNothingProfile(void) {
    return CLDTheme.shared.design == CLDDesignNothing;
}
static inline BOOL UTPortraitEnabled(void) {
    return UTNothingProfile() || [CLDSettings.shared boolForKey:@"ut.profile"];
}
static inline BOOL UTLegacyProfileEnabled(void) {
    return !UTNothingProfile() && [CLDSettings.shared boolForKey:@"feature.m3Profile"];
}
