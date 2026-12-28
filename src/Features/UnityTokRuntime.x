#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import "CLDSettings.h"

extern BOOL CLDModDisabled(void);
static BOOL utBlackUI,utFast;
static char utOriginalBackground,utWindowTheme;
static NSHashTable *utPainted;
static BOOL utPainting;
static BOOL UnityTokKeyboard(UIView *v){
    NSString *name=NSStringFromClass(v.class);
    return [name containsString:@"Keyboard"] || [name containsString:@"InputSet"] ||
        [name containsString:@"Keyplane"] || [name containsString:@"KBBackdrop"] ||
        [NSStringFromClass(v.window.class) containsString:@"Keyboard"];
}
// The sidebar uses slightly saturated graphite (#0f1216). Only widen the
// black threshold in TikTok settings, never on a player or an image.
static BOOL UTSettingsSurface(UIView *view){
    static Class cell,item;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        cell=NSClassFromString(@"AWECommentPanelBaseCell");
        item=NSClassFromString(@"_TtC17TikTokCommentImpl18TTKCommentItemView");
    });
    int remaining=56;
    for(UIResponder *r=view;r && remaining-->0;r=r.nextResponder){
        if([r isKindOfClass:UIWindow.class])break;
        // Cells can be configured before their controller enters the responder chain.
        if((cell && [r isKindOfClass:cell]) || (item && [r isKindOfClass:item]))return YES;
        if(![r isKindOfClass:UIViewController.class])continue;
        NSString *name=NSStringFromClass(r.class);
        if([name containsString:@"CLDSettings"])return NO;
        if([name isEqual:@"TTKCommentPanelViewController"] || [name containsString:@"CommentPanel"] || [name containsString:@"CommentList"] || [name containsString:@"SettingsViewController"] ||
           [name containsString:@"ProfileSidebarViewController"] ||
           [name containsString:@"TikTokSideBarImpl"] ||
           [name hasPrefix:@"TTKSetting"] || [name hasPrefix:@"AWESetting"])return YES;
    }
    return NO;
}

// Scope neutralisation to opaque backgrounds, never text, glyphs or coloured actions.
// Use the original TikTok surface brightness: the app theme may differ from iOS.
// Include the exact dark (.34 saturation) and light (.14) surface tints
// from CLDAccentTint. Transparent layers belong to custom wallpapers.
static int UTNativePanelTone(double s,double b,double alpha){
    if(alpha<.94)return -1;
    if(b<.33 && s<.55)return 0;
    if(b>.84 && s<=.16)return 1;
    return -1;
}
UIColor *UTNeutralSettingsColor(UIView *view,UIColor *color){
    if(!view || !color || !NSThread.isMainThread || [view isKindOfClass:UILabel.class] ||
       [view isKindOfClass:UIImageView.class] || [view isKindOfClass:UISwitch.class])return nil;
    CGFloat h=0,s=0,b=0,a=0;
    if(![[color resolvedColorWithTraitCollection:view.traitCollection] getHue:&h saturation:&s brightness:&b alpha:&a])return nil;
    int tone=UTNativePanelTone(s,b,a);
    if(tone<0 || !UTSettingsSurface(view))return nil;
    if([view isKindOfClass:UIButton.class] && view.bounds.size.width<120)return nil;
    if(utBlackUI)return UIColor.blackColor;
    UIUserInterfaceStyle style=view.traitCollection.userInterfaceStyle;
    if(style==UIUserInterfaceStyleUnspecified)return tone==0?UIColor.blackColor:UIColor.whiteColor;
    if(tone==1 && style==UIUserInterfaceStyleDark && [view isKindOfClass:UIControl.class])return nil;
    return style==UIUserInterfaceStyleDark?UIColor.blackColor:UIColor.whiteColor;
}
static void UTRefreshSettingsChrome(UIView *root){
    if(!root || root.hidden || [root isKindOfClass:UIImageView.class] || [root isKindOfClass:UILabel.class])return;
    UIColor *source=root.backgroundColor;
    CGColorRef actual=root.layer.backgroundColor;
    if(!source && actual)source=[UIColor colorWithCGColor:actual];
    UIColor *target=UTNeutralSettingsColor(root,source);
    if(target && (!actual || !CGColorEqualToColor(actual,target.CGColor)))root.layer.backgroundColor=target.CGColor;
    for(UIView *child in root.subviews)UTRefreshSettingsChrome(child);
}

