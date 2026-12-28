// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import <UIKit/UIKit.h>
// Ad hiding — filters paid ads («Реклама» / «Sponsored») out of the feed before
// they are shown. Gated by feature.hideAds.
//
// Feed pages arrive as `awemeList` (array of AWEAwemeModel) on three response
// models in 47.5.0: AWEAwemeResponseModel (classic), TTKFeedBaseResponseModel and
// TTKFeedDataResponseResult (the newer For-You pipeline). Mantle fills them via
// KVC, which goes through -setAwemeList:, so filtering the setter covers both
// parsing and later reassignment.
//
// An entry is an ad if isAds, isAdsOrPseudoAds, or its promote tag says it is an
// ad label. Soft/organic promotions (isSoftAds) are left alone.
//
// The Following feed (and client-side inserted ads) do not all go through these setters,
// so the model itself is also dropped when TikTok builds it from JSON:
// -[AWEAwemeModel initWithDictionary:error:] returns nil for an ad (the approach other
// TikTok tweaks use). The same filter hides LIVE entries (feature.hideLive: isLive /
// awemeType 101) and AI-labelled videos (feature.hideAI: aigcInfoModel.createByAI or an
// AIGC label).
//
// VERIFY ON DEVICE: that the For-You feed goes through one of these models, and that a
// nil model is skipped (not an empty page) by the Following feed's parser.
#import "UnityTokInterfaces.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL CLDIsAd(id a) {
    @try {
        if (((AWEAwemeModel *)a).isAds) return YES;
        SEL pseudo = sel_registerName("isAdsOrPseudoAds");
        if ([a respondsToSelector:pseudo] && ((BOOL (*)(id, SEL))objc_msgSend)(a, pseudo)) return YES;
        id tag = ((AWEAwemeModel *)a).promoteTagInfo;
        SEL label = sel_registerName("isPromoteAdLabel");
        if ([tag respondsToSelector:label] && ((BOOL (*)(id, SEL))objc_msgSend)(tag, label)) return YES;
    } @catch (__unused NSException *e) {}
    return NO;
}

static BOOL CLDIsLive(id a) {
    @try {
        if ([a respondsToSelector:@selector(isLive)] && ((BOOL (*)(id, SEL))objc_msgSend)(a, @selector(isLive))) return YES;
        id t = [a valueForKey:@"awemeType"];
        return [t respondsToSelector:@selector(integerValue)] && [t integerValue] == 101;
    } @catch (__unused NSException *e) { return NO; }
}

static BOOL CLDIsAI(id a) {
    @try {
        id info = [a valueForKey:@"aigcInfoModel"];
        if (!info) return NO;
        return [[info valueForKey:@"createByAI"] boolValue] || [[info valueForKey:@"aigcLabelType"] integerValue] > 0;
    } @catch (__unused NSException *e) { return NO; }
}

// «Фильтр по хэштегам» (feature.hashtagFilter, list feed.hashtags — lowercase, no «#»; owner
// 0.42): a recommended video carrying any of them is left out of the feed lists. The tags
// come from the caption text and TikTok's own hashtag entries (textExtra → hashtagName).
static NSArray<NSString *> *CLDBlockedTags(void) {
    if (![CLDSettings.shared boolForKey:@"feature.hashtagFilter"]) return nil;
    id v = [CLDSettings.shared objectForKey:@"feed.hashtags"];
    return [v isKindOfClass:NSArray.class] && [v count] ? v : nil;
}

static BOOL CLDHasBlockedTag(id a, NSArray<NSString *> *tags) {
    NSMutableSet<NSString *> *have = [NSMutableSet set];
    @try {
        for (NSString *k in @[@"textExtras", @"textExtra"]) {
            id list = [a respondsToSelector:NSSelectorFromString(k)] ? [a valueForKey:k] : nil;
            if (![list isKindOfClass:NSArray.class]) continue;
            for (id e in (NSArray *)list) {
                id n = [e respondsToSelector:NSSelectorFromString(@"hashtagName")] ? [e valueForKey:@"hashtagName"] : nil;
                if ([n isKindOfClass:NSString.class] && [n length]) [have addObject:[n lowercaseString]];
            }
        }
        for (NSString *k in @[@"descriptionString", @"desc", @"itemTitle"]) {
            id t = [a respondsToSelector:NSSelectorFromString(k)] ? [a valueForKey:k] : nil;
            if (![t isKindOfClass:NSString.class]) continue;
            for (NSString *w in [[t lowercaseString] componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet])
                if ([w hasPrefix:@"#"] && w.length > 1) [have addObject:[w substringFromIndex:1]];
        }
    } @catch (__unused NSException *e) {}
    for (NSString *t in tags) if ([have containsObject:t]) return YES;
    return NO;
}

