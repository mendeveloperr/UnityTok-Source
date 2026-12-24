#import <UserNotifications/UserNotifications.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDTheme.h"
#import "CLDSafeKV.h"
#import "CLDSettings.h"
extern void UT119OfferLogin(UIViewController *host);
extern id UTVisibleEngine(UIWindow *window);
extern void CLDOpenTikTokURL(NSURL *);
extern BOOL CLDModDisabled(void);

#import "CLDVersion.h"
#import "UTAccount.h"
#import <objc/message.h>
static UIWindow *UTWindow(void){
    for(UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes)
        if([scene isKindOfClass:UIWindowScene.class] && scene.activationState==UISceneActivationStateForegroundActive && scene.keyWindow)return scene.keyWindow;
    return nil;
}
static __weak UIControl *utSplash;
static void UTFinishIntro(void){
    UIControl *view=utSplash;if(!view)return;
    utSplash=nil;view.userInteractionEnabled=NO;
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.19 animations:^{view.alpha=0;} completion:^(BOOL done){[view removeFromSuperview];}];
}
static void UTIntro(void){
    static BOOL shown;
    UIWindow *w=UTWindow();if(shown||!w)return;shown=YES;
    UIControl *view=[[UIControl alloc]initWithFrame:w.bounds];view.backgroundColor=UIColor.blackColor;
    view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    NSString *name=UIApplication.sharedApplication.alternateIconName?:[CLDSettings.shared objectForKey:@"app.icon"];
    UIImage *icon=nil;
    if([name isKindOfClass:NSString.class] && name.length)icon=[UIImage imageNamed:[@"cld_icon_" stringByAppendingString:name]]?:[UIImage imageNamed:name];
    UIImageView *logo=[[UIImageView alloc]initWithImage:icon?:[UIImage imageNamed:@"UTPrimary60"]?:[UIImage imageNamed:@"cld_icon_mono"]];
    logo.bounds=CGRectMake(0,0,108,108);logo.center=CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMidY(w.bounds));
    logo.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin|UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin;
    logo.layer.cornerRadius=25;logo.clipsToBounds=YES;[view addSubview:logo];[w addSubview:view];utSplash=view;
    [view addAction:[UIAction actionWithHandler:^(UIAction *action){UTFinishIntro();}] forControlEvents:UIControlEventTouchUpInside];
    if(!CLDPerfMode() && !UIAccessibilityIsReduceMotionEnabled()){
        logo.transform=CGAffineTransformMakeScale(.75,.75);
        [UIView animateWithDuration:.35 delay:0 usingSpringWithDamping:.86 initialSpringVelocity:0 options:0 animations:^{logo.transform=CGAffineTransformIdentity;} completion:nil];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{UTFinishIntro();});
}
static void UTRecordRelease(NSString *version){
    NSUserDefaults *db=NSUserDefaults.standardUserDefaults;
    NSString *key=[@"ut.release." stringByAppendingString:version];
    if([db boolForKey:key])return;
    NSString *message=[NSString stringWithFormat:@"Доступна UnityTok %@. Открой UnityStore, чтобы обновить приложение.",version];
    NSMutableArray *mail=[[db arrayForKey:@"ut.mail"] mutableCopy]?:[NSMutableArray array];
    [mail insertObject:message atIndex:0];
    while(mail.count>60)[mail removeLastObject];
    [db setObject:mail forKey:@"ut.mail"];[db setBool:YES forKey:@"ut.unread"];[db setBool:YES forKey:key];
    [NSNotificationCenter.defaultCenter postNotificationName:@"UTMailChanged" object:nil];
    UNUserNotificationCenter *center=UNUserNotificationCenter.currentNotificationCenter;
    [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound completionHandler:^(BOOL granted,NSError *error){
        if(!granted)return;
        UNMutableNotificationContent *content=[UNMutableNotificationContent new];
        content.title=@"Обновление UnityTok";content.body=message;
        content.sound=UNNotificationSound.defaultSound;
        [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"unitytok.update" content:content trigger:[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:10 repeats:NO]] withCompletionHandler:nil];
    }];
}
static CFTimeInterval utLastCheck;
static void UTOfferRelease(NSString *version, NSUInteger attempts){
    UIViewController *vc=UTWindow().rootViewController;
    if(!vc.viewIfLoaded.window || vc.presentedViewController || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{UTOfferRelease(version,attempts-1);});
        else utLastCheck=0;
        return;
    }
    NSURL *store=[NSURL URLWithString:@"unitystore://update"];
    BOOL found=[UIApplication.sharedApplication canOpenURL:store];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:[@"Доступна версия " stringByAppendingString:version] message:found?@"Обновить UnityTok через UnityStore?":@"Скачай UnityStore в нашем Telegram-канале." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Позже" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:found?@"Открыть UnityStore":@"Перейти в Telegram" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        [UIApplication.sharedApplication openURL:found?store:[NSURL URLWithString:@"https://t.me/unitytok"] options:@{} completionHandler:nil];
    }]];
    [vc presentViewController:a animated:YES completion:nil];
}
static void UTUpdates(void){
    if(utLastCheck && CACurrentMediaTime()-utLastCheck<14400)return;
    utLastCheck=CACurrentMediaTime();
    NSURL *url=[NSURL URLWithString:@"https://unitystore-118.nity-ok.workers.dev/latest"];
    [[NSURLSession.sharedSession dataTaskWithRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12] completionHandler:^(NSData *data,NSURLResponse *r,NSError *error){
        if(error || !data.length || data.length>4096 || ![r isKindOfClass:NSHTTPURLResponse.class] || [(NSHTTPURLResponse *)r statusCode]!=200){dispatch_async(dispatch_get_main_queue(),^{utLastCheck=0;});return;}
        NSDictionary *j=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if(![j isKindOfClass:NSDictionary.class] || ![j[@"build"] isKindOfClass:NSNumber.class] || ![j[@"version"] isKindOfClass:NSString.class] || ![j[@"version"] length]){
            dispatch_async(dispatch_get_main_queue(),^{utLastCheck=0;});
            return;
        }
        if([j[@"build"] integerValue]<=CLD_BUILD)return;
        dispatch_async(dispatch_get_main_queue(),^{
            UTRecordRelease(j[@"version"]);
            UTOfferRelease(j[@"version"],6);
        });
    }] resume];
}
static NSMapTable *utSimpleViews;
static BOOL utDim;
static NSHashTable<UIView *> *utRails,*utTops;
static char utRailOffset,utRailAlpha,utDimAlpha;
static __weak UIViewController *utFeedHost;
static __weak UIViewController *utCleanPage;
static NSMapTable *utCleanModels;
static NSMapTable *utCellModels;
static BOOL utOriginalPure,utChangingMode;
static BOOL UTFeedBlocked(UIViewController *page){
    return !page.viewIfLoaded.window || page.presentedViewController ||
        page.navigationController.presentedViewController || page.tabBarController.presentedViewController ||
        page.viewIfLoaded.window.rootViewController.presentedViewController;
}
static BOOL UTDimEnabled(void){
    return [CLDSettings.shared boolForKey:@"ut.eye"] && [NSUserDefaults.standardUserDefaults boolForKey:@"unitytok.eye.active"];
}
@protocol UTFeedNative <NSObject>
- (void)setPureMode:(BOOL)on withAnimated:(BOOL)animated;
- (void)updatePureModeForCell:(id)cell withModel:(id)model;
- (void)setClearModeEnabled:(BOOL)on;
- (BOOL)clearModeEnabled;
@end
static void UTMarkClean(id<UTFeedNative> model){
    if(![model isKindOfClass:NSClassFromString(@"TTKFeedAwemeModel")] ||
       ![model respondsToSelector:@selector(setClearModeEnabled:)] || ![model respondsToSelector:@selector(clearModeEnabled)])return;
    if(![utCleanModels objectForKey:model])[utCleanModels setObject:@([model clearModeEnabled]) forKey:model];
    if(![model clearModeEnabled])[model setClearModeEnabled:YES];
}
static void UTNativeScreen(UIViewController *page,BOOL on){
    if(utChangingMode || (!on && !utCleanPage))return;
    if(on && utCleanPage && utCleanPage!=page)UTNativeScreen(utCleanPage,NO);
    if(!on)page=utCleanPage;
    if(!page)return;
    id<UTFeedNative> feed=(id)page;
    id<UTFeedNative> table=CLDSafeKV(page,@"tableViewService");
    id status=CLDSafeKV(page,@"pageStatusService");
    BOOL pure=[CLDSafeKV(status,@"pureMode") boolValue];
    id cell=CLDSafeKV(page,@"currentCell");
    id model=cell?[utCellModels objectForKey:cell]:nil;
    if(!model)model=CLDSafeKV(page,@"currentItem");
    BOOL change=utCleanPage!=page || !on || !pure;
    if(!change && (![model isKindOfClass:NSClassFromString(@"TTKFeedAwemeModel")] ||
        ([utCleanModels objectForKey:model] && [CLDSafeKV(model,@"clearModeEnabled") boolValue])))return;
    utChangingMode=YES;
    @try {
        if(on){
            if(!utCleanPage){
                utOriginalPure=pure;
                utCleanModels=[NSMapTable weakToStrongObjectsMapTable];
                utCleanPage=page;
            }
            UTMarkClean(model);
        }else{
            utCleanPage=nil;
            for(id<UTFeedNative> item in utCleanModels.keyEnumerator.allObjects)
                [item setClearModeEnabled:[[utCleanModels objectForKey:item] boolValue]];
            utCleanModels=nil;
        }
        if(change && [feed respondsToSelector:@selector(setPureMode:withAnimated:)])
            [feed setPureMode:on || utOriginalPure withAnimated:NO];
        if(cell && [model isKindOfClass:NSClassFromString(@"TTKFeedAwemeModel")] &&
           [table respondsToSelector:@selector(updatePureModeForCell:withModel:)])
            [table updatePureModeForCell:cell withModel:model];
    } @finally {utChangingMode=NO;}
}
%hook TTKFeedTableViewService
- (void)updatePureModeForCell:(id)cell withModel:(id)model {
    if(cell && NSThread.isMainThread){
        if(!utCellModels)utCellModels=[NSMapTable weakToWeakObjectsMapTable];
        if(model)[utCellModels setObject:model forKey:cell];else [utCellModels removeObjectForKey:cell];
        if(utCleanPage && self==CLDSafeKV(utCleanPage,@"tableViewService"))UTMarkClean(model);
    }
    %orig;
}
- (void)tableView:(id)table willDisplayCell:(id)cell forRowAtIndexPath:(id)indexPath {
    BOOL clean=NSThread.isMainThread && utCleanPage && self==CLDSafeKV(utCleanPage,@"tableViewService");
    id model=clean && cell?[utCellModels objectForKey:cell]:nil;
    if(model)UTMarkClean(model);
    %orig;
    if(clean && utCleanPage && !utChangingMode){
        UTNativeScreen(utCleanPage,YES);
        if(model && [model isKindOfClass:NSClassFromString(@"TTKFeedAwemeModel")] && [(id)self respondsToSelector:@selector(updatePureModeForCell:withModel:)])
            [(id<UTFeedNative>)self updatePureModeForCell:cell withModel:model];
    }
}
%end
static void UTDimView(UIView *v,BOOL on){
    NSNumber *prior=objc_getAssociatedObject(v,&utDimAlpha);
    if(on && !prior && v.alpha>.01){
        prior=@(v.alpha);
        objc_setAssociatedObject(v,&utDimAlpha,prior,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if(!prior)return;
    CGFloat alpha=on?0:prior.doubleValue;
    if(fabs(v.alpha-alpha)>.001)v.alpha=alpha;
    if(!on)objc_setAssociatedObject(v,&utDimAlpha,nil,OBJC_ASSOCIATION_ASSIGN);
}
void UTRegisterFeedTop(UIView *host){
    if(!host || host.bounds.size.height>160)return;
    if(!utTops)utTops=[NSHashTable weakObjectsHashTable];
    [utTops addObject:host];
    UTDimView(host,utDim && host.window==utCleanPage.viewIfLoaded.window);
}
static NSInteger UTRailRole(UIView *slot){
    NSMutableArray *q=[NSMutableArray arrayWithObject:slot];
    for(NSUInteger i=0;i<q.count && i<32;i++){
        UIView *v=q[i];
        NSString *asset=[v respondsToSelector:NSSelectorFromString(@"imageNameString")]?CLDSafeKV(v,@"imageNameString"):nil;
        NSString *s=[NSString stringWithFormat:@"%@ %@ %@ %@",NSStringFromClass(v.class),v.accessibilityIdentifier?:@"",v.accessibilityLabel?:@"",asset?:@""].lowercaseString;
        if([s containsString:@"avatar"]||[s containsString:@"аватар"])return 1;
        if([s containsString:@"like"]||[s containsString:@"digg"]||[s containsString:@"нравит"]||[s containsString:@"лайк"])return 2;
        if([s containsString:@"comment"]||[s containsString:@"коммент"])return 3;
        if([s containsString:@"collectbutton"]||[s containsString:@"_collect"]||[s containsString:@"favorite"]||[s containsString:@"bookmark"]||[s containsString:@"избран"]||[s containsString:@"сохран"])return 4;
        if([s containsString:@"share"]||[s containsString:@"поделит"])return 5;
        [q addObjectsFromArray:v.subviews];
    }
    return 0;
}
static void UTCompactRail(UIView *parent,NSUInteger mask,int depth){
    NSMutableArray<UIView *> *slots=[NSMutableArray array];
    for(UIView *v in parent.subviews){
        NSNumber *prior=objc_getAssociatedObject(v,&utRailAlpha);
        if(prior){
            if(v.alpha<.01)v.alpha=prior.doubleValue;
            objc_setAssociatedObject(v,&utRailAlpha,nil,OBJC_ASSOCIATION_ASSIGN);
        }
        NSNumber *delta=objc_getAssociatedObject(v,&utRailOffset);
        if(delta){
            CGAffineTransform a=v.transform;
            if(fabs(a.ty-delta.doubleValue)<.01){a.ty=0;v.transform=a;}
            objc_setAssociatedObject(v,&utRailOffset,nil,OBJC_ASSOCIATION_ASSIGN);
        }
        if(depth && v.bounds.size.height>105){UTCompactRail(v,mask,depth-1);continue;}
        if(!mask || v.hidden || v.alpha<.01 || v.bounds.size.height<23 || v.bounds.size.height>105 || v.bounds.size.width<20)continue;
        [slots addObject:v];
    }
    [slots sortUsingComparator:^NSComparisonResult(UIView *a,UIView *b){
        return [@(a.center.y) compare:@(b.center.y)];
    }];
    NSMutableArray *roles=[NSMutableArray array];
    for(UIView *v in slots)[roles addObject:@(UTRailRole(v))];
    BOOL standard=slots.count>=5 && slots.count<=7 && [roles[0] integerValue]==1 && [roles[1] integerValue]==2;
    for(NSUInteger i=2;i<MIN(slots.count,5);i++)if([roles[i] integerValue] && [roles[i] integerValue]!=i+1)standard=NO;
    CGFloat shift=0;
    for(NSInteger j=(NSInteger)slots.count-1;j>=0;j--){
        UIView *v=slots[j];
        NSInteger role=[roles[j] integerValue];
        if(!role && standard && j<5)role=j+1;
        if(mask & (1u<<role)){
            objc_setAssociatedObject(v,&utRailAlpha,@(v.alpha),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            v.alpha=0;
            if(j>0)shift+=MAX(0,v.center.y-slots[j-1].center.y);
        }else if(shift>0 && fabs(v.transform.ty)<.01){
            CGAffineTransform a=v.transform;a.ty=shift;v.transform=a;
            objc_setAssociatedObject(v,&utRailOffset,@(shift),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}
void UTLayoutRail(UIView *rail){
    if(!utRails)utRails=[NSHashTable weakObjectsHashTable];
    [utRails addObject:rail];
    CLDSettings *s=CLDSettings.shared;
    NSUInteger mask=([s boolForKey:@"feed.simple"]||[s boolForKey:@"ut.hideAvatar"])?2:0;
    if([s boolForKey:@"ut.hideLike"])mask|=4;
    if([s boolForKey:@"ut.hideComment"])mask|=8;
    if([s boolForKey:@"ut.hideCollect"])mask|=16;
    if([s boolForKey:@"ut.hideShare"])mask|=32;
    static char busy,wasCompact;
    if(objc_getAssociatedObject(rail,&busy))return;
    objc_setAssociatedObject(rail,&busy,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [UIView performWithoutAnimation:^{
        UTDimView(rail,utDim && rail.window==utCleanPage.viewIfLoaded.window);
        if(mask || objc_getAssociatedObject(rail,&wasCompact))UTCompactRail(rail,rail.window?mask:0,3);
        objc_setAssociatedObject(rail,&wasCompact,mask?@YES:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }];
    objc_setAssociatedObject(rail,&busy,nil,OBJC_ASSOCIATION_ASSIGN);
}
static UIButton *utEye;
static __weak UIView *utEyeRoot;
static __weak UIViewController *utAlbum;
static NSHashTable<UIViewController *> *utAlbums;
static UILabel *utPhotoLabel;
static BOOL utSyncingAlbum;
static void UTSimple(UIView *root);

@protocol UTAlbumMode <NSObject>
- (void)syncClearModeStateWithEnabled:(BOOL)enabled forceRefresh:(BOOL)refresh;
@end

// A horizontal swipe reuses the feed cell. Only touch the album that currently
// owns the centre of the feed, never a preloaded neighbour or a detail window.
static BOOL UTAlbumInFeed(UIViewController *album){
    UIView *view=album.viewIfLoaded, *root=utFeedHost.viewIfLoaded;
    if(!view.window || !root.window || ![view isDescendantOfView:root] || view.hidden)return NO;
    CGRect rect=[view convertRect:view.bounds toView:root];
    return CGRectContainsPoint(rect,CGPointMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds)));
}
static BOOL UTKeepAlbum(UIViewController *album){
    return utDim && utCleanPage && !utChangingMode && !UTFeedBlocked(utCleanPage) && UTAlbumInFeed(album);
}
CGFloat UTGuardRailAlpha(UIView *rail,CGFloat requested){
    if(utDim && utCleanPage && rail.window && [rail isDescendantOfView:utCleanPage.viewIfLoaded] && requested>.01){
        objc_setAssociatedObject(rail,&utDimAlpha,@(requested),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return 0;
    }
    return requested;
}
static CGFloat UTPhotoBaseline(UIWindow *window){
    CGFloat h=window.bounds.size.height;
    CGFloat fallback=h-window.safeAreaInsets.bottom-56;
    NSMutableArray *q=[window.subviews mutableCopy];
    for(NSUInteger i=0;i<q.count && i<900;i++){
        UIView *v=q[i];
        if(v.hidden || v.alpha<.01 || v==utPhotoLabel)continue;
        CGRect rect=[v convertRect:v.bounds toView:window];
        if(rect.size.height>0 && CGRectGetMaxY(rect)<h*.66 && v.clipsToBounds)continue;
        if(rect.size.width>window.bounds.size.width*.55 && rect.size.height<=60 &&
           CGRectGetMidY(rect)>h*.66 && CGRectGetMidY(rect)<h-window.safeAreaInsets.bottom &&
           ([v isKindOfClass:NSClassFromString(@"AWEFeedPlayerBottomProgressBar")] ||
            [v isKindOfClass:UISlider.class] || [NSStringFromClass(v.class) containsString:@"PhotoClearModePageControl"]))
            return CGRectGetMidY(rect);
        if(q.count<900)[q addObjectsFromArray:v.subviews];
    }
    return fallback;
}
static void UTPhotoStatus(UIViewController *album){
    if(!utEye.window || !UTKeepAlbum(album) || ![CLDSafeKV(album,@"currentPageRegardedAsPhoto") boolValue]){
        [utPhotoLabel removeFromSuperview];return;
    }
    NSUInteger total=[CLDSafeKV(album,@"photoClearModeNumberOfPages") unsignedIntegerValue];
    NSUInteger index=[CLDSafeKV(album,@"currentIndex") unsignedIntegerValue];
    if(!utPhotoLabel){
        utPhotoLabel=[UILabel new];
        utPhotoLabel.textColor=UIColor.whiteColor;
        utPhotoLabel.font=[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
        utPhotoLabel.shadowColor=[UIColor.blackColor colorWithAlphaComponent:.6];
        utPhotoLabel.shadowOffset=CGSizeMake(0,1);
        utPhotoLabel.userInteractionEnabled=NO;
    }
    utPhotoLabel.text=total>1 && index<total?[NSString stringWithFormat:@"Фото · %lu/%lu",(unsigned long)index+1,(unsigned long)total]:@"Фото";
    [utPhotoLabel sizeToFit];
    UIWindow *window=utEye.window;
    utPhotoLabel.center=CGPointMake(CGRectGetMidX(window.bounds),round(UTPhotoBaseline(window)-12-utPhotoLabel.bounds.size.height*.5));
    if(utPhotoLabel.superview!=utEye.window)[utEye.window addSubview:utPhotoLabel];
}
static void UTRefreshAlbum(UIViewController *album){
    if(utSyncingAlbum || !UTKeepAlbum(album))return;
    utAlbum=album;
    utSyncingAlbum=YES;
    @try {
        UTNativeScreen(utCleanPage,YES);
        if([album respondsToSelector:@selector(syncClearModeStateWithEnabled:forceRefresh:)])
            [(id<UTAlbumMode>)album syncClearModeStateWithEnabled:YES forceRefresh:YES];
        for(UIView *rail in utRails.allObjects)
            if([rail isDescendantOfView:utCleanPage.viewIfLoaded])UTDimView(rail,YES);
        UTPhotoStatus(album);
    } @finally {utSyncingAlbum=NO;}
}
%hook AWEPlayPhotoAlbumViewController
- (void)containerDidFullyDisplayWithReason:(NSInteger)reason {
    %orig;
    UIViewController *album=(UIViewController *)self;
    if(!utAlbums)utAlbums=[NSHashTable weakObjectsHashTable];
    [utAlbums addObject:album];
    if(UTAlbumInFeed(album)){utAlbum=album;UTRefreshAlbum(album);}
}
- (void)containerDidEndDisplaying {
    [utAlbums removeObject:(UIViewController *)self];
    if(utAlbum==(id)self){utAlbum=nil;[utPhotoLabel removeFromSuperview];}
    %orig;
}
- (void)syncClearModeStateWithEnabled:(BOOL)enabled forceRefresh:(BOOL)refresh {
    BOOL keep=!enabled && UTKeepAlbum((UIViewController *)self);
    %orig(enabled || keep,refresh || keep);
}
- (void)photoAlbumCollectionView:(id)collection didFinishScrollWithOffset:(CGPoint)offset userScrolled:(BOOL)userScrolled {
    %orig;
    UTRefreshAlbum((UIViewController *)self);
}
- (void)p_sendDidChangeActivePageEventWithActivePageIndex:(NSInteger)index {
    %orig;
    if(!utDim || utSyncingAlbum)return;
    __weak UIViewController *album=(UIViewController *)self;
    dispatch_async(dispatch_get_main_queue(),^{UTRefreshAlbum(album);});
}
- (void)handlePhotoClearModeCloseAction {
    if(UTKeepAlbum((UIViewController *)self)){
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"unitytok.eye.active"];
        UTSimple(utEyeRoot);
    }
    %orig;
}
%end
// Match the search glyph, not the larger hit target around it.
static CGFloat UTSearchStroke(UIImage *icon,CGFloat width){
    CGFloat fallback=width*.1;
    if(!icon.CGImage)return fallback;
    unsigned char alpha[64*64]={0};
    CGContextRef ctx=CGBitmapContextCreate(alpha,64,64,8,64,NULL,kCGImageAlphaOnly);
    if(!ctx)return fallback;
    CGContextDrawImage(ctx,CGRectMake(0,0,64,64),icon.CGImage);
    CGContextRelease(ctx);
    CGFloat ink=0;
    for(int y=30;y<=34;y++)for(int x=0;x<32;x++)ink+=alpha[y*64+x]/255.;
    CGFloat stroke=width*ink/(64*5);
    return stroke>=1.15 && stroke<=3.25?stroke:fallback;
}
static CGRect UTSearchGlyphRect(UIWindow *window,CGFloat row,CGFloat *line){
    static __weak UIView *last;
    UIView *match=nil;
    NSMutableArray *q=[window.subviews mutableCopy];
    for(NSUInteger i=0;i<q.count && i<480;i++){
        UIView *v=q[i];if(v==utEye || v==utPhotoLabel || v.hidden || v.alpha<.01)continue;
        CGRect f=[v convertRect:v.bounds toView:window];
        if(CGRectGetMinY(f)>row+60)continue;
        if(fabs(CGRectGetMidY(f)-row)<30 && CGRectGetMidX(f)>window.bounds.size.width*.72 &&
           f.size.width>=16 && f.size.width<=72 && f.size.height<=72){
            NSString *name=NSStringFromClass(v.class);
            if([name containsString:@"SearchButton"] || [name containsString:@"SearchIcon"] ||
                [name containsString:@"SearchEntrance"] || [v.accessibilityLabel isEqual:@"Поиск"] ||
                [v.accessibilityLabel isEqual:@"Search"]){
                match=v;break;
            }
        }
        if(q.count<480)[q addObjectsFromArray:v.subviews];
    }
    if(!match && last.window==window)match=last;
    if(!match)return CGRectZero;
    last=match;
    UIView *glyph=match;
    if([match isKindOfClass:UIButton.class] && ((UIButton *)match).imageView.window)glyph=((UIButton *)match).imageView;
    else for(UIView *v in match.subviews)if([v isKindOfClass:UIImageView.class] && !v.hidden && v.bounds.size.width>=16){glyph=v;break;}
    CGRect rect=[glyph convertRect:glyph.bounds toView:window];
    if(CGRectIsEmpty(rect) || CGRectGetMidX(rect)<window.bounds.size.width*.72 || fabs(CGRectGetMidY(rect)-row)>30)return CGRectZero;
    UIImage *icon=[glyph isKindOfClass:UIImageView.class]?((UIImageView *)glyph).image:nil;
    CGFloat size=rect.size.width>30?22:rect.size.width;
    *line=UTSearchStroke(icon,size);
    return CGRectMake(CGRectGetMidX(rect)-size*.5,CGRectGetMidY(rect)-size*.5,size,size);
}
static UIImage *UTEyeImage(CGFloat width,CGFloat line){
    static UIImage *cached;
    static CGFloat lastWidth,lastLine;
    if(cached && fabs(width-lastWidth)<.1 && fabs(line-lastLine)<.05)return cached;
    lastWidth=width;lastLine=line;
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(width,width)];
    UIImage *image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        CGFloat m=width*.5,p=line*.5;
        UIBezierPath *path=[UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(p,m)];
        [path addCurveToPoint:CGPointMake(width-p,m) controlPoint1:CGPointMake(width*.26,width*.06) controlPoint2:CGPointMake(width*.74,width*.06)];
        [path addCurveToPoint:CGPointMake(p,m) controlPoint1:CGPointMake(width*.74,width*.94) controlPoint2:CGPointMake(width*.26,width*.94)];
        [path closePath];
        path.lineWidth=line;path.lineJoinStyle=kCGLineJoinRound;
        [UIColor.whiteColor setStroke];[path stroke];
        CGFloat radius=width*.14;
        UIBezierPath *iris=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(m-radius,m-radius,radius*2,radius*2)];
        iris.lineWidth=line;[iris stroke];
    }];
    cached=[image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    return cached;
}
static void UTSimple(UIView *root){
    CLDSettings *prefs=CLDSettings.shared;
    if(root && UTFeedBlocked(utFeedHost))root=nil;
    BOOL simple=[prefs boolForKey:@"feed.simple"];
    utEyeRoot=root; BOOL eye=root.window && [prefs boolForKey:@"ut.eye"];

    BOOL wasClean=utDim;
    utDim=eye && UTDimEnabled();
    UTNativeScreen(utFeedHost,utDim);
    if(!eye){[utEye removeFromSuperview];utEye=nil;}
    else {
        if(!utEye){
            utEye=[UIButton buttonWithType:UIButtonTypeSystem];
            utEye.tintColor=UIColor.whiteColor;
            utEye.backgroundColor=UIColor.clearColor;
            utEye.accessibilityLabel=@"Простой экран";
            [utEye addAction:[UIAction actionWithHandler:^(UIAction *a){if(![CLDSettings.shared boolForKey:@"ut.eye"]||!utEyeRoot.window)return;[NSUserDefaults.standardUserDefaults setBool:!utDim forKey:@"unitytok.eye.active"];UTSimple(utEyeRoot);}] forControlEvents:UIControlEventTouchUpInside];
        }
        UIWindow *window=root.window;
        if(utEye.superview!=window)[window addSubview:utEye];
        [window bringSubviewToFront:utEye];
        CGFloat y=window.safeAreaInsets.top+24;
        NSValue *anchor=objc_getAssociatedObject(window,sel_registerName("utExpressiveTabsCenter"));
        if(anchor && fabs(anchor.CGPointValue.y-y)<22)y=anchor.CGPointValue.y;
        CGRect bar=[objc_getAssociatedObject(window,sel_registerName("utTabsFrame")) CGRectValue];
        CGFloat inset=window.safeAreaInsets.left;
        CGFloat center=inset+MIN(44,MAX(36,window.bounds.size.width*.105));
        CGFloat glyph=22,line=2.1;
        if(!CGRectIsEmpty(bar) && fabs(CGRectGetMidY(bar)-y)<4){
            center=MAX(inset+29,MIN(center,CGRectGetMinX(bar)-23));

        }
        CGRect search=UTSearchGlyphRect(window,y,&line);
        if(!CGRectIsEmpty(search)){
            y=CGRectGetMidY(search);
            center=inset+CGRectGetMaxX(window.bounds)-window.safeAreaInsets.right-CGRectGetMidX(search);
            glyph=search.size.width;
        }
        utEye.frame=CGRectMake(center-22,y-22,44,44);
        utEye.layer.shadowOpacity=0;
        utEye.layer.borderWidth=0;
        utEye.accessibilityValue=utDim?@"Включён":@"Выключен";
        [utEye setImage:UTEyeImage(glyph,line) forState:UIControlStateNormal];
    }
    if(!utDim){
        [utPhotoLabel removeFromSuperview];
        if(wasClean && !utOriginalPure && UTAlbumInFeed(utAlbum) && [utAlbum respondsToSelector:@selector(syncClearModeStateWithEnabled:forceRefresh:)])
            [(id<UTAlbumMode>)utAlbum syncClearModeStateWithEnabled:NO forceRefresh:YES];
    }else{
        UIViewController *prior=utAlbum;
        if(!UTAlbumInFeed(prior)){
            utAlbum=nil;
            for(UIViewController *album in utAlbums.allObjects)if(UTAlbumInFeed(album)){utAlbum=album;break;}
        }
        if(utAlbum && (!wasClean || prior!=utAlbum))UTRefreshAlbum(utAlbum);
        else UTPhotoStatus(utAlbum);
    }
    for(UIView *v in utSimpleViews)v.alpha=[[utSimpleViews objectForKey:v] doubleValue];
    [utSimpleViews removeAllObjects];
    for(UIView *bar in utTops.allObjects)UTDimView(bar,utDim && bar.window==root.window);
    for(UIView *rail in utRails.allObjects)UTLayoutRail(rail);
    if(!root)return;
    BOOL like=[prefs boolForKey:@"ut.hideLike"],comment=[prefs boolForKey:@"ut.hideComment"],save=[prefs boolForKey:@"ut.hideCollect"],share=[prefs boolForKey:@"ut.hideShare"],avatar=[prefs boolForKey:@"ut.hideAvatar"];
    if(!(simple||like||comment||save||share||avatar||utDim))return;
    if(!utSimpleViews)utSimpleViews=[NSMapTable weakToStrongObjectsMapTable];
    NSMutableArray *q=[root.subviews mutableCopy];
    if(root.window && utDim){
        // The navigation search control belongs to the home container outside the video cell.
        NSMutableArray *bars=[root.window.subviews mutableCopy];
        for(NSUInteger i=0;i<bars.count && i<280;i++){
            UIView *bar=bars[i];
            if(bar==utEye || bar.hidden || [utTops containsObject:bar] || bar.alpha<.01)continue;
            CGRect frame=[bar convertRect:bar.bounds toView:root.window];
            if(CGRectGetMinY(frame)>root.window.safeAreaInsets.top+90)continue;
            NSString *cls=NSStringFromClass(bar.class);
            BOOL search=[cls containsString:@"SearchButton"] || [cls containsString:@"SearchEntrance"] || [cls containsString:@"SearchIcon"] ||
                ([bar isKindOfClass:UIControl.class] && ([bar.accessibilityLabel isEqual:@"Поиск"] || [bar.accessibilityLabel isEqual:@"Search"]));
            if(search && frame.size.height<90){
                [utSimpleViews setObject:@(bar.alpha) forKey:bar];bar.alpha=0;continue;
            }
            if(bars.count<280)[bars addObjectsFromArray:bar.subviews];
        }
        for(UIView *s in root.window.subviews)if(s!=root && ![root isDescendantOfView:s] && [NSStringFromClass(s.class) containsString:@"TabBar"])[q addObject:s];
        for(UIView *parent=root.superview;parent;parent=parent.superview){
            for(UIView *s in parent.subviews)if([NSStringFromClass(s.class) containsString:@"TabBar"] && ![q containsObject:s])[q addObject:s];
        }
    }
    for(NSUInteger i=0;i<q.count && i<900;i++){
        UIView *v=q[i];NSString *name=NSStringFromClass(v.class);
        if(v.hidden || v.alpha<.01 || v==utEye || !v.window)continue;

        if([utRails containsObject:v] || [utTops containsObject:v] || [utSimpleViews objectForKey:v])continue;
        BOOL top=[name containsString:@"SearchButton"]||[name containsString:@"LiveButton"];
        BOOL action=[name containsString:@"Interaction"]||[name containsString:@"Button"];
        BOOL hide=((simple||avatar)&&[name containsString:@"PlayInteractionUserAvatar"])||
        (simple&&([name containsString:@"PlayInteractionMusic"]||[name containsString:@"MusicTitle"]||[name containsString:@"MusicMarquee"]))||
        (action&&((like&&([name containsString:@"Digg"]||[name containsString:@"Like"]))||(comment&&[name containsString:@"Comment"])||(save&&([name containsString:@"Collect"]||[name containsString:@"Favorite"]))||(share&&[name containsString:@"Share"])));
        BOOL caption=[name containsString:@"PlayInteractionDescription"] || [name containsString:@"PlayInteractionAuthor"] || [name containsString:@"PhotoAlbumTag"] || [name containsString:@"PhotoModeTag"] || [name containsString:@"TitlePanelDescription"];
        BOOL fade=utDim&&(caption||top||[name containsString:@"TabBar"]||[name containsString:@"InteractionButton"]||
            [name containsString:@"PlayInteractionMusic"] || [name containsString:@"PlayInteractionUserAvatar"]);
        // Preserve the native exit, pause, speed and seek controls.
        if(utDim && ([name containsString:@"ClearMode"] || [name containsString:@"ProgressSlider"]))continue;
        if([utSimpleViews objectForKey:v])continue;
        if(fade)for(UIView *a=v.superview;a && a!=root;a=a.superview)if([utSimpleViews objectForKey:a]){fade=NO;break;}
        if(hide||fade){[utSimpleViews setObject:@(v.alpha) forKey:v];v.alpha=0;}
        if(!hide && !fade && q.count<900)[q addObjectsFromArray:v.subviews];
    }
}
static NSString *UT8String(id object) {
    if([object isKindOfClass:NSString.class])return object;
    return [object isKindOfClass:NSNumber.class]?[object stringValue]:@"";
}
static double UT8Number(id object,NSString *name) {
    id v=CLDSafeKV(object,name);
    return [v respondsToSelector:@selector(doubleValue)]?[v doubleValue]:0;
}
static UIView *UT8Find(UIView *root,NSArray *names,int depth) {
    if(!root || root.hidden || root.alpha<.02 || depth<0)return nil;
    if([names containsObject:NSStringFromClass(root.class)] && root.bounds.size.width>16 &&
       CGRectIntersectsRect([root convertRect:root.bounds toView:root.window],root.window.bounds))return root;
    if(root.window && !CGRectIntersectsRect([root convertRect:root.bounds toView:root.window],root.window.bounds) && root.clipsToBounds)return nil;
    for(UIView *child in root.subviews.reverseObjectEnumerator){
        UIView *hit=UT8Find(child,names,depth-1);
        if(hit)return hit;
    }
    return nil;
}

extern id CLDPlayingEngine(void);
static NSString *UTCaption(id post){
    for(NSString *key in @[@"descriptionString",@"captionWithLineBreaks",@"desc"]){
        NSString *v=UT8String(CLDSafeKV(post,key));
        if(v.length)return v;
    }
    return @"";
}
static NSString *UTVideoID(id post){
    NSString *v=UT8String(CLDSafeKV(post,@"itemID"));
    return v.length?v:UT8String(CLDSafeKV(post,@"awemeID"));
}
// Match a numbered episode, never just a number or a generic tag.
static NSArray *UT8Episode(NSString *text){
    if(!text.length || text.length>6000)return nil;
    static NSRegularExpression *rx,*ordinal;
    static NSArray *words;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        words=@[@"перв",@"втор",@"трет",@"четверт",@"пят",@"шест",@"седьм",@"восьм",@"девят",@"десят"];
        ordinal=[NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}])((?:перв|втор|трет|четверт|пят|шест|седьм|восьм|девят|десят))(?:ая|ья|ий|ый|ой|ую|ью|ей|ье|ое|я)(?![\\p{L}])" options:0 error:nil];
        rx=[NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}\\d])(?:(часть|части|частью|серия|серии|эпизод|part|episode|pt|ч\\.|сер\\.)\\s*[№#.:\\-]?\\s*(\\d{1,3})|(\\d{1,3})\\s*(?:-?(?:я|ая|ый|ой)\\s*)?(часть|части|частью|серия|серии|эпизод))(?![\\p{L}\\d])" options:NSRegularExpressionCaseInsensitive error:nil];
    });
    text=[[text lowercaseString] stringByReplacingOccurrencesOfString:@"ё" withString:@"е"];
    for(NSTextCheckingResult *match in [ordinal matchesInString:text options:0 range:NSMakeRange(0,text.length)].reverseObjectEnumerator){
        NSUInteger n=[words indexOfObject:[text substringWithRange:[match rangeAtIndex:1]]];
        if(n!=NSNotFound)text=[text stringByReplacingCharactersInRange:match.range withString:@(n+1).stringValue];
    }
    NSTextCheckingResult *m=[rx firstMatchInString:text options:0 range:NSMakeRange(0,text.length)];
    if(!m)return nil;
    BOOL reverse=[m rangeAtIndex:1].location==NSNotFound;
    NSInteger number=[[text substringWithRange:[m rangeAtIndex:reverse?3:2]] integerValue];
    if(number<1||number>=999)return nil;
    NSString *kind=[text substringWithRange:[m rangeAtIndex:reverse?4:1]];
    NSString *title=[text stringByReplacingCharactersInRange:m.range withString:@" "];
    title=[title stringByReplacingOccurrencesOfString:@"[#@]\\S+|[^\\p{L}\\d ]+" withString:@" " options:NSRegularExpressionSearch range:NSMakeRange(0,title.length)];
    title=[title stringByReplacingOccurrencesOfString:@"\\s+" withString:@" " options:NSRegularExpressionSearch range:NSMakeRange(0,title.length)];
    title=[title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if([kind hasPrefix:@"част"])kind=@"часть";
    if([kind hasPrefix:@"сер"])kind=@"серия";
    return @[title,@(number),kind];
}
@interface UT8Posts:NSObject
- (instancetype)initWithUserID:(NSString *)uid;
- (void)refreshWithCompletion:(void (^)(void))callback;
@end
static char utSeriesKey;
NSString *UTSpeedItemID(void){
    id key=CLDSafeKV(utFeedHost,@"currentAwemeID");
    return [key isKindOfClass:NSString.class]?key:[key isKindOfClass:NSNumber.class]?[key stringValue]:nil;
}
id UTCurrentFeedPlayer(void) {
    return NSThread.isMainThread && utFeedHost.viewIfLoaded.window ? CLDSafeKV(utFeedHost,@"currentPlayer") : nil;
}

// A search initiated by the episode button is consumed once, in the same window.
static NSString *utQuery;
static __weak UIWindow *utQueryWindow;
static CFTimeInterval utQueryUntil;
static UITextField *UTSearchField(UIView *root,int depth){
    if(!root || root.hidden || depth<0 || root.alpha<.01)return nil;
    if([root isKindOfClass:UITextField.class] && ![(UITextField *)root isSecureTextEntry])return (UITextField *)root;
    for(UIView *child in root.subviews){
        UITextField *field=UTSearchField(child,depth-1);
        if(field)return field;
    }
    return nil;
}
@protocol UTSearchSubmit <NSObject>
- (void)searchButtonTapped;
@end
static void UTSubmitEpisode(UIViewController *vc){
    if(!utQuery.length || !utQueryWindow || vc.viewIfLoaded.window!=utQueryWindow || CACurrentMediaTime()>utQueryUntil)return;
    UIView *container=CLDSafeKV(vc,@"searchBarContainerView");
    if(![container isKindOfClass:UIView.class])container=nil;
    UIView *bar=UT8Find(vc.view,@[@"AWESearchBar",@"UISearchBar",@"TUXSearchBar"],18);
    UITextField *field=UTSearchField(container,10) ?: UTSearchField(bar,10);
    if(!field){
        UITextField *candidate=UTSearchField(vc.view,14);
        if(candidate.isFirstResponder && [candidate convertRect:candidate.bounds toView:utQueryWindow].origin.y<190)field=candidate;
    }
    if(!field || !field.window)return;
    if(field.text.length && ![field.text isEqual:utQuery]){utQuery=nil;return;}
    NSString *q=utQuery;utQuery=nil;
    if(!field.text.length){field.text=q;[field sendActionsForControlEvents:UIControlEventEditingChanged];}
    dispatch_async(dispatch_get_main_queue(),^{
        if(!field.window || ![field.text isEqual:q] || !vc.viewIfLoaded.window)return;
        if([vc respondsToSelector:@selector(searchButtonTapped)])[(id<UTSearchSubmit>)vc searchButtonTapped];
        else if([field.delegate respondsToSelector:@selector(textFieldShouldReturn:)])[field.delegate textFieldShouldReturn:field];
    });
}
%hook AWESearchViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if(!utQuery.length || CACurrentMediaTime()>utQueryUntil)return;
    __weak UIViewController *weak=(UIViewController *)self;
    NSString *pending=utQuery;
    for(NSNumber *delay in @[@50,@250,@600,@1100]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,delay.integerValue*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if(weak && pending==utQuery)UTSubmitEpisode(weak);
        });
    }
}
%end

