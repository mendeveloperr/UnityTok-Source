#import <UIKit/UIKit.h>
#import "CLDLogger.h"
#import <AVFoundation/AVFoundation.h>
extern id UTCurrentFeedPlayer(void);
#import <objc/message.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"

static _Atomic(int) utActive,utLocked;
static __weak id utLockedEngine;
static __weak id utRateEngine;
void UTTrackRate(id engine,double rate) {
    if(!NSThread.isMainThread || !utActive || rate<1.95 || ![engine isKindOfClass:NSClassFromString(@"TTVideoEngine")])return;
    if(!utRateEngine)utRateEngine=engine;
}
static id UTTargetEngine(void);
static double utPanelRate; // accessed only on main during a menu action
static __weak id utOwner;
static __weak id utHoldModel;
static _Atomic(unsigned long) utGeneration;
static void UTRefreshHold(NSUInteger token);
extern id CLDPlayingEngine(void);
extern id UTVisibleEngine(UIWindow *window);
static id UTTargetEngine(void) {
    if(!NSThread.isMainThread)return nil;
    if(utActive && utRateEngine && !utLocked)return utRateEngine;
    for(UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes){
        if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState!=UISceneActivationStateForegroundActive)continue;
        id engine=UTVisibleEngine(scene.keyWindow);
        if(engine)return engine;
    }
    return utRateEngine ?: CLDPlayingEngine();
}
// These players have different setter ABIs. Check the encoding before each dispatch.
static BOOL UTWriteRate(id player, NSString *name, double rate) {
    if(!player)return NO;
    SEL setter=NSSelectorFromString(name);
    Method m=class_getInstanceMethod(object_getClass(player),setter);
    if(!m || method_getNumberOfArguments(m)!=3 || method_getTypeEncoding(m)[0]!='v')return NO;
    char arg[8]={0};method_getArgumentType(m,2,arg,sizeof(arg));
    if(arg[0]=='d')((void(*)(id,SEL,double))objc_msgSend)(player,setter,rate);
    else if(arg[0]=='f')((void(*)(id,SEL,float))objc_msgSend)(player,setter,(float)rate);
    else return NO;
    return YES;
}
static BOOL UTApplyEngine(id engine,double rate) {
    if(!NSThread.isMainThread || !isfinite(rate) || rate<.5 || rate>5.)return NO;
    static BOOL applying;
    if(applying)return NO;
    applying=YES;
    BOOL ok=NO;
    @try {
        if([engine isKindOfClass:NSClassFromString(@"TTVideoEngine")])
            return UTWriteRate(engine,@"setPlaybackSpeed:",rate);
        id current=UTCurrentFeedPlayer();
        if([current isKindOfClass:NSClassFromString(@"AWEVideoPlayerController")])
            current=CLDSafeKV(current,@"player") ?: current;
        if([current isKindOfClass:NSClassFromString(@"IESOwnPlayerWrapper")]){
            SEL allow=NSSelectorFromString(@"setPlayerChangePlaybackSpeedEnabled:");
            if([current respondsToSelector:allow])((void(*)(id,SEL,BOOL))objc_msgSend)(current,allow,YES);
            ok=UTWriteRate(current,@"setPlayerPlaybackSpeed:",rate);
        }else if([current isKindOfClass:AVPlayer.class]){
            AVPlayer *av=current;
            if(av.rate>0 && (rate<=2 || av.currentItem.canPlayFastForward)){
                av.rate=(float)rate;ok=YES;
            }
        }else if([current isKindOfClass:NSClassFromString(@"AWEVideoPlayerController")])
            ok=UTWriteRate(current,@"setPlaybackRate:",rate);
    } @catch(__unused NSException *e){ok=NO;
    } @finally {applying=NO;}
    return ok;
}
BOOL UTHoldingSpeed(void) { return utActive != 0; }
static double UTRate(void) {
    return 2.0 + .5 * MIN(6,MAX(0,[CLDSettings.shared integerForKey:@"speed.step"]));
}
static void UTUnlock(void);
double UTBoost(double rate) {
    if (fabs(rate-2.) >= .001) return rate;
    if (NSThread.isMainThread && utPanelRate>2.) return utPanelRate;
    if(NSThread.isMainThread && (utActive || utLocked)) return UTRate();
    return rate;
}
static double utBefore=1;
static __weak id utInitial;
void UTEndSpeed(void) {
    if(!utActive)return;
    id finished=utRateEngine ?: utInitial;
    utActive=0;utOwner=nil;utRateEngine=nil;
    if(utLocked || !finished)return;
    NSUInteger token=++utGeneration;
    dispatch_async(dispatch_get_main_queue(),^{
        if(token!=utGeneration || utActive || utLocked || finished!=UTTargetEngine())return;
        if([CLDSafeKV(finished,@"playbackSpeed") doubleValue]>1.99)UTApplyEngine(finished,utBefore);
    });
}
static void UTUnlock(void) {
    if(utLocked && !utActive){utActive=1;utRateEngine=utLockedEngine;}
    utLocked=0;utLockedEngine=nil;
    UTEndSpeed();
}
static void UTCheckRate(NSUInteger token,id engine, double last, CFTimeInterval previous, int sample);
void UTAfterNativeRate(id engine,double rate){
    if(!NSThread.isMainThread || fabs(rate-2.)>.001 || !(utActive || utLocked) || UTRate()<=2)return;
    if(engine!=(utLocked?utLockedEngine:utRateEngine))return;
    NSUInteger token=utGeneration;
    dispatch_async(dispatch_get_main_queue(),^{
        if(token==utGeneration && (utActive || utLocked) && engine==UTTargetEngine())
            UTApplyEngine(engine,UTRate());
    });
}
static void UTStartSpeed(id owner);
static void UTLock(void) {
    if(!NSThread.isMainThread || utLocked || ![CLDSettings.shared boolForKey:@"speed.boost"])return;
    if(!UTHoldingSpeed())UTStartSpeed(nil);
    id engine=UTTargetEngine();
    if(!engine)return;
    utLockedEngine=engine;
    utLocked=1;
    NSUInteger token=utGeneration;
    __weak id locked=engine;
    dispatch_async(dispatch_get_main_queue(),^{
        if(utLocked && locked && locked==utLockedEngine && utGeneration==token){
            UTApplyEngine(locked,UTRate());
            UTCheckRate(token,locked,0,0,0);
        }
    });
}
static void UTStartSpeed(id owner) {
    if (![CLDSettings.shared boolForKey:@"speed.boost"]) return;
    if(utLocked && (!utLockedEngine || utLockedEngine!=UTTargetEngine()))UTUnlock();
    if(utActive || utLocked)return;
    utInitial=UTTargetEngine();
    double previous=[CLDSafeKV(utInitial,@"playbackSpeed") doubleValue];
    utBefore=previous>=.5 && previous<=5?previous:1;
    utOwner=owner;
    utActive=1;
    NSUInteger token=++utGeneration;
    dispatch_async(dispatch_get_main_queue(),^{UTRefreshHold(token);});
}
static id UTSpeedText(id text) {
    if (!UTHoldingSpeed() && !utLocked) return text;
    if ([text isKindOfClass:NSAttributedString.class]) {
        NSMutableAttributedString *copy = [text mutableCopy];
        [copy.mutableString setString:UTSpeedText(copy.string)];
        return copy;
    }
    if (![text isKindOfClass:NSString.class]) return text;
    NSString *value=[NSString stringWithFormat:@"%g",UTRate()];
    return [text stringByReplacingOccurrencesOfString:@"(?<![0-9])2(?:[.,]0)?(?=\\s*[xX×хХ])"
        withString:value options:NSRegularExpressionSearch range:NSMakeRange(0,[text length])];
}
static void UTCheckRate(NSUInteger token,id engine, double last, CFTimeInterval previous, int sample) {
    if(!engine || token!=utGeneration || !(utActive || utLocked))return;
    if(utLocked && utLockedEngine!=engine)return;
    if(engine!=UTTargetEngine() || [CLDSafeKV(engine,@"playbackState") integerValue]!=1)return;
    CFTimeInterval now=CACurrentMediaTime();
    double t=[CLDSafeKV(engine,@"currentPlaybackTime") doubleValue];
    double measured=previous>0 && now>previous ? (t-last)/(now-previous) : 0;
    double target=UTRate();
    if(sample==2 || sample==5)CLDLog(@"UnityTok speed: target %.1fx, measured %.2fx, locked %d",target,measured,(int)utLocked);
    if(measured>.15 && measured<target-.38 && sample<6){
        id backend=CLDSafeKV(engine,@"player");
        if(sample>=2 && [backend isKindOfClass:NSClassFromString(@"TTVideoEnginePlayer")])
            UTWriteRate(backend,@"setPlaybackSpeed:",target);
        else UTApplyEngine(engine,target);
    }
    if(sample>=7)return;
    __weak id ref=engine;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        UTCheckRate(token,ref,t,now,sample+1);
    });
}
static void UTRefreshHold(NSUInteger token) {
    if((!UTHoldingSpeed() && !utLocked) || token!=utGeneration)return;
    __weak id first=UTTargetEngine();
    for(NSNumber *delay in @[@45,@220,@480,@850,@1400]){

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,delay.integerValue*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if(token!=utGeneration || !(UTHoldingSpeed()||utLocked))return;
            id engine=UTTargetEngine();
            if(first && engine!=first && engine!=utRateEngine)return;
            if(delay.integerValue==850 && !utLocked)UTCheckRate(token,engine,0,0,0);
            if(delay.integerValue<=480 && (!utLocked || utLockedEngine==engine) &&
               fabs([CLDSafeKV(engine,@"playbackSpeed") doubleValue]-UTRate())>.01)UTApplyEngine(engine,UTRate());
            for(UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes){
                if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState!=UISceneActivationStateForegroundActive)continue;
                UIWindow *w=scene.keyWindow;
                if(!w)continue;
                NSMutableArray *queue=[NSMutableArray arrayWithObject:w];
                for(NSUInteger i=0;i<queue.count && i<1600;i++){
                    UIView *v=queue[i];
                    if(v.hidden)continue;
                    if([v isKindOfClass:UILabel.class]){
                        UILabel *label=(UILabel *)v;
                        NSString *txt=label.text;
                        if(![txt containsString:@"2"] || txt.length>150)continue;
                        BOOL hint=[txt.localizedLowercaseString containsString:@"скорост"]||[txt.localizedLowercaseString containsString:@"lock speed"];
                        for(UIView *parent=v.superview;!hint&&parent;parent=parent.superview)
                            hint=[NSStringFromClass(parent.class) containsString:@"LongPressSpeed"];
                        if(hint){
                            NSString *updated=UTSpeedText(txt);
                            if(![updated isEqualToString:txt]){
                                label.adjustsFontSizeToFitWidth=YES;
                                if(label.attributedText.length)label.attributedText=UTSpeedText(label.attributedText);
                                else label.text=updated;
                            }
                        }
                    } else if(queue.count<1600) [queue addObjectsFromArray:v.subviews];
                }
            }
        });
    }
}
%hook TTKPortraitLongPressSpeedUpPlugin
- (void)startLongPressSpeedup { UTStartSpeed(self); %orig; }
- (void)endLongPressSpeedup { if(utOwner==self)UTEndSpeed(); %orig; }
%end
%hook TTKFeedInteractionLongPressSpeedUpGuideManagerV2
- (void)startFastPlayBack { UTStartSpeed(self); %orig; }
- (void)startFastPlayBack:(BOOL)flag { UTStartSpeed(self); %orig; }
- (void)stopFastPlayBack { if(utOwner==self)UTEndSpeed(); %orig; }
%end
%hook TTKFeedInteractionLongPressSpeedUpManager
- (void)startFastPlayBack { UTStartSpeed(self); %orig; }
- (void)startFastPlayBack:(BOOL)flag { UTStartSpeed(self); %orig; }
- (void)stopFastPlayBack { UTEndSpeed(); %orig; }
- (void)stopFastPlayBack:(BOOL)flag { UTEndSpeed(); %orig; }
- (void)stopFastPlayBack:(BOOL)flag expectedPlaybackRate:(double)rate { UTEndSpeed(); %orig; }
- (void)setLockState:(BOOL)locked {
    if(locked)UTLock();else if(utLocked)UTUnlock();
    %orig;
}
- (void)resetLockState { if(utLocked)UTUnlock(); %orig; }
- (void)updateWithModel:(id)model { if(utHoldModel && model!=utHoldModel && (utActive || utLocked)){UTUnlock();++utGeneration;}
    utHoldModel=model; %orig; }
