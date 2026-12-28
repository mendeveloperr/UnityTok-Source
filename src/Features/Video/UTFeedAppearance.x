#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "UTFeedOptions.h"

static char kSubtitle, kPauseArtwork;
static UIImage *UTSelectedPauseImage(void) {
    NSInteger style = [CLDSettings.shared boolForKey:@"feed.pauseEnabled"] ? UTOption(@"feed.pauseIcon", 0, 3) : 0;
    static UIImage *cached;
    static NSInteger savedStyle;
    if (!style) return nil;
    if (!cached || style != savedStyle) {
        savedStyle = style;
        cached = UTPauseImage(style, 43);
    }
    return cached;
}
static NSMapTable<UIView *, NSNumber *> *gCleanOpacity;
static __weak UIView *gCleanFeed;
static CFTimeInterval gLastFeedTouch;
static BOOL gCleanDimmed;

static void UTRestoreFeed(void) {
    for (UIView *view in gCleanOpacity) {
        view.layer.opacity = [[gCleanOpacity objectForKey:view] floatValue];
    }
    [gCleanOpacity removeAllObjects];
    gCleanDimmed = NO;
}

extern BOOL UTManualScreenActive(void);
void UTResetIdleOpacity(void) {
    UTRestoreFeed();
    gLastFeedTouch = CACurrentMediaTime();
}

void UTFeedIdleTick(UIView *feed, UIView *progress, BOOL covered) {
    if (feed != gCleanFeed) {
        UTRestoreFeed();
        gCleanFeed = feed;
        gLastFeedTouch = CACurrentMediaTime();
    }
    CLDSettings *settings = CLDSettings.shared;
    if (UTManualScreenActive() || !feed.window || covered || ![settings boolForKey:@"feed.cleanScreen"]) {
        UTRestoreFeed();
        gLastFeedTouch = CACurrentMediaTime();
        return;
    }
    const NSTimeInterval delays[] = {2, 4, 7, 10};
    if (CACurrentMediaTime() - gLastFeedTouch < delays[UTOption(@"feed.cleanDelay", 1, 3)]) return;
    if (gCleanDimmed) return;
    if (!gCleanOpacity) gCleanOpacity = [NSMapTable weakToStrongObjectsMapTable];
    const CGFloat opacity[] = {0.45, 0.2, 0};
    CGFloat factor = opacity[UTOption(@"feed.cleanOpacity", 1, 2)];
    BOOL keepActions = [settings boolForKey:@"feed.cleanKeepActions"];
    BOOL keepDescription = [settings boolForKey:@"feed.cleanKeepDescription"];
    BOOL keepSeek = [settings boolForKey:@"feed.cleanKeepSeek"];
    NSMutableArray *children = [feed.subviews mutableCopy];
    for (NSUInteger i = 0; i < children.count && i < 350; i++) {
        UIView *child = children[i];
        NSString *name = NSStringFromClass(child.class);
        BOOL actions = [name containsString:@"FeedRightInteraction"] || [name containsString:@"PlayInteractionRight"];
        BOOL details = [name containsString:@"PlayInteractionAuthor"] || [name containsString:@"PlayInteractionDescription"] ||
                       [name containsString:@"PlayInteractionMusic"];
        BOOL seek = [name isEqualToString:@"AWEFeedPlayerBottomProgressBar"];
        if ((actions && !keepActions) || (details && !keepDescription) || (seek && !keepSeek)) {
            [gCleanOpacity setObject:@(child.layer.opacity) forKey:child];
            child.layer.opacity *= factor;
        } else {
            [children addObjectsFromArray:child.subviews];
        }
    }
    if (progress && !keepSeek && ![gCleanOpacity objectForKey:progress]) {
        [gCleanOpacity setObject:@(progress.layer.opacity) forKey:progress];
        progress.layer.opacity *= factor;
    }
    gCleanDimmed = gCleanOpacity.count > 0;
}

%hook UIWindow
- (void)sendEvent:(UIEvent *)event {
    if (gCleanFeed.window == (UIWindow *)self && event.type == UIEventTypeTouches) {
        gLastFeedTouch = CACurrentMediaTime();
        if (gCleanDimmed) UTRestoreFeed();
    }
    %orig;
}
%end

@interface UTSubtitleStyle : NSObject
@property (nonatomic, strong) UIFont *font;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) UIColor *background;
@property (nonatomic, strong) NSAttributedString *originalText;
@property (nonatomic, copy) NSAttributedString *styledText;
@property (nonatomic) CGAffineTransform transform;
@property (nonatomic) BOOL clipped;
@property (nonatomic) CGFloat radius;
@end
@implementation UTSubtitleStyle
@end