// 0.90 (owner: «функция, которая скрывает рекламу, пусть скрывает и официальную рекламу ИИ-сериалов от
// TikTok»): TikTok's own promos of its short-drama / series products (PineDrama, TikTok Minis, «сериалы») are
// not flagged isAds — they come as ordinary posts whose anchor points into the drama product, often posted
// by TikTok's official accounts and AI-labelled. Detected by those markers (a creator's own «series» video
// without such an anchor is left alone). Under «Скрывать рекламу».
static BOOL CLDHasDramaWord(NSString *t) {
    if (![t isKindOfClass:NSString.class] || !t.length) return NO;
    NSString *l = t.lowercaseString;
    for (NSString *w in @[@"drama", @"playlet", @"pinedrama", @"tiktokminis", @"tiktok minis", @"minis://",
                          @"shortseries", @"short_series", @"сериал", @"мини-сериал"])
        if ([l containsString:w]) return YES;
    return NO;
}
static BOOL CLDAnchorsSayDrama(id anchors) {
    NSArray *list = [anchors isKindOfClass:NSArray.class] ? anchors : (anchors ? @[anchors] : @[]);
    for (id an in list) {
        for (NSString *k in @[@"keyword", @"title", @"schema", @"url", @"extra", @"type", @"anchorType", @"component_key", @"componentKey", @"id"]) {
            id v = nil;
            @try {
                if ([an isKindOfClass:NSDictionary.class]) v = ((NSDictionary *)an)[k];
                else if ([an respondsToSelector:NSSelectorFromString(k)]) v = [an valueForKey:k];
            } @catch (__unused NSException *e) {}
            if ([v isKindOfClass:NSNumber.class]) v = [v stringValue];
            if (CLDHasDramaWord(v)) return YES;
        }
    }
    return NO;
}
static NSSet<NSString *> *CLDOfficialAccounts(void) {
    static NSSet *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [NSSet setWithArray:@[@"tiktok", @"pinedrama", @"pinedrama_official", @"tiktokminis",
                                                       @"tiktok_minis", @"tiktokseries", @"tiktok_series", @"tiktokdrama"]]; });
    return s;
}
// From the feed JSON (initWithDictionary:) — the most reliable place.
static BOOL CLDIsSeriesPromoDict(NSDictionary *d) {
    if (![d isKindOfClass:NSDictionary.class]) return NO;
    for (NSString *k in @[@"short_drama_info", @"shortDramaInfo", @"playlet_info", @"drama_info", @"pine_drama_info", @"minis_info"]) {
        id v = d[k];
        if (v && v != NSNull.null && !([v isKindOfClass:NSDictionary.class] && [(NSDictionary *)v count] == 0)) return YES;
    }
    if (CLDAnchorsSayDrama(d[@"anchors"]) || CLDAnchorsSayDrama(d[@"anchor_info"])) return YES;
    id author = d[@"author"];
    NSString *uid = [author isKindOfClass:NSDictionary.class] ? author[@"unique_id"] : nil;
    if ([uid isKindOfClass:NSString.class] && [CLDOfficialAccounts() containsObject:uid.lowercaseString]) return YES;
    return NO;
}
// From the model (the setAwemeList: path).
static BOOL CLDIsSeriesPromo(id a) {
    @try {
        for (NSString *k in @[@"i18nAnchors", @"anchorInfo", @"anchorModel"])
            if ([a respondsToSelector:NSSelectorFromString(k)] && CLDAnchorsSayDrama([a valueForKey:k])) return YES;
        id author = [a respondsToSelector:@selector(author)] ? [a valueForKey:@"author"] : nil;
        id uid = author && [author respondsToSelector:NSSelectorFromString(@"uniqueID")] ? [author valueForKey:@"uniqueID"] : nil;
        if ([uid isKindOfClass:NSString.class] && [CLDOfficialAccounts() containsObject:[uid lowercaseString]]) return YES;
    } @catch (__unused NSException *e) {}
    return NO;
}