static BOOL UnityTokBlackSurface(UIView *v,UIColor *color){
    if(!color || [v isKindOfClass:UILabel.class] ||
       [v isKindOfClass:UIImageView.class] || [v.layer isKindOfClass:AVPlayerLayer.class])return NO;
    if(!utBlackUI)return NO;
    NSString *cls=NSStringFromClass(v.class);
    if([cls containsString:@"Bubble"] || [cls containsString:@"Message"])return NO;
    if(UnityTokKeyboard(v))return NO;
    UIColor *resolved=[color resolvedColorWithTraitCollection:v.traitCollection];
    CGFloat h=0,s=0,b=0,a=0;
    if(![resolved getHue:&h saturation:&s brightness:&b alpha:&a] || a<.94)return NO;
    if(b<.33 && s<.55 && UTSettingsSurface(v))return YES;
    return ![v isKindOfClass:UIControl.class] && s<.31 && b<.30;
}
static void UnityTokPaint(UIView *view){
    if(!view || view.hidden)return;
    UIColor *color=view.backgroundColor;
    if(utBlackUI && !color && view.layer.backgroundColor && UTSettingsSurface(view))color=[UIColor colorWithCGColor:view.layer.backgroundColor];
    if(color && ![color isEqual:UIColor.blackColor] && UnityTokBlackSurface(view,color))view.backgroundColor=color;
    for(UIView *child in view.subviews)UnityTokPaint(child);
}
static void UnityTokApplyWindow(UIWindow *window){
    if(!window)return;
    NSNumber *prior=objc_getAssociatedObject(window,&utWindowTheme);
    if(utBlackUI && !UnityTokKeyboard(window)){
        if(!prior)objc_setAssociatedObject(window,&utWindowTheme,@(window.overrideUserInterfaceStyle),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        window.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    }else if(prior){
        window.overrideUserInterfaceStyle=prior.integerValue;
        objc_setAssociatedObject(window,&utWindowTheme,nil,OBJC_ASSOCIATION_ASSIGN);
    }
    if(utBlackUI)UnityTokPaint(window);
}
static void UnityTokRuntimeSettings(void){
    CLDSettings *s=CLDSettings.shared;
    BOOL ui=[s boolForKey:@"oled.blackUI"];
    BOOL fast=CLDPerfMode();
    static BOOL restoreAnimations;
    if(fast!=utFast){
        utFast=fast;
        if(fast){
            restoreAnimations=UIView.areAnimationsEnabled;
            [UIView setAnimationsEnabled:NO];
        }else if(restoreAnimations)[UIView setAnimationsEnabled:YES];
    }
    if(ui==utBlackUI)return;
    utBlackUI=ui;
    utPainting=YES;
    for(UIView *v in utPainted.allObjects){
        UIColor *saved=objc_getAssociatedObject(v,&utOriginalBackground);
        if(saved)v.backgroundColor=saved;
        objc_setAssociatedObject(v,&utOriginalBackground,nil,OBJC_ASSOCIATION_ASSIGN);
    }
    [utPainted removeAllObjects];utPainting=NO;
    for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)
        if([scene isKindOfClass:UIWindowScene.class])
            for(UIWindow *w in ((UIWindowScene *)scene).windows)UnityTokApplyWindow(w);
}
%hook UIView
- (void)setBackgroundColor:(UIColor *)color {
    if((utBlackUI) && !utPainting && NSThread.isMainThread){
        UIView *v=(UIView *)self;
        if(UnityTokBlackSurface(v,color)){
            if(!objc_getAssociatedObject(v,&utOriginalBackground) || ![color isEqual:UIColor.blackColor])
                objc_setAssociatedObject(v,&utOriginalBackground,color,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [utPainted addObject:v];
            %orig(UIColor.blackColor);return;
        }
        if(objc_getAssociatedObject(v,&utOriginalBackground))objc_setAssociatedObject(v,&utOriginalBackground,nil,OBJC_ASSOCIATION_ASSIGN);
    }
    %orig;
}
%end
%hook UINavigationController
- (void)pushViewController:(UIViewController *)vc animated:(BOOL)animated { %orig(vc,utFast?NO:animated); }
- (UIViewController *)popViewControllerAnimated:(BOOL)animated { return %orig(utFast?NO:animated); }
- (NSArray *)popToRootViewControllerAnimated:(BOOL)animated { return %orig(utFast?NO:animated); }
- (NSArray *)popToViewController:(UIViewController *)vc animated:(BOOL)animated { return %orig(vc,utFast?NO:animated); }
%end
%hook UIViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *vc=(UIViewController *)self;
    if(vc.viewIfLoaded.window && UTSettingsSurface(vc.viewIfLoaded))UTRefreshSettingsChrome(vc.viewIfLoaded);
}
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)animated completion:(void (^)(void))completion {
    %orig(vc,utFast?NO:animated,completion);
}
- (void)dismissViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion {
    %orig(utFast?NO:animated,completion);
}
%end
%ctor {
    if(CLDModDisabled())return;
    utPainted=[NSHashTable weakObjectsHashTable];
    %init;
    NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
    for(NSString *name in @[CLDSettingsDidChangeNotification,UIApplicationDidBecomeActiveNotification]){
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){UnityTokRuntimeSettings();}];
    }
    [center addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        if((utBlackUI) && [note.object isKindOfClass:UIWindow.class])UnityTokApplyWindow(note.object);
    }];
    dispatch_async(dispatch_get_main_queue(),^{UnityTokRuntimeSettings();});
}

