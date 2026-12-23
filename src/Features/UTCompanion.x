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
static CGFloat UTEyeOpacity(void){
    NSNumber *value=[CLDSettings.shared objectForKey:@"ut.eye.percent"];
    return 1-MIN(100,MAX(0,[value respondsToSelector:@selector(doubleValue)]?value.doubleValue:90))/100.;
}
static BOOL UTDimEnabled(void){
    return [CLDSettings.shared boolForKey:@"ut.eye"] && [NSUserDefaults.standardUserDefaults boolForKey:@"unitytok.eye.active"];
}
static void UTDimView(UIView *v,BOOL on){
    NSNumber *prior=objc_getAssociatedObject(v,&utDimAlpha);
    if(on && !prior && v.alpha>.01){
        prior=@(v.alpha);
        objc_setAssociatedObject(v,&utDimAlpha,prior,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if(!prior)return;
    CGFloat alpha=prior.doubleValue*(on?UTEyeOpacity():1);
    if(fabs(v.alpha-alpha)>.001)v.alpha=alpha;
    if(!on)objc_setAssociatedObject(v,&utDimAlpha,nil,OBJC_ASSOCIATION_ASSIGN);
}
void UTRegisterFeedTop(UIView *host){
    if(!host || host.bounds.size.height>160)return;
    if(!utTops)utTops=[NSHashTable weakObjectsHashTable];
    [utTops addObject:host];
    UTDimView(host,UTDimEnabled() && host.window);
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
        UTDimView(rail,rail.window && UTDimEnabled());
        if(mask || objc_getAssociatedObject(rail,&wasCompact))UTCompactRail(rail,rail.window?mask:0,3);
        objc_setAssociatedObject(rail,&wasCompact,mask?@YES:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }];
    objc_setAssociatedObject(rail,&busy,nil,OBJC_ASSOCIATION_ASSIGN);
}
static UIButton *utEye;
static __weak UIView *utEyeRoot;
static void UTSimple(UIView *root){
    CLDSettings *prefs=CLDSettings.shared;
    BOOL simple=[prefs boolForKey:@"feed.simple"];
    utEyeRoot=root; BOOL eye=root.window && [prefs boolForKey:@"ut.eye"];

    utDim=eye && UTDimEnabled();
    if(!eye){[utEye removeFromSuperview];utEye=nil;}
    else {
        if(!utEye){
            utEye=[UIButton buttonWithType:UIButtonTypeSystem];
            utEye.tintColor=UIColor.whiteColor;
            utEye.backgroundColor=UIColor.clearColor;
            utEye.accessibilityLabel=@"Кнопка Прозрачности";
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
        CGFloat glyph=17;
        if(!CGRectIsEmpty(bar) && fabs(CGRectGetMidY(bar)-y)<4){
            center=MAX(inset+29,MIN(center,CGRectGetMinX(bar)-23));
            glyph=MAX(15,MIN(18,bar.size.height*.52));
        }
        utEye.frame=CGRectMake(round(center)-22,y-22,44,44);
        utEye.layer.shadowOpacity=0;
        utEye.layer.borderWidth=0;
        utEye.accessibilityValue=utDim?[NSString stringWithFormat:@"Прозрачность %.0f%%",100*(1-UTEyeOpacity())]:@"Обычный вид";
        [utEye setImage:[UIImage systemImageNamed:utDim?@"eye.slash":@"eye" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:glyph weight:UIImageSymbolWeightRegular]] forState:UIControlStateNormal];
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
                [utSimpleViews setObject:@(bar.alpha) forKey:bar];bar.alpha*=UTEyeOpacity();continue;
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
        BOOL fade=utDim&&(caption||top||([v isKindOfClass:UIControl.class] && v.bounds.size.height<100)||[name containsString:@"TabBar"]||[name containsString:@"InteractionButton"]);
        if([utSimpleViews objectForKey:v])continue;
        if(fade)for(UIView *a=v.superview;a && a!=root;a=a.superview)if([utSimpleViews objectForKey:a]){fade=NO;break;}
        if(hide||fade){[utSimpleViews setObject:@(v.alpha) forKey:v];v.alpha=hide?0:v.alpha*UTEyeOpacity();}
        if(!hide && q.count<900)[q addObjectsFromArray:v.subviews];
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
static __weak UIViewController *utFeedHost;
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
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !vc.viewIfLoaded.window || vc.presentedViewController || CACurrentMediaTime()-last<1)return;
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

// A transient copy of the visible author's avatar travels with the navigation transition.
static __weak UIWindow *utSourceWindow;
static UIView *utPortrait;
static CFTimeInterval utCaptured;
static void UT8CaptureAvatar(UIViewController *feed) {
    utPortrait=nil;
    if(CLDPerfMode() || UIAccessibilityIsReduceMotionEnabled() || feed.presentedViewController)return;
    UIView *source=UT8Find(feed.viewIfLoaded,@[@"AWEPlayInteractionUserAvatarView"],22);
    UIView *avatar=CLDSafeKV(source,@"userAvatarView");
    if(![avatar isKindOfClass:UIView.class])avatar=source;
    if(!avatar.window || avatar.bounds.size.width<20 || avatar.bounds.size.width>108)return;
    utPortrait=[avatar snapshotViewAfterScreenUpdates:NO];
    utSourceWindow=avatar.window;
    utCaptured=CACurrentMediaTime();
    utPortrait.frame=[avatar convertRect:avatar.bounds toView:avatar.window];
    utPortrait.userInteractionEnabled=NO;
    __weak UIView *copy=utPortrait;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(utPortrait==copy)utPortrait=nil;
    });
}
static char utAvatarShown;
static void UT8Fly(UIViewController *profile){
    if(objc_getAssociatedObject(profile,&utAvatarShown))return;
    if(CLDPerfMode() || UIAccessibilityIsReduceMotionEnabled())return;
    UIWindow *w=profile.viewIfLoaded.window;
    if(!w)return;
    UIView *target=CLDSafeKV(profile,@"transitionAvatarView");
    if(![target isKindOfClass:UIView.class] || target.window!=w || target.bounds.size.width<36 || target.bounds.size.width>180)
        target=UT8Find(profile.view,@[@"TTKProfileAvatarContainerView",@"TTKAvatarView",@"TTKProfileAvatarSectionView",@"AWEAvatarView"],26);
    if(!target || target.bounds.size.width<36 || target.bounds.size.width>180)return;
    CGRect dest=[target convertRect:target.bounds toView:w];
    if(!CGRectIntersectsRect(dest,w.bounds) || CGRectIsEmpty(dest))return;
    objc_setAssociatedObject(profile,&utAvatarShown,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL fromFeed=utPortrait && w==utSourceWindow && CACurrentMediaTime()-utCaptured<1.1;
    CAKeyframeAnimation *bloom=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    bloom.values=@[fromFeed?@.68:@.48,@1.065,@1.0];
    bloom.keyTimes=@[@0,@.72,@1];
    bloom.duration=.34;
    bloom.calculationMode=kCAAnimationCubic;
    bloom.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [target.layer addAnimation:bloom forKey:@"ut.avatar.reveal"];
    if(!fromFeed)return;
    UIView *copy=utPortrait;utPortrait=nil;
    copy.clipsToBounds=YES;copy.layer.cornerRadius=copy.bounds.size.width/2;
    [w addSubview:copy];
    [UIView animateKeyframesWithDuration:.31 delay:0 options:UIViewKeyframeAnimationOptionAllowUserInteraction|UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
        [UIView addKeyframeWithRelativeStartTime:0 relativeDuration:.72 animations:^{
            copy.frame=CGRectInset(dest,-dest.size.width*.035,-dest.size.height*.035);
            copy.layer.cornerRadius=MIN(dest.size.width,dest.size.height)*.535;
        }];
        [UIView addKeyframeWithRelativeStartTime:.72 relativeDuration:.28 animations:^{
            copy.frame=dest;copy.layer.cornerRadius=MIN(dest.size.width,dest.size.height)*.5;
            copy.alpha=0;
        }];
    } completion:^(BOOL done){[copy removeFromSuperview];}];
}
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
            BOOL blocked=live.host.presentedViewController || live.host.navigationController.presentedViewController || !live.host.viewIfLoaded.window;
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
    UT8CaptureAvatar((UIViewController *)self);
    %orig;
}
%end
%hook TTKProfileOtherViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UIViewController *vc=(UIViewController *)self;
    objc_setAssociatedObject(vc,&utAvatarShown,nil,OBJC_ASSOCIATION_ASSIGN);
    __weak UIViewController *weak=vc;
    for(NSNumber *delay in @[@0,@65,@160,@340,@650]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,delay.integerValue*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            UIViewController *profile=weak;
            if(profile.viewIfLoaded.window && !profile.presentedViewController)UT8Fly(profile);
        });
    }
}
%end
%ctor {
    if(CLDModDisabled())return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        if(![CLDSettings.shared boolForKey:@"ut.eye"])[NSUserDefaults.standardUserDefaults removeObjectForKey:@"unitytok.eye.active"];
        for(UIView *rail in utRails.allObjects)[rail setNeedsLayout];
        if(utFeedHost.viewIfLoaded.window && !utFeedHost.presentedViewController)UTSimple(utFeedHost.view);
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
