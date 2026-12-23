#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import "CLDSettings.h"

extern BOOL CLDModDisabled(void);
static BOOL utBlackUI,utBlackKeys,utFast;
static char utOriginalBackground,utWindowTheme;
static NSHashTable *utPainted;
static BOOL utPainting;
static BOOL UnityTokKeyboard(UIView *v){
    NSString *name=NSStringFromClass(v.class);
    return [name containsString:@"Keyboard"] || [name containsString:@"InputSet"] ||
        [name containsString:@"Keyplane"] || [name containsString:@"KBBackdrop"] ||
        [NSStringFromClass(v.window.class) containsString:@"Keyboard"];
}
static BOOL UnityTokBlackSurface(UIView *v,UIColor *color){
    if(!color || [v isKindOfClass:UIControl.class] || [v isKindOfClass:UILabel.class] ||
       [v isKindOfClass:UIImageView.class] || [v.layer isKindOfClass:AVPlayerLayer.class])return NO;
    if(!utBlackKeys && !utBlackUI)return NO;
    NSString *cls=NSStringFromClass(v.class);
    if([cls containsString:@"Bubble"] || [cls containsString:@"Message"])return NO;
    BOOL keys=UnityTokKeyboard(v);
    if(!(keys?utBlackKeys:utBlackUI))return NO;
    UIColor *resolved=[color resolvedColorWithTraitCollection:v.traitCollection];
    CGFloat h=0,s=0,b=0,a=0;
    if(![resolved getHue:&h saturation:&s brightness:&b alpha:&a] || a<.94)return NO;
    return (s<.31 && b<.30) || (keys && s<.1 && b<.88);
}
static void UnityTokPaint(UIView *view){
    if(!view || view.hidden)return;
    if(UnityTokBlackSurface(view,view.backgroundColor))view.backgroundColor=view.backgroundColor;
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
    if(utBlackUI || utBlackKeys)UnityTokPaint(window);
}
static void UnityTokRuntimeSettings(void){
    CLDSettings *s=CLDSettings.shared;
    BOOL ui=[s boolForKey:@"oled.blackUI"],keys=[s boolForKey:@"oled.blackKeyboard"];
    BOOL fast=CLDPerfMode();
    static BOOL restoreAnimations;
    if(fast!=utFast){
        utFast=fast;
        if(fast){
            restoreAnimations=UIView.areAnimationsEnabled;
            [UIView setAnimationsEnabled:NO];
        }else if(restoreAnimations)[UIView setAnimationsEnabled:YES];
    }
    if(ui==utBlackUI && keys==utBlackKeys)return;
    utBlackUI=ui;utBlackKeys=keys;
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
    if((utBlackUI || utBlackKeys) && !utPainting && NSThread.isMainThread){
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
%hook UITextField
- (UIKeyboardAppearance)keyboardAppearance { if(utBlackKeys)return UIKeyboardAppearanceDark;return %orig; }
%end
%hook UITextView
- (UIKeyboardAppearance)keyboardAppearance { if(utBlackKeys)return UIKeyboardAppearanceDark;return %orig; }
%end
%hook UINavigationController
- (void)pushViewController:(UIViewController *)vc animated:(BOOL)animated { %orig(vc,utFast?NO:animated); }
- (UIViewController *)popViewControllerAnimated:(BOOL)animated { return %orig(utFast?NO:animated); }
- (NSArray *)popToRootViewControllerAnimated:(BOOL)animated { return %orig(utFast?NO:animated); }
- (NSArray *)popToViewController:(UIViewController *)vc animated:(BOOL)animated { return %orig(vc,utFast?NO:animated); }
%end
%hook UIViewController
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
        if((utBlackUI||utBlackKeys) && [note.object isKindOfClass:UIWindow.class])UnityTokApplyWindow(note.object);
    }];
    [center addObserverForName:UIKeyboardDidShowNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        if(!utBlackKeys)return;
        for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)
            if([scene isKindOfClass:UIWindowScene.class])
                for(UIWindow *w in ((UIWindowScene *)scene).windows)
                    if(UnityTokKeyboard(w) || [NSStringFromClass(w.class) containsString:@"TextEffects"])UnityTokPaint(w);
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