// Should this feed entry go? (ads / LIVE / AI, each by its own switch)
static BOOL CLDDrop(id a) {
    CLDSettings *s = CLDSettings.shared;
    return ([s boolForKey:@"feature.hideAds"] && (CLDIsAd(a) || CLDIsSeriesPromo(a))) || ([s boolForKey:@"feature.hideLive"] && CLDIsLive(a))
        || ([s boolForKey:@"feature.hideAI"] && CLDIsAI(a));
}

// 2.1.4 (owner: «чёрный список и фильтры: скрытие авторов, подборок или хештегов в ленте»; «без повторов в ленте:
// уже просмотренные видео не возвращаются в «Рекомендации»»). Only the feeds (TTKFeed… responses), never profiles
// or search, so a blocked author's own page and an already-watched video in a profile stay reachable.
//   feed.blockedAuthors  @handles (lowercase, no «@»)        feed.hideMixes  videos that belong to a «подборка»
//   feed.noRepeats       a video shown in the feed before is not served again (last 5000, kept across launches)
static NSString *CLDAuthorHandle(id a) {
    id u = nil;
    @try { u = [a valueForKey:@"author"]; } @catch (__unused NSException *e) {}
    for (NSString *k in @[@"uniqueID", @"customID", @"uniqueId"]) {
        id v = nil;
        @try { if ([u respondsToSelector:NSSelectorFromString(k)]) v = [u valueForKey:k]; } @catch (__unused NSException *e) {}
        if ([v isKindOfClass:NSString.class] && [v length]) return [(NSString *)v lowercaseString];
    }
    return nil;
}
static NSString *CLDAwemeID(id a) {
    for (NSString *key in @[@"itemID", @"awemeId", @"awemeID"]) {
        @try {
            if (![a respondsToSelector:NSSelectorFromString(key)]) continue;
            id v = [a valueForKey:key];
            if ([v respondsToSelector:@selector(stringValue)]) v = [v stringValue];
            if ([v isKindOfClass:NSString.class] && [v length]) return v;
        } @catch (__unused NSException *e) {}
    }
    return nil;
}
static BOOL CLDInMix(id a) {
    for (NSString *k in @[@"mixInfo", @"playlistInfo"]) {
        id v = nil;
        @try { if ([a respondsToSelector:NSSelectorFromString(k)]) v = [a valueForKey:k]; } @catch (__unused NSException *e) {}
        if (v && v != NSNull.null) return YES;
    }
    return NO;
}

static NSMutableOrderedSet<NSString *> *gSeen;
// 2.1.48 (owner: «при заходе именно в первом видео багается звук: листаю самое первое видео, его звук накладывается на
// звук следующего, а потом пропадает»): TikTok plays its cached first video at once (marked seen as it shows), then the
// fresh feed page arrives with that same video first — and it was filtered out as «already seen» while it played: its
// player lost its cell and went on under the next video. The last few videos shown are never filtered.
static NSMutableArray<NSString *> *gRecentShown;
static void CLDSeenLoad(void) {
    if (gSeen) return;
    NSArray *a = [NSUserDefaults.standardUserDefaults arrayForKey:@"cld.feed.seen"];
    gSeen = [NSMutableOrderedSet orderedSetWithArray:[a isKindOfClass:NSArray.class] ? a : @[]];
}
void CLDFeedMarkSeen(id aweme) {
    if (![CLDSettings.shared boolForKey:@"feed.noRepeats"]) return;
    NSString *aid = CLDAwemeID(aweme);
    if (!aid.length) return;
    if (!gRecentShown) gRecentShown = [NSMutableArray array];
    [gRecentShown removeObject:aid];
    [gRecentShown addObject:aid];
    if (gRecentShown.count > 4) [gRecentShown removeObjectAtIndex:0];
    CLDSeenLoad();
    if ([gSeen containsObject:aid]) return;
    [gSeen addObject:aid];
    if (gSeen.count > 5000) [gSeen removeObjectsInRange:NSMakeRange(0, gSeen.count - 5000)];
}
static void CLDSeenSave(void) {
    if (gSeen) [NSUserDefaults.standardUserDefaults setObject:gSeen.array forKey:@"cld.feed.seen"];
}