static void UTStyleSubtitle(UIView *view) {
    if (![view isKindOfClass:UILabel.class]) return;
    UILabel *label = (UILabel *)view;
    UTSubtitleStyle *state = objc_getAssociatedObject(label, &kSubtitle);
    if (![CLDSettings.shared boolForKey:@"feed.customSubtitles"] || !label.window) {
        if (state) {
            label.font = state.font;
            label.textColor = state.textColor;
            label.backgroundColor = state.background;
            label.transform = state.transform;
            label.clipsToBounds = state.clipped;
            label.layer.cornerRadius = state.radius;
            if (state.styledText && [label.attributedText isEqualToAttributedString:state.styledText]) label.attributedText = state.originalText;
            objc_setAssociatedObject(label, &kSubtitle, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (!state) {
        state = [UTSubtitleStyle new];
        state.font = label.font;
        state.textColor = label.textColor;
        state.background = label.backgroundColor;
        state.transform = label.transform;
        state.clipped = label.clipsToBounds;
        state.radius = label.layer.cornerRadius;
        objc_setAssociatedObject(label, &kSubtitle, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    const CGFloat sizes[] = {13, 16, 20, 24};
    const CGFloat offsets[] = {0, -26, -52, -80};
    UIFont *font = [UIFont systemFontOfSize:sizes[UTOption(@"feed.subtitleSize", 1, 3)] weight:UIFontWeightSemibold];
    UIColor *ink = @[UIColor.whiteColor, UIColor.systemYellowColor, UIColor.cyanColor][UTOption(@"feed.subtitleColor", 0, 2)];
    CGFloat alpha = (CGFloat[]){0, 0.55, 0.9}[UTOption(@"feed.subtitleBackground", 1, 2)];
    if (![label.font isEqual:font]) label.font = font;
    if (![label.textColor isEqual:ink]) label.textColor = ink;
    UIColor *background = [UIColor colorWithWhite:0 alpha:alpha];
    if (![label.backgroundColor isEqual:background]) label.backgroundColor = background;
    label.clipsToBounds = alpha > 0;
    label.layer.cornerRadius = alpha > 0 ? 5 : 0;
    CGAffineTransform transform = CGAffineTransformTranslate(state.transform, 0, offsets[UTOption(@"feed.subtitlePosition", 0, 3)]);
    if (!CGAffineTransformEqualToTransform(label.transform, transform)) label.transform = transform;
    NSAttributedString *current = label.attributedText;
    if (!state.styledText || ![current isEqualToAttributedString:state.styledText]) state.originalText = current;
    if (state.originalText.length) {
        NSMutableAttributedString *styled = [state.originalText mutableCopy];
        [styled addAttributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: ink}
                        range:NSMakeRange(0, styled.length)];
        if (![current isEqualToAttributedString:styled]) label.attributedText = styled;
        state.styledText = styled;
    }
}

%hook TTKMediaSubtitleLabel
- (void)layoutSubviews { %orig; UTStyleSubtitle((UIView *)self); }
%end

%hook TTKMediaSubtitleView
- (void)layoutSubviews {
    %orig;
    NSMutableArray<UIView *> *views = [((UIView *)self).subviews mutableCopy];
    for (NSUInteger i = 0; i < views.count && i < 24; i++) {
        UIView *view = views[i];
        if ([view isKindOfClass:UILabel.class]) UTStyleSubtitle(view);
        else [views addObjectsFromArray:view.subviews];
    }
}
%end

@interface UTPauseArtwork : UIImageView
@property (nonatomic, strong) NSMapTable<UIImageView *, NSNumber *> *originalOpacity;
@property (nonatomic) NSInteger style;
@end
@implementation UTPauseArtwork
@end

static NSHashTable<UIView *> *utPauseHosts;
static void UTStylePause(UIView *view) {
    if (!utPauseHosts) utPauseHosts = [NSHashTable weakObjectsHashTable];
    [utPauseHosts addObject:view];
    UTPauseArtwork *art = objc_getAssociatedObject(view, &kPauseArtwork);
    NSInteger style = [CLDSettings.shared boolForKey:@"feed.pauseEnabled"] ? UTOption(@"feed.pauseIcon", 0, 3) : 0;
    if (!style || !view.window) {
        if (art && [view isKindOfClass:UIImageView.class]) {
            UIImageView *original = (UIImageView *)view;
            UIImage *image = original.image;
            original.image = nil;
            original.image = image;
        }
        for (UIImageView *image in art.originalOpacity) image.layer.opacity = [[art.originalOpacity objectForKey:image] floatValue];
        [art removeFromSuperview];
        objc_setAssociatedObject(view, &kPauseArtwork, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!art) {
        art = [UTPauseArtwork new];
        art.originalOpacity = [NSMapTable weakToStrongObjectsMapTable];
        art.userInteractionEnabled = NO;
        art.tintColor = UIColor.whiteColor;
        art.contentMode = UIViewContentModeScaleAspectFit;
        objc_setAssociatedObject(view, &kPauseArtwork, art, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [view addSubview:art];
    }
    if (art.style != style) {
        art.style = style;
        art.image = UTPauseImage(style, 43);
    }
    NSMutableArray<UIView *> *children = [view.subviews mutableCopy];
    for (NSUInteger i = 0; i < children.count && i < 16; i++) {
        UIView *child = children[i];
        if (child == art) continue;
        if ([child isKindOfClass:UIImageView.class]) {
            UIImageView *image = (UIImageView *)child;
            if (![art.originalOpacity objectForKey:image]) [art.originalOpacity setObject:@(image.layer.opacity) forKey:image];
            image.layer.opacity = 0;
        } else [children addObjectsFromArray:child.subviews];
    }
    if ([view isKindOfClass:UIImageView.class]) {
        // UIImageView keeps its own content in the backing layer. Hide just the image, leaving its overlay intact.
        view.layer.contents = nil;
    }
    CGFloat size = MIN(51, MIN(CGRectGetWidth(view.bounds), CGRectGetHeight(view.bounds)));
    art.bounds = CGRectMake(0, 0, size, size);
    art.center = CGPointMake(CGRectGetMidX(view.bounds), CGRectGetMidY(view.bounds));
}

static NSMapTable<UIImageView *,UIImage *> *utPauseViews;
static void UTRememberPause(UIImageView *view, UIImage *image) {
    if (!view || !image || image==UTSelectedPauseImage()) return;
    if (!utPauseViews) utPauseViews = [NSMapTable weakToStrongObjectsMapTable];
    [utPauseViews setObject:image forKey:view];
}
%hook TTKMediaDefaultPauseIconView
- (void)setImage:(UIImage *)image {
    if (image) {
        UTRememberPause((UIImageView *)self,image);
        image = UTSelectedPauseImage() ?: image;
    }
    %orig(image);
}
- (void)didMoveToWindow {
    %orig;
    UIImageView *v = (UIImageView *)self;
    if (v.window && [v isKindOfClass:UIImageView.class] && v.image) {
        if (![utPauseViews objectForKey:v]) UTRememberPause(v,v.image);
        v.image = UTSelectedPauseImage() ?: [utPauseViews objectForKey:v] ?: v.image;
    }
}
%end

%hook TTKMediaPlayerPauseIconComponent
- (void)onPauseIconChanged:(id)options {
    %orig;
    UIImage *custom = UTSelectedPauseImage();
    if (!custom) return;
    id view = CLDSafeKV(self, @"iconImageView");
    if ([view isKindOfClass:UIImageView.class]) {
        UTRememberPause(view,[(UIImageView *)view image]);
        [(UIImageView *)view setImage:custom];
    }
}
%end

%hook AWEAwemePlayVideoPauseIcon
- (void)playAnimationWithPaused:(BOOL)paused duration:(NSTimeInterval)duration {
    %orig;
    if (![(id)self isKindOfClass:UIView.class]) return;
    UIView *view = (UIView *)self;
    UTStylePause(view);
    UTPauseArtwork *art = objc_getAssociatedObject(self, &kPauseArtwork);
    art.hidden = !paused;
}
- (void)layoutSubviews {
    %orig;
    if ([(id)self isKindOfClass:UIView.class] && objc_getAssociatedObject(self, &kPauseArtwork)) UTStylePause((UIView *)self);
}
- (void)reset {
    %orig;
    UIView *art = objc_getAssociatedObject(self, &kPauseArtwork);
    art.hidden = YES;
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
        UIImage *custom = UTSelectedPauseImage();
        for (UIView *host in utPauseHosts.allObjects) {
            if (objc_getAssociatedObject(host,&kPauseArtwork)) UTStylePause(host);
        }
        for (UIImageView *v in utPauseViews.keyEnumerator.allObjects) {
            if (v.image) v.image = custom ?: [utPauseViews objectForKey:v];
        }
    }];
}
