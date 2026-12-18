// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "UTFeedOptions.h"


static BOOL UTDescriptionOn(void) { return [CLDSettings.shared boolForKey:@"feed.foldDescription"]; }
static NSInteger UTFoldedLines(void) { return UTOption(@"feed.descriptionLines", 1, 3) + 1; }

// Do not ask the label manager to resolve expansion during its own layout.
static __thread BOOL utReadingLines;
%hook AWEPlayInteractionDescriptionElement
- (NSUInteger)descriptionNumberOfLines {
    if (utReadingLines || !UTDescriptionOn()) return %orig;
    utReadingLines=YES;
    @try {
        NSUInteger original=%orig;
        return [CLDSafeKV(self, @"isExpand") boolValue] ? original : (NSUInteger)UTFoldedLines();
    } @finally { utReadingLines=NO; }
}
- (void)setDescriptionNumberOfLines:(NSInteger)lines {
    if (utReadingLines || lines<=0 || !UTDescriptionOn()) { %orig; return; }
    utReadingLines=YES;
    @try {
        if (![CLDSafeKV(self, @"isExpand") boolValue]) lines=UTFoldedLines();
        %orig(lines);
    } @finally { utReadingLines=NO; }
}
%end

BOOL CLDModDisabled(void);
%ctor { if (!CLDModDisabled()) { %init; } }