static NSArray *CLDFilterFeedOnly(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    id blockedObj = [st objectForKey:@"feed.blockedAuthors"];
    NSSet *blocked = [blockedObj isKindOfClass:NSArray.class] && [blockedObj count] ? [NSSet setWithArray:blockedObj] : nil;
    BOOL mixes = [st boolForKey:@"feed.hideMixes"], seen = [st boolForKey:@"feed.noRepeats"];
    if ((!blocked && !mixes && !seen) || ![list isKindOfClass:NSArray.class] || !list.count) return list;
    if (seen) CLDSeenLoad();
    Class awemeCls = objc_getClass("AWEAwemeModel");
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:list.count];
    NSUInteger byAuthor = 0, byMix = 0, bySeen = 0;
    for (id a in list) {
        if ([a isKindOfClass:awemeCls]) {
            NSString *h = blocked ? CLDAuthorHandle(a) : nil;
            if (h && [blocked containsObject:h]) { byAuthor++; continue; }
            if (mixes && CLDInMix(a)) { byMix++; continue; }
            NSString *aid = seen ? CLDAwemeID(a) : nil;
            if (aid && [gSeen containsObject:aid] && ![gRecentShown containsObject:aid]) { bySeen++; continue; }
        }
        [kept addObject:a];
    }
    if (kept.count == list.count) return list;
    static int n; if (n++ < 8) CLDLog(@"feed filter: authors %lu, mixes %lu, already seen %lu", (unsigned long)byAuthor, (unsigned long)byMix, (unsigned long)bySeen);
    return kept;
}

static NSArray *CLDFilterAds(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    NSArray<NSString *> *tags = CLDBlockedTags();
    if (![st boolForKey:@"feature.hideAds"] && ![st boolForKey:@"feature.hideLive"] && ![st boolForKey:@"feature.hideAI"] && !tags) return list;
    if (![list isKindOfClass:NSArray.class] || list.count == 0) return list;

    Class awemeCls = objc_getClass("AWEAwemeModel");
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:list.count];
    NSUInteger removed = 0;
    for (id a in list) {
        if ([a isKindOfClass:awemeCls] && (CLDDrop(a) || (tags && CLDHasBlockedTag(a, tags)))) { removed++; continue; }
        [kept addObject:a];
    }
    if (!removed) return list;                 // nothing changed → hand back the original
    CLDLog(@"hid %lu ad / LIVE / AI / hashtag item(s) from feed", (unsigned long)removed);
    return kept;
}

// A response can pass through several setters. Keep its marker on reassignment
// of the empty array, and clear it when a populated page replaces it.
static char kFilteredPage, kFeedAttempts;
static NSArray *CLDFilterPage(id response, NSArray *list, BOOL feedOnly) {
    NSArray *kept = CLDFilterAds(list);
    if (feedOnly) kept = CLDFilterFeedOnly(kept);
    if ([list isKindOfClass:NSArray.class] && list.count)
        objc_setAssociatedObject(response, &kFilteredPage, kept.count ? nil : @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return kept;
}

%hook AWEAwemeResponseModel
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterPage(self, awemeList, NO));
}
%end

%hook TTKFeedBaseResponseModel
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterPage(self, awemeList, YES));
}
%end

%hook TTKFeedDataResponseResult
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterPage(self, awemeList, YES));
}
%end

