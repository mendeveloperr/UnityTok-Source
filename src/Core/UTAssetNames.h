#pragma once
#import <Foundation/Foundation.h>
#include <unistd.h>

// Keep file names from JSON backups separate from paths chosen by the system picker.
static NSString *const UTFontPattern = @"(?i)(?!emoji-)[^/\\\\:\\x00-\\x1f]+\\.(?:ttf|otf|ttc|otc)";
static NSString *const UTPresetIDPattern = @"[0-9]{1,19}";
static NSString *const UTPresetFilePattern = @"(?:image\\.png|sound\\.[a-zA-Z0-9]{1,16})";

static inline BOOL UTAssetMatches(id value, NSString *pattern) {
    return [value isKindOfClass:NSString.class] &&
        [[NSPredicate predicateWithFormat:@"SELF MATCHES %@", pattern] evaluateWithObject:value];
}

static inline BOOL UTValidTextFont(id value) {
    return UTAssetMatches(value, UTFontPattern);
}

static inline BOOL UTValidEmojiChoice(id value) {
    return [value isKindOfClass:NSString.class] &&
        [@[@"", @"twemoji", @"noto", @"blobmoji", @"custom"] containsObject:value];
}

static inline BOOL UTValidPreset(id preset) {
    if (![preset isKindOfClass:NSDictionary.class] || !UTAssetMatches(preset[@"id"], UTPresetIDPattern) ||
        ![preset[@"name"] isKindOfClass:NSString.class]) return NO;
    for (id value in [preset allValues]) if (![value isKindOfClass:NSString.class]) return NO;
    for (NSString *key in @[@"image", @"sound"]) {
        NSString *file = preset[key];
        if (!file) return NO;
        if (!file.length) continue;
        NSString *leaf = file.lastPathComponent;
        if (!UTAssetMatches(leaf, UTPresetFilePattern) || ![leaf.stringByDeletingPathExtension isEqual:key] ||
            ![file isEqual:[NSString stringWithFormat:@"presets/%@/%@", preset[@"id"], leaf]]) return NO;
    }
    return YES;
}

// The app's asset folders are visible in Files. Refuse symbolic links and directories
// at file destinations even when the name came from an older, already saved setting.
static inline NSURL *UTAssetFile(NSURL *root, NSString *relative) {
    if (!root.isFileURL || ![relative isKindOfClass:NSString.class] || !relative.length) return nil;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *url = root;
    for (NSString *part in [relative componentsSeparatedByString:@"/"]) {
        if (!part.length || [part isEqual:@"."] || [part isEqual:@".."] ||
            [part containsString:@"\\"] || [part rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
        NSString *kind = [fm attributesOfItemAtPath:url.path error:nil].fileType;
        if (![kind isEqual:NSFileTypeDirectory]) return nil;
        url = [url URLByAppendingPathComponent:part isDirectory:NO];
    }
    NSString *type = [fm attributesOfItemAtPath:url.path error:nil].fileType;
    return (!type || [type isEqual:NSFileTypeRegular]) ? url : nil;
}

static inline void UTRemoveAssetFile(NSURL *file) {
    if (file.isFileURL) unlink(file.fileSystemRepresentation);
}