// Use only TikTok's optional skip action on the interests screen.
static void UT119Skip(UIView *view){
    if(view.hidden||view.alpha<.1)return;
    if([view isKindOfClass:UIButton.class]){
        UIButton *b=(UIButton *)view;
        NSString *title=(b.currentTitle?:b.accessibilityLabel).lowercaseString;
        if(b.enabled && ([title isEqual:@"пропустить"]||[title isEqual:@"skip"])){
            [b sendActionsForControlEvents:UIControlEventTouchUpInside];return;
        }
    }
    for(UIView *child in view.subviews.copy)UT119Skip(child);
}
static void UTJourneyStep(UIViewController *vc){
    __weak UIViewController *weak=vc;
    dispatch_async(dispatch_get_main_queue(),^{
        UIViewController *page=weak;
        if(!page.viewIfLoaded.window||page.presentedViewController)return;
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"ut.journeyOffer"];
        SEL skip=NSSelectorFromString(@"handleInterestSkip");
        if([page respondsToSelector:skip]){((void(*)(id,SEL))[page methodForSelector:skip])(page,skip);}
        else UT119Skip(page.view);
    });
}
%group UTJourney0
%hook AWENewUserJourneyInterestChooseViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UTJourneyStep((UIViewController *)self);
}
%end
%end
%ctor {
    if(!CLDModDisabled() && NSClassFromString(@"AWENewUserJourneyInterestChooseViewController")){
        %init(UTJourney0);
    }
}
%group UTJourney1
%hook AWENewUserJourneyInterestListViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UTJourneyStep((UIViewController *)self);
}
%end
%end
%ctor {
    if(!CLDModDisabled() && NSClassFromString(@"AWENewUserJourneyInterestListViewController")){
        %init(UTJourney1);
    }
}
%group UTJourney2
%hook AWENewUserJourneyInterestSubTagViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UTJourneyStep((UIViewController *)self);
}
%end
%end
%ctor {
    if(!CLDModDisabled() && NSClassFromString(@"AWENewUserJourneyInterestSubTagViewController")){
        %init(UTJourney2);
    }
}
%group UTJourney3
%hook AWENewUserJourneyCMPInterestViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UTJourneyStep((UIViewController *)self);
}
%end
%end
%ctor {
    if(!CLDModDisabled() && NSClassFromString(@"AWENewUserJourneyCMPInterestViewController")){
        %init(UTJourney3);
    }
}

extern void UT119MountLibrary(UIView *);
%group UTStickerChat
%hook AWEIMStickerPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UT119MountLibrary(((UIViewController *)self).view);
}
%end
%end
%group UTStickerComment
%hook UT119Board
- (void)layoutSubviews {
    %orig;
    UT119MountLibrary((UIView *)self);
}
%end
%end
%ctor {
    if(CLDModDisabled())return;
    if(NSClassFromString(@"AWEIMStickerPanelViewController")){
        %init(UTStickerChat);
    }
    Class board=NSClassFromString(@"_TtC17TikTokCommentImpl16StickerBoardView");
    if(board && [board isSubclassOfClass:UIView.class]){
        %init(UTStickerComment,UT119Board=board);
    }
}