%end

static void UTPress(id gesture,id owner) {
    if (![gesture isKindOfClass:UIGestureRecognizer.class]) return;
    UIGestureRecognizerState state=[(UIGestureRecognizer *)gesture state];
    if (state==UIGestureRecognizerStateBegan || (state==UIGestureRecognizerStateChanged && !UTHoldingSpeed())) UTStartSpeed(owner);
    else if(state>=UIGestureRecognizerStateEnded){
        NSUInteger token=utGeneration;
        dispatch_async(dispatch_get_main_queue(),^{if(token==utGeneration)UTEndSpeed();});
    }
}
%hook TTKFeedInteractionLongPressGestureManager
- (void)upSpeed:(id)gesture { UTPress(gesture,self); %orig; }
- (void)p_showLockSpeedToastWithMessage:(id)message icon:(id)icon {
    %orig(UTSpeedText(message),icon);
}
%end
%hook TTKFeedInteractionMainView
- (void)longPressSpeedAction:(id)gesture { UTPress(gesture,self); %orig; }
- (void)p_showLockSpeedToastWithMessage:(id)message icon:(id)icon {
    %orig(UTSpeedText(message),icon);
}
%end
%hook TTKMediaSpeedControlService
- (void)setKeepSpeedUpLocked:(BOOL)enabled {
    if(enabled)UTLock();else if(utLocked)UTUnlock();
    %orig;
}
%end