static NSString *UTResumeKey(void){
    return [@"ut.resume." stringByAppendingString:UTAccount.shared.currentUID?:@"guest"];
}
static NSDictionary *utPending;
static CFTimeInterval utDeadline;
static void UTProgress(UIViewController *vc){
    static CFTimeInterval last;
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || UTFeedBlocked(vc) || CACurrentMediaTime()-last<1)return;
    static __weak UIView *previousRoot;
    static __weak id previousVideo;
    static CFTimeInterval painted;
    last=CACurrentMediaTime();
    id video=CLDSafeKV(vc,@"currentPlayingAweme")?:CLDSafeKV(vc,@"currentAweme");
    if(previousRoot!=vc.view || video!=previousVideo || last-painted>4){
        previousVideo=video;previousRoot=vc.view;painted=last;
        UTSimple(vc.view);
    }
    if(![CLDSettings.shared boolForKey:@"feed.resume"]){utPending=nil;return;}
    id model=CLDSafeKV(vc,@"currentPlayingAweme")?:CLDSafeKV(vc,@"currentAweme");
    NSString *item=UTVideoID(model),*author=UT8String(CLDSafeKV(CLDSafeKV(model,@"author"),@"uniqueID"));
    if(!item.longLongValue || !author.length)return;
    NSString *key=UTResumeKey();
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    static BOOL offered;
    if(!offered){
        offered=YES;
        NSDictionary *saved=[d dictionaryForKey:key];
        if(saved){
            utPending=saved;utDeadline=last+20;
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Продолжить просмотр?" message:[NSString stringWithFormat:@"@%@ · %ld с",saved[@"author"],(long)[saved[@"time"] integerValue]] preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"Пропустить" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act){utPending=nil;}]];
            [a addAction:[UIAlertAction actionWithTitle:@"Продолжить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act){
                utPending=saved;utDeadline=CACurrentMediaTime()+20;
                if(![item isEqual:saved[@"id"]])CLDOpenTikTokURL([NSURL URLWithString:[NSString stringWithFormat:@"https://www.tiktok.com/@%@/video/%@",saved[@"author"],saved[@"id"]]]);
            }]];
            [vc presentViewController:a animated:YES completion:nil];return;
        }
    }
    id e=UTVisibleEngine(vc.view.window);
    double time=UT8Number(e,@"currentPlaybackTime"),duration=UT8Number(e,@"duration");
    if(utPending && last>utDeadline)utPending=nil;
    if(utPending){
        if(![item isEqual:utPending[@"id"]] || duration<1)return;
        SEL seek=NSSelectorFromString(@"setCurrentPlaybackTime:complete:");
        if([e respondsToSelector:seek]){
            double t=[utPending[@"time"] doubleValue];utPending=nil;
            if(t>0 && t<duration)((void(*)(id,SEL,double,id))objc_msgSend)(e,seek,t,nil);
        }
        return;
    }
    if(time>2 && duration>time+2)[d setObject:@{@"id":item,@"author":author,@"time":@(time)} forKey:key];
    else if(duration>1 && time>=duration-2)[d removeObjectForKey:key];
}
@interface UT8Series:NSObject
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic,strong) id posts;
@property(nonatomic,copy) NSString *item,*title,*uid,*kind;
@property(nonatomic) NSInteger number;
@property(nonatomic) BOOL requested,done;
@property(nonatomic) CFTimeInterval started,lastProbe,lastValid;
@end
@implementation UT8Series
-(void)clear {
    [self.button removeFromSuperview]; self.button=nil; self.posts=nil;self.item=nil;
    self.number=0;self.requested=NO;self.done=NO;
}
-(void)open {
    if(!self.host.viewIfLoaded.window || !self.number)return;
    id current=CLDSafeKV(self.host,@"currentPlayingAweme")?:CLDSafeKV(self.host,@"currentAweme");
    if(![self.item isEqual:UTVideoID(current)])return;
    id list=CLDSafeKV(self.posts,@"dataSource");
    if(![list isKindOfClass:NSArray.class] || ![list count])list=CLDSafeKV(self.posts,@"originDataSource");
    NSURL *url=nil;
    if([list isKindOfClass:NSArray.class]) for(id post in [list copy]){
        NSArray *part=UT8Episode(UTCaption(post));
        if(!part || [part[1] integerValue]!=self.number+1)continue;
        BOOL shared=NO;
        for(NSString *word in [self.title componentsSeparatedByString:@" "])
            if(word.length>=5 && [part[0] localizedCaseInsensitiveContainsString:word]){shared=YES;break;}
        if(!shared && self.title.length>=3 && ![self.title isEqual:UT8String(CLDSafeKV(CLDSafeKV(current,@"author"),@"uniqueID"))] && ![part[0] localizedCaseInsensitiveContainsString:self.title] &&
           (![part[0] length] || ![self.title localizedCaseInsensitiveContainsString:part[0]]))continue;
        id author=CLDSafeKV(post,@"author");
        NSString *handle=UT8String(CLDSafeKV(author,@"uniqueID"));
        NSString *item=UTVideoID(post);
        if(!handle.length || item.longLongValue<=0 || ![UT8String(CLDSafeKV(author,@"userID")?:CLDSafeKV(author,@"uid")) isEqual:self.uid])continue;
        url=[NSURL URLWithString:[NSString stringWithFormat:@"https://www.tiktok.com/@%@/video/%lld",[handle stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet],item.longLongValue]];
        if(url)break;
    }
    if(!url){
        NSURLComponents *c=[NSURLComponents componentsWithString:@"https://www.tiktok.com/search"];
        NSString *query=[NSString stringWithFormat:@"%@ %@ %ld",self.title,self.kind,(long)self.number+1];
        utQuery=query;utQueryUntil=CACurrentMediaTime()+4;
        utQueryWindow=self.host.viewIfLoaded.window;
        c.queryItems=@[[NSURLQueryItem queryItemWithName:@"q" value:query],
                       [NSURLQueryItem queryItemWithName:@"keyword" value:query]];
        url=c.URL;
    }
    [self.button removeFromSuperview];self.done=YES;
    if(url)CLDOpenTikTokURL(url);
}
-(void)tick {
    UIViewController *vc=self.host;
    if(!vc){[self.timer invalidate];return;}
    UIWindow *w=vc.viewIfLoaded.window;
    if(!w || w.hidden || vc.presentedViewController || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       ![CLDSettings.shared boolForKey:@"feed.nextPart"]){[self clear];return;}
    id model=CLDSafeKV(vc,@"currentPlayingAweme")?:CLDSafeKV(vc,@"currentAweme");
    NSString *item=UTVideoID(model);
    if(!item.length){[self clear];return;}
    if(![item isEqual:self.item]){
        [self clear];self.item=item;self.started=CACurrentMediaTime();self.lastProbe=self.lastValid=0;
        self.title=UTCaption(model);
        id author=CLDSafeKV(model,@"author");
        self.uid=UT8String(CLDSafeKV(author,@"userID")?:CLDSafeKV(author,@"uid"));
        NSString *handle=UT8String(CLDSafeKV(author,@"uniqueID"));
        NSArray *ep=UT8Episode(self.title);
        if(ep){
            self.title=[ep[0] length]?ep[0]:(handle.length?handle:UT8String(CLDSafeKV(author,@"nickname")));
            self.number=[ep[1] integerValue];self.kind=ep[2];
        }
    }
    if(self.done)return;
    if(!self.number && CACurrentMediaTime()-self.lastProbe>=1.0){
        self.lastProbe=CACurrentMediaTime();
        NSArray *fresh=UT8Episode(UTCaption(model));
        if(fresh){
            self.kind=fresh[2];self.number=[fresh[1] integerValue];self.title=fresh[0];
        }
    }
    else if(!self.number)return;
    if(!self.number){
        UILabel *caption=(id)UT8Find(vc.view,@[@"TTKMediaSubtitleLabel"],17);
        NSArray *ep=[caption isKindOfClass:UILabel.class]?UT8Episode(caption.text):nil;
        if(ep){self.kind=ep[2];self.number=[ep[1] integerValue];if(!self.title.length)self.title=ep[0];}
    }
    if(!self.number)return;
    if(!self.title.length)self.title=UT8String(CLDSafeKV(CLDSafeKV(model,@"author"),@"uniqueID")) ?: @"";
    if(!self.kind.length)self.kind=@"часть";
    if(self.title.length>100)self.title=[self.title substringWithRange:[self.title rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,100)]];
    id engine=UTVisibleEngine(w) ?: CLDPlayingEngine();
    double duration=UT8Number(engine,@"duration"), now=UT8Number(engine,@"currentPlaybackTime");
    id player=UTCurrentFeedPlayer();
    if(!(now>0))now=UT8Number(player,@"currentPlaybackTime");
    if(!(now>0))now=UT8Number(player,@"currentTime");
    double seconds=UT8Number(CLDSafeKV(model,@"video"),@"duration")/1000.;
    if(!(duration>1))duration=UT8Number(player,@"duration");
    if(seconds>1 && (duration<=1 || duration>seconds*100))duration=seconds;
    if(duration>1 && now>duration*10 && now<=duration*1000+500)now/=1000.;
    if(!(duration>1 && now>0 && now<=duration+.5)){
        if(self.lastValid>0 && CACurrentMediaTime()-self.lastValid<1)return;
        if(!(seconds>1))return;
        duration=seconds;
        now=fmod(CACurrentMediaTime()-self.started,seconds);
    }else self.lastValid=CACurrentMediaTime();
    double left=duration-now;
    if(!self.requested && left<9 && now>duration*.36){
        self.requested=YES;
        Class cls=NSClassFromString(@"AWEUserPostsDataManager");
        if(self.uid.length && [cls instancesRespondToSelector:@selector(initWithUserID:)] && [cls instancesRespondToSelector:@selector(refreshWithCompletion:)]){
            @try{
                UT8Posts *posts=[(UT8Posts *)[cls alloc] initWithUserID:self.uid];
                self.posts=posts;
                [posts refreshWithCompletion:^{}];
            }@catch(__unused NSException *exception){self.posts=nil;}
        }
    }
    if(left>MIN(7.,duration*.45)){self.button.hidden=YES;return;}
    if(!self.button){
        UIButtonConfiguration *style=[UIButtonConfiguration filledButtonConfiguration];
        style.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
        UIColor *tone=CLDTheme.shared.accentBright;style.baseBackgroundColor=tone;
        CGFloat red=0,green=0,blue=0;[tone getRed:&red green:&green blue:&blue alpha:nil];style.baseForegroundColor=(red*.299+green*.587+blue*.114>.56)?UIColor.blackColor:UIColor.whiteColor;
        style.title=[NSString stringWithFormat:@"Следующая часть · %ld",(long)self.number+1];
        style.image=[UIImage systemImageNamed:@"forward.end.fill"];style.imagePadding=8;
        self.button=[UIButton buttonWithConfiguration:style primaryAction:nil];
        self.button.translatesAutoresizingMaskIntoConstraints=NO;
        [self.button addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
        [vc.view addSubview:self.button];
        [NSLayoutConstraint activateConstraints:@[
            [self.button.centerXAnchor constraintEqualToAnchor:vc.view.centerXAnchor],
            [self.button.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:66],
            [self.button.widthAnchor constraintLessThanOrEqualToAnchor:vc.view.widthAnchor constant:-30]]];
    }
    if(self.button.hidden || vc.view.subviews.lastObject!=self.button)[vc.view bringSubviewToFront:self.button];
    self.button.hidden=NO;
}
@end