%hook TTKFeedDataService
- (void)dataController:(id)controller didReceiveRequestWithType:(NSInteger)type response:(id)response error:(id)error {
    %orig;
    if (!controller) return;
    id service = self;
    // Let the service commit the cursor and finish the current request first.
    dispatch_async(dispatch_get_main_queue(), ^{
        @try {
            if ([service valueForKey:@"dataController"] != controller) return;
            BOOL filtered = response && objc_getAssociatedObject(response, &kFilteredPage) != nil;
            // Parsing can reject every ad, LIVE or AI item before setAwemeList:.
            // Only advance an unmarked empty response if pagination is still open.
            if (!error && !filtered && [response respondsToSelector:NSSelectorFromString(@"awemeList")]) {
                id items = [response valueForKey:@"awemeList"];
                CLDSettings *settings = CLDSettings.shared;
                filtered = [items isKindOfClass:NSArray.class] && ![items count] &&
                    ([settings boolForKey:@"feature.hideAds"] || [settings boolForKey:@"feature.hideLive"] ||
                     [settings boolForKey:@"feature.hideAI"]) && [[service valueForKey:@"loadMoreHasMore"] boolValue];
            }
            if (error || !filtered) {
                objc_setAssociatedObject(controller, &kFeedAttempts, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                return;
            }
            NSUInteger attempts = [objc_getAssociatedObject(controller, &kFeedAttempts) unsignedIntegerValue];
            SEL more = NSSelectorFromString(@"_loadMore");
            if (attempts >= 3 || ![service respondsToSelector:more] ||
                [[service valueForKey:@"isRequestOnAir"] boolValue]) return;
            if ([response respondsToSelector:NSSelectorFromString(@"hasMore")] &&
                ![[response valueForKey:@"hasMore"] boolValue]) return;
            objc_setAssociatedObject(controller, &kFeedAttempts, @(attempts + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            ((void (*)(id, SEL))objc_msgSend)(service, more);
        } @catch (__unused NSException *e) {}
    });
}
%end

%hook AWEAwemeModel
- (id)initWithDictionary:(NSDictionary *)dict error:(NSError **)error {
    id m = %orig;
    @try {
        if (m && [CLDSettings.shared boolForKey:@"feature.hideAds"] && CLDIsSeriesPromoDict(dict)) {
            static int k; if (k++ < 5) CLDLog(@"dropped TikTok series/drama promo at parse (author %@)", [dict[@"author"] isKindOfClass:NSDictionary.class] ? dict[@"author"][@"unique_id"] : @"?");
            return nil;
        }
        if (m && CLDDrop(m)) { static int n; if (n++ < 5) CLDLog(@"dropped a feed item at parse (ad/LIVE/AI)"); return nil; }
    } @catch (__unused NSException *e) {}
    return m;
}
%end

// 2.1.4 (owner: «фильтры уведомлений»): «Активность» leaves out the kinds switched off — likes, comments, new
// followers, mentions (AWENotificationModel.diggNotice / commentNotice / followNotice / atNotice).
static NSArray *CLDFilterNotices(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    BOOL likes = [st boolForKey:@"notices.hideLikes"], comments = [st boolForKey:@"notices.hideComments"],
         follows = [st boolForKey:@"notices.hideFollows"], ats = [st boolForKey:@"notices.hideMentions"];
    BOOL reposts=[st boolForKey:@"notices.reposts"];
    if (!(likes || comments || follows || ats || reposts) || ![list isKindOfClass:NSArray.class] || !list.count) return list;
    NSIndexSet *drop = [list indexesOfObjectsPassingTest:^BOOL(id o, __unused NSUInteger i, __unused BOOL *stop) {
        @try {
            if(reposts)for(NSString *key in @[@"repostNotice",@"friendRepostNotice",@"rePostNotice"])if([o respondsToSelector:NSSelectorFromString(key)] && [o valueForKey:key])return YES;
            if (likes && [o respondsToSelector:NSSelectorFromString(@"diggNotice")] && [o valueForKey:@"diggNotice"]) return YES;
            if (comments && [o respondsToSelector:NSSelectorFromString(@"commentNotice")] && [o valueForKey:@"commentNotice"]) return YES;
            if (follows && [o respondsToSelector:NSSelectorFromString(@"followNotice")] && [o valueForKey:@"followNotice"]) return YES;
            if (ats && [o respondsToSelector:NSSelectorFromString(@"atNotice")] && [o valueForKey:@"atNotice"]) return YES;
        } @catch (__unused NSException *e) {}
        return NO;
    }];
    if (!drop.count) return list;
    NSMutableArray *m = [list mutableCopy];
    [m removeObjectsAtIndexes:drop];
    return m;
}
%hook TTKClassifiedNoticeListResponse
- (void)setNoticeList:(NSArray *)list { %orig(CLDFilterNotices(list)); }
%end

// The feed marks what it showed (for «без повторов»), saved when TikTok leaves the screen.
%hook AWEPlayInteractionAuthorElement
- (void)containerWillDisplay {
    %orig;
    @try { CLDFeedMarkSeen([[(id)self valueForKey:@"viewModel"] valueForKey:@"model"]); } @catch (__unused NSException *e) {}
}
%end

// 2.1.1 version gate: a revoked version installs none of these hooks (explicit %ctor instead of Logos auto-init).
BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) { CLDSeenSave(); }];
}