// Keep TikTok's own button dispatch and playback context. Extra speeds
// override the requested rate only for this synchronous button action.
#import "CLDTheme.h"
#import <objc/runtime.h>
static char utRowKey,utBaseKey;
static void UTLayoutSpeeds(UIView *cell) {
    if (!NSThread.isMainThread || !cell.window || CGRectIsEmpty(cell.bounds)) return;
    UIStackView *extra=objc_getAssociatedObject(cell,&utRowKey);
    UIView *base=CLDSafeKV(cell,@"buttonsView");
    if (![base isKindOfClass:UIView.class] || base==cell || ![base isDescendantOfView:cell])base=nil;
    if (![CLDSettings.shared boolForKey:@"speed.boost"] || cell.bounds.size.width<210) {
        extra.hidden=YES;
        NSNumber *original=objc_getAssociatedObject(base,&utBaseKey);
        if(original){base.hidden=original.boolValue;objc_setAssociatedObject(base,&utBaseKey,nil,OBJC_ASSOCIATION_ASSIGN);}
        return;
    }
    if (!extra) {
        extra=[UIStackView new];
        extra.axis=UILayoutConstraintAxisVertical;
        extra.distribution=UIStackViewDistributionFillEqually;
        extra.spacing=2;
        extra.clipsToBounds=YES;
        extra.layer.cornerRadius=9;
        __weak UIView *weak=cell;
        for(int line=0;line<2;line++){
            UIStackView *row=[UIStackView new];
            row.distribution=UIStackViewDistributionFillEqually;
            row.spacing=2;
            [extra addArrangedSubview:row];
            for(int j=1;j<=5;j++){
                double rate=(5*line+j)*.5;
                UIButton *option=[UIButton buttonWithType:UIButtonTypeCustom];
                option.titleLabel.font=[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
                option.titleLabel.adjustsFontSizeToFitWidth=YES;
                option.titleLabel.minimumScaleFactor=.65;
                option.layer.cornerRadius=7;
                [option setTitle:[NSString stringWithFormat:@"%g×",rate] forState:UIControlStateNormal];
                [option setTitleColor:CLDTheme.shared.textPrimary forState:UIControlStateNormal];
                [option setTitleColor:CLDTheme.shared.accentPillFg forState:UIControlStateSelected];
                [option addAction:[UIAction actionWithHandler:^(UIAction *action){
                    UIView *host=weak;
                    if(!host.window)return;
                    UTUnlock();++utGeneration;
                    NSArray *buttons=CLDSafeKV(host,@"speedButtons");
                    NSInteger index=MIN(3,(NSInteger)(rate*2)-1);
                    id engine=UTTargetEngine();
                    utPanelRate=rate;
                    @try {
                        if([buttons isKindOfClass:NSArray.class] && buttons.count==4 &&
                           [buttons[index] isKindOfClass:UIButton.class])
                            [buttons[index] sendActionsForControlEvents:UIControlEventTouchUpInside];
                        UTApplyEngine(engine,rate);
                    } @finally { utPanelRate=0; }
                    UIStackView *panel=objc_getAssociatedObject(host,&utRowKey);
                    for(UIStackView *r in panel.arrangedSubviews)for(UIButton *btn in r.arrangedSubviews){
                        btn.selected=btn==action.sender;
                        btn.backgroundColor=btn.selected?CLDTheme.shared.accentPillBg:UIColor.clearColor;
                    }
                }] forControlEvents:UIControlEventTouchUpInside];
                [row addArrangedSubview:option];
            }
        }
        [cell addSubview:extra];
        objc_setAssociatedObject(cell,&utRowKey,extra,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if(base && !objc_getAssociatedObject(base,&utBaseKey))
        objc_setAssociatedObject(base,&utBaseKey,@(base.hidden),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(base && base.bounds.size.width<cell.bounds.size.width*.85 && !base.hidden)base.hidden=YES;
    CGRect area=base?[base convertRect:base.bounds toView:cell]:CGRectZero;
    CGFloat width=cell.bounds.size.width;
    CGFloat left=CGRectGetMinX(area)>50?MIN(CGRectGetMinX(area),width*.43):width*.41;
    CGRect frame=CGRectIntegral(CGRectMake(left,1,width-left-2,cell.bounds.size.height-2));
    if(!CGRectEqualToRect(extra.frame,frame))extra.frame=frame;
    extra.backgroundColor=[CLDTheme.shared.surface colorWithAlphaComponent:1];
    extra.hidden=NO;
    if(cell.subviews.lastObject!=extra)[cell bringSubviewToFront:extra];
}
%hook TTKPlaybackSharePanelCellView
- (void)didMoveToWindow {
    %orig;
    __weak UIView *cell=(UIView *)self;
    if(cell.window)dispatch_async(dispatch_get_main_queue(),^{if(cell.window)UTLayoutSpeeds(cell);});
}
- (void)layoutSubviews {
    %orig;
    static __thread BOOL arranging;
    if (arranging || !NSThread.isMainThread || ![(id)self isKindOfClass:UIView.class]) return;
    arranging=YES;
    @try { UTLayoutSpeeds((UIView *)self); }
    @finally { arranging=NO; }
}
%end
BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){UTUnlock();}];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        if(![CLDSettings.shared boolForKey:@"speed.boost"])UTUnlock();
    }];
}