%hook TTKFeedExitClearModeElement
- (void)exitButtonTapped {
    if(utCleanPage && utDim && !UTFeedBlocked(utCleanPage)){
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"unitytok.eye.active"];
        UTSimple(utEyeRoot);
    }
    %orig;
}
%end
%hook AWENewFeedTableViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    utFeedHost=(UIViewController *)self;
    UTSimple(utFeedHost.view);
    if([NSUserDefaults.standardUserDefaults boolForKey:@"ut.journeyOffer"]){
        __weak UIViewController *weakPage=utFeedHost;
        for(int delay=1;delay<=6;delay+=2)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,delay*NSEC_PER_SEC),dispatch_get_main_queue(),^{UT119OfferLogin(weakPage);});
    }
    UT8Series *state=objc_getAssociatedObject(self,&utSeriesKey);
    if(!state){
        state=[UT8Series new];state.host=(UIViewController *)self;
        objc_setAssociatedObject(self,&utSeriesKey,state,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [state.timer invalidate];
    __weak UT8Series *weak=state;
    state.timer=[NSTimer timerWithTimeInterval:.35 repeats:YES block:^(NSTimer *timer){
        UT8Series *live=weak;
        if(live.host==utFeedHost){
            BOOL blocked=UTFeedBlocked(live.host);
            if(utEye && (blocked || ![CLDSettings.shared boolForKey:@"ut.eye"]))UTSimple(nil);
            else if(!blocked && !utEye && [CLDSettings.shared boolForKey:@"ut.eye"])UTSimple(live.host.view);
        }
        if(!live){[timer invalidate];return;}
        @try {
            if(utSplash && live.host.viewIfLoaded.window){
                id e=UTVisibleEngine(live.host.view.window)?:UTCurrentFeedPlayer();
                if(UT8Number(e,@"currentPlaybackTime")>0 || (UT8Number(e,@"playbackState")==1 && UT8Number(e,@"duration")>0))UTFinishIntro();
            }
            UTProgress(live.host);[live tick];} @catch(__unused NSException *e){[live clear];}
    }];
    state.timer.tolerance=.06;
    [NSRunLoop.mainRunLoop addTimer:state.timer forMode:NSRunLoopCommonModes];
}
- (void)viewWillDisappear:(BOOL)animated {
    UT8Series *state=objc_getAssociatedObject(self,&utSeriesKey);
    if(utFeedHost==(UIViewController *)self)utFeedHost=nil;
    [state.timer invalidate];[state clear];
    if(!utFeedHost)UTSimple(nil);
    %orig;
}
%end
%ctor {
    if(CLDModDisabled())return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        if(![CLDSettings.shared boolForKey:@"ut.eye"])[NSUserDefaults.standardUserDefaults removeObjectForKey:@"unitytok.eye.active"];
        for(UIView *rail in utRails.allObjects)[rail setNeedsLayout];
        UTSimple(UTFeedBlocked(utFeedHost)?nil:utFeedHost.view);
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        dispatch_async(dispatch_get_main_queue(),^{
            if(![CLDSettings.shared boolForKey:@"feed.fastStart"] || NSProcessInfo.processInfo.lowPowerModeEnabled || UIApplication.sharedApplication.applicationState==UIApplicationStateBackground)return;
            @try{
                id manager=CLDSafeKV(NSClassFromString(@"TTKFeedInitFetchPrefetchManager"),@"shared");
                SEL start=NSSelectorFromString(@"simpleInitFetch");
                if([manager respondsToSelector:start] && [manager respondsToSelector:NSSelectorFromString(@"hasInitFetchPrefetch")] &&
                    ![CLDSafeKV(manager,@"hasInitFetchPrefetch") boolValue])((void(*)(id,SEL))objc_msgSend)(manager,start);
            }@catch(__unused NSException *exception){}
        });
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        UTIntro();UTUpdates();
    }];
}
