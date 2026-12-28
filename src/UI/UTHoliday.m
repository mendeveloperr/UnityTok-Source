#import <UIKit/UIKit.h>
#import "CLDTheme.h"
#import "CLDSettings.h"
#import "CLDStreak.h"
#import "UTAccount.h"
#import "CLDVersion.h"
#import "CLDSettingsViewController.h"
#import "CLDLoc.h"

@interface CLDSettingsViewController (UTNews)
@property(nonatomic,copy) NSString *page;
@end

static void UTBulb(CALayer *tree, CGPoint p, CGFloat size, BOOL lit, NSInteger index) {
    CALayer *light = [CALayer layer];
    light.bounds = CGRectMake(0,0,size,size);
    light.position = p;
    light.cornerRadius = size/2;
    UIColor *ink = lit ? [CLDTheme colorFromHex:(uint32_t[]){0xFFD16D,0xFF766B,0x95FFD6,0xFAEEC8}[index%4]] : UIColor.systemGrayColor;
    if(CLDTheme.shared.design==CLDDesignExpressive)
        ink=lit?CLDTheme.shared.accentBright:[CLDTheme.shared.textMuted colorWithAlphaComponent:.45];
    light.backgroundColor = ink.CGColor;
    [tree addSublayer:light];
    if (!lit) return;
    light.shadowColor = ink.CGColor;
    light.shadowRadius = size;
    light.shadowOffset = CGSizeZero;
    light.shadowOpacity = .95;
    if (UIAccessibilityIsReduceMotionEnabled() || CLDPerfMode()) return;
    CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"opacity"];
    pulse.fromValue = @0.48;
    pulse.toValue = @1;
    pulse.duration = .85 + (index%3)*.17;
    pulse.autoreverses = YES;
    pulse.repeatCount = HUGE_VALF;
    [light addAnimation:pulse forKey:@"spark"];
}

void UTDecorateTree(CALayer *tree, NSArray *entries, BOOL enabled) {
    for (CALayer *layer in [tree.sublayers copy]) if ([layer.name isEqual:@"ut.lights"]) [layer removeFromSuperlayer];
    if (!enabled) return;
    NSMutableArray *bulbs = [NSMutableArray array];
    for (CLDStreakContactEntry *entry in entries) {
        if (entry.isExcluded || entry.days <= 0 || entry.status == CLDStreakDialogStatusExpired || entry.status == CLDStreakDialogStatusNotSelected) continue;
        [bulbs addObject:@(!entry.isGrey && (entry.status == CLDStreakDialogStatusActiveToday || entry.status == CLDStreakDialogStatusConfirmedExtended))];
    }
    if (!bulbs.count) return;
    CALayer *wire = [CALayer layer];
    wire.name = @"ut.lights";
    wire.frame = tree.bounds;
    [tree addSublayer:wire];
    CGFloat w = tree.bounds.size.width;
    NSInteger n = bulbs.count;
    NSInteger rows = MAX(1,ceil(sqrt(n/1.5)));
    NSInteger i = 0;
    for (NSInteger row=0; row<rows && i<n; row++) {
        NSInteger count = MIN(n-i,MAX(1,round((n-i)*(row+1.0)/((rows-row)*(rows+row+1)*.5))));
        CGFloat f = (row+1.0)/rows;
        for (NSInteger j=0;j<count;j++,i++) {
            CGFloat u = count==1 ? 0 : 2.0*j/(count-1)-1;
            UTBulb(wire,CGPointMake(w*(.5+u*(.10+.23*f)),w*(.18+.62*f-.05*u*u)),MAX(1,MIN(5,w*.38/sqrt(n))),[bulbs[i] boolValue],i);
        }
    }
}

void UTSnowLike(UIView *view, CGPoint loc) {
    if(CLDPerfMode() || !view)return;
    if(view.window){loc=[view convertPoint:loc toView:view.window];view=view.window;}
    static CFTimeInterval previous;
    CFTimeInterval now=CACurrentMediaTime();
    if(now-previous<.18)return;
    previous=now;
    UIImage *snow = [[UIImage systemImageNamed:@"snowflake"] imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    for (int i=0;i<12;i++) {
        CGFloat angle = i*M_PI/6, r = 62 + arc4random_uniform(48);
        UIImageView *flake = [[UIImageView alloc] initWithImage:snow];
        flake.bounds = CGRectMake(0,0,13+i%4*2,13+i%4*2);
        flake.center = loc;
        flake.layer.shadowOpacity = .35;
        flake.layer.shadowRadius = 2;
        [view addSubview:flake];
        [UIView animateWithDuration:.66+i%3*.1 delay:0 options:UIViewAnimationOptionCurveEaseOut|UIViewAnimationOptionAllowUserInteraction animations:^{
            flake.center = CGPointMake(loc.x+r*cos(angle),loc.y+r*sin(angle));
            flake.transform = CGAffineTransformMakeRotation(2.7);
            flake.alpha = 0;
        } completion:^(__unused BOOL done){ [flake removeFromSuperview]; }];
    }
}

@interface UTHolidayCard : UIViewController
@property(nonatomic) BOOL surprise;
@end
@implementation UTHolidayCard
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0 alpha:.64];
    UIView *card = [UIView new];
    CLDTheme *theme = CLDTheme.shared;
    card.backgroundColor = theme.surface;
    card.layer.cornerRadius = theme.design == CLDDesignNothing ? 18 : 34;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:card];
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    UIImageView *tree = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(self.surprise ? @"tree.fill" : @"shippingbox.fill") withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:90]]];
    if (!tree.image) tree.image = [UIImage systemImageNamed:@"snowflake"];
    tree.tintColor = theme.accentBright;
    tree.contentMode = UIViewContentModeScaleAspectFit;
    [tree.heightAnchor constraintEqualToConstant:94].active = YES;
    [stack addArrangedSubview:tree];

    NSArray *lines = @[[@"UnityTok " stringByAppendingString:CLDVersionString()],
        self.surprise ? @"С Новым годом!" : @"Добро пожаловать!",
        self.surprise ? @"Пусть за каждым огоньком будет человек, которому хочется написать и без напоминания." : @"Обновление установлено. Посмотри, что изменилось в этой версии UnityTok."];
    for (int i=0;i<3;i++) {
        UILabel *label = [UILabel new];
        label.text = lines[i];
        label.textAlignment = NSTextAlignmentCenter;
        label.numberOfLines = 0;
        label.font = [UIFont systemFontOfSize:i==1?24:15 weight:i==1?UIFontWeightBold:UIFontWeightMedium];
        label.textColor = i==0 ? theme.accentBright : theme.textPrimary;
        [stack addArrangedSubview:label];
    }
    for (NSInteger i=self.surprise?1:0;i<2;i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = i;
        b.layer.cornerRadius = 22;
        BOOL primary = self.surprise || !i;
        b.backgroundColor = primary ? theme.accentPillBg : theme.surface2;
        [b setTitle:i ? (self.surprise ? @"Спасибо!" : @"Позже") : @"Что нового" forState:UIControlStateNormal];
        [b setTitleColor:primary ? theme.accentPillFg : theme.textPrimary forState:UIControlStateNormal];
        [b.heightAnchor constraintEqualToConstant:44].active = YES;
        [b addTarget:self action:@selector(close:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:b];
    }
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [card.widthAnchor constraintEqualToConstant:MIN(342,self.view.bounds.size.width-32)],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:22],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-22],
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:24],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-22]
    ]];
    [self.view layoutIfNeeded];
    if (self.surprise) for (int i=0;i<9;i++) {
        int row=i/3;
        UTBulb(tree.layer,CGPointMake(CGRectGetMidX(tree.bounds)+(i%3-1)*(12+row*6),26+row*20+(i%3==1?5:0)),5,YES,i);
    }
}
- (void)close:(UIButton *)button {
    UIViewController *parent = self.presentingViewController;
    [self dismissViewControllerAnimated:YES completion:^{
        if (button.tag || parent.presentedViewController) return;
        CLDSettingsViewController *vc = [CLDSettingsViewController new];
        vc.page = CLDL(@"Что нового");
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        nav.modalPresentationStyle = UIModalPresentationFullScreen;
        [parent presentViewController:nav animated:YES completion:nil];
    }];
}
@end

static NSString *UTWelcomeKey(void) {
    return [@"ut.welcome." stringByAppendingString:CLDVersionString()];
}
void UTShowHoliday(UIViewController *host, BOOL surprise, BOOL preview) {
    if (!host.view.window || host.presentedViewController || host.isBeingDismissed) return;
    UTHolidayCard *card = [UTHolidayCard new];
    card.surprise = surprise;
    card.modalPresentationStyle = UIModalPresentationOverFullScreen;
    card.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [host presentViewController:card animated:YES completion:^{
        if (!preview) [NSUserDefaults.standardUserDefaults setBool:YES forKey:surprise ? @"ut.midnight.2027" : UTWelcomeKey()];
    }];
}

static void UTCheckHoliday(void) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    NSCalendar *cal = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    NSDateComponents *c = [cal components:NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitYear fromDate:NSDate.date];
    BOOL event = (c.year==2026 && c.month==12 && c.day==31) || (c.year==2027 && c.month==1 && c.day==1);
    NSUserDefaults *db = NSUserDefaults.standardUserDefaults;
    BOOL surprise = event && ![db boolForKey:@"ut.midnight.2027"];
    if (!surprise && [db boolForKey:UTWelcomeKey()]) return;
    if (!surprise) {
        NSString *uid=UTAccount.shared.currentUID;
        if(!uid.length || [uid isEqualToString:@"local_account"])return;
    }
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState!=UISceneActivationStateForegroundActive) continue;
        UIWindow *w = ((UIWindowScene *)scene).keyWindow;
        if (!w || w.windowLevel != UIWindowLevelNormal || w.bounds.size.height<480) continue;
        UTShowHoliday(w.rootViewController,surprise,NO);
        return;
    }
}
void UTInstallHoliday(void) {
    void (^check)(NSNotification *) = ^(__unused NSNotification *note) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3*NSEC_PER_SEC),dispatch_get_main_queue(),^{ UTCheckHoliday(); });
    };
    for (NSString *name in @[UIApplicationDidBecomeActiveNotification,NSCalendarDayChangedNotification,UIWindowDidBecomeKeyNotification])
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:check];
    check(nil);
}

// Nothing OS streak widget. A lit LED is one confirmed conversation.
// A horizontal strip keeps every contact visible even on large accounts.
@interface UTNothingGarland : UIView
@property(nonatomic,strong) UIScrollView *strip;
@property(nonatomic,strong) UILabel *count,*caption;
@property(nonatomic,strong) UIView *matrix;
@end
@implementation UTNothingGarland
- (instancetype)initWithFrame:(CGRect)frame {
    if((self=[super initWithFrame:frame])){
        CLDTheme *t=CLDTheme.shared;
        self.layer.cornerRadius=19;self.clipsToBounds=YES;
        self.backgroundColor=t.surface;self.layer.borderWidth=.75;
        self.layer.borderColor=[t.textPrimary colorWithAlphaComponent:.15].CGColor;
        _caption=[UILabel new];_caption.font=[UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
        _caption.text=@"ОГОНЬКИ";_caption.textColor=t.textMuted;
        _count=[UILabel new];_count.font=[UIFont monospacedDigitSystemFontOfSize:26 weight:UIFontWeightSemibold];
        _count.textColor=t.textPrimary;_count.adjustsFontSizeToFitWidth=YES;_count.minimumScaleFactor=.52;
        _strip=[UIScrollView new];_strip.showsHorizontalScrollIndicator=NO;
        _matrix=[UIView new];[_strip addSubview:_matrix];
        [self addSubview:_caption];[self addSubview:_count];[self addSubview:_strip];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat split=MIN(136,self.bounds.size.width*.43);
    _caption.frame=CGRectMake(16,23,split-18,18);
    _count.frame=CGRectMake(16,43,split-22,39);
    _strip.frame=CGRectMake(split,12,MAX(0,self.bounds.size.width-split-14),84);
    _matrix.center=CGPointMake(MAX(_strip.bounds.size.width,_matrix.bounds.size.width)*.5,42);
    _strip.contentSize=_matrix.bounds.size;
}
- (void)updateEntries:(NSArray *)entries {
    CLDTheme *t=CLDTheme.shared;
    NSMutableArray *lights=[NSMutableArray array];
    NSUInteger lit=0;
    for(CLDStreakContactEntry *entry in entries){
        if(entry.isExcluded || entry.days<=0 || entry.status==CLDStreakDialogStatusExpired || entry.status==CLDStreakDialogStatusNotSelected)continue;
        BOOL active=!entry.isGrey && (entry.status==CLDStreakDialogStatusActiveToday || entry.status==CLDStreakDialogStatusConfirmedExtended);
        [lights addObject:@(active)];if(active)lit++;
    }
    _count.text=lights.count?[NSString stringWithFormat:@"%lu / %lu",(unsigned long)lit,(unsigned long)lights.count]:@"—";
    self.isAccessibilityElement=YES;
    self.accessibilityLabel=lights.count?[NSString stringWithFormat:@"Горит %lu из %lu огоньков",(unsigned long)lit,(unsigned long)lights.count]:@"Нет данных об огоньках";
    for(CALayer *layer in [_matrix.layer.sublayers copy])[layer removeFromSuperlayer];
    NSUInteger rows=lights.count>36?6:lights.count>14?4:lights.count>5?2:1;
    CGFloat pitch=MIN(24,78.0/rows);
    NSUInteger n=lights.count?:5;
    _matrix.bounds=CGRectMake(0,0,ceil((CGFloat)n/rows)*pitch,84);
    UIBezierPath *on=[UIBezierPath bezierPath],*off=[UIBezierPath bezierPath];
    for(NSUInteger i=0;i<n;i++){
        BOOL active=lights.count && [lights[i] boolValue];
        CGFloat radius=pitch*.32;
        CGFloat x=(i/rows+.5)*pitch,y=42+((i%rows+.5)-rows*.5)*pitch;
        if(rows==1)y+=5*sin(i*M_PI_2);
        [(active?on:off) appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x-radius,y-radius,2*radius,2*radius)]];
    }
    for(UIBezierPath *path in @[off,on]){
        CAShapeLayer *led=[CAShapeLayer layer];led.path=path.CGPath;
        led.fillColor=path==on?t.nothingRed.CGColor:[t.textPrimary colorWithAlphaComponent:.17].CGColor;
        [_matrix.layer addSublayer:led];
        if(path==on && lit && !CLDPerfMode() && !UIAccessibilityIsReduceMotionEnabled()){
            CABasicAnimation *pulse=[CABasicAnimation animationWithKeyPath:@"opacity"];
            pulse.fromValue=@1;pulse.toValue=@.68;pulse.autoreverses=YES;pulse.duration=1.5;pulse.repeatCount=HUGE_VALF;
            [led addAnimation:pulse forKey:@"ut.led"];
        }
    }
    [self setNeedsLayout];
}
@end

UIView *UTGarlandPanel(void) {
    if(CLDTheme.shared.design==CLDDesignNothing){
        UTNothingGarland *grid=[UTNothingGarland new];
        [grid updateEntries:CLDStreak.shared.currentEntries];
        __weak UTNothingGarland *weakGrid=grid;
        [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(NSArray *items,BOOL ok){
            if(ok)dispatch_async(dispatch_get_main_queue(),^{[weakGrid updateEntries:items];});
        }];
        return grid;
    }
    UIView *panel = [UIView new];
    panel.backgroundColor = CLDTheme.shared.surface;
    CLDTheme *theme=CLDTheme.shared;
    BOOL mono=theme.design==CLDDesignNothing;
    panel.layer.cornerRadius=theme.design==CLDDesignExpressive?9:mono?14:24;
    panel.layer.cornerCurve=kCACornerCurveContinuous;
    panel.layer.borderColor=[theme.accentBright colorWithAlphaComponent:mono?.65:.22].CGColor;
    panel.layer.borderWidth=mono?1:.5;
    panel.backgroundColor=theme.winter?theme.surface2:theme.surface;
    UIImageView *tree = [[UIImageView alloc] initWithFrame:CGRectMake(12,9,90,90)];
    tree.image = [UIImage systemImageNamed:@"tree.fill"] ?: [UIImage systemImageNamed:@"snowflake"];
    tree.tintColor = theme.winter?[CLDTheme colorFromHex:0x449D70]:theme.accentBright;
    tree.contentMode = UIViewContentModeScaleAspectFit;
    [panel addSubview:tree];
    UILabel *label = [UILabel new];
    label.textColor = CLDTheme.shared.textPrimary;
    label.numberOfLines = 3;
    label.font = [CLDTheme.shared bodyFontOfSize:15 weight:UIFontWeightMedium];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:114],
        [label.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-12],
        [label.centerYAnchor constraintEqualToAnchor:panel.centerYAnchor]
    ]];
    BOOL expressive=theme.design==CLDDesignExpressive;
    UIProgressView *meter=nil;
    if(expressive){
        panel.layer.cornerRadius=30;panel.layer.borderWidth=0;
        panel.backgroundColor=theme.surface2;
        UIView *disk=[[UIView alloc]initWithFrame:CGRectMake(12,10,88,88)];
        disk.backgroundColor=[theme.accentBright colorWithAlphaComponent:.13];disk.layer.cornerRadius=44;
        [panel insertSubview:disk belowSubview:tree];
        tree.frame=CGRectMake(19,17,74,74);
        tree.tintColor=[theme.accentBright colorWithAlphaComponent:.48];
        label.font=[theme displayFontOfSize:16 weight:UIFontWeightBold];
        label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.78;
        label.transform=CGAffineTransformMakeTranslation(0,-8);
        meter=[[UIProgressView alloc]initWithProgressViewStyle:UIProgressViewStyleDefault];
        meter.trackTintColor=[theme.accentBright colorWithAlphaComponent:.16];
        meter.progressTintColor=theme.accentBright;
        meter.translatesAutoresizingMaskIntoConstraints=NO;[panel addSubview:meter];
        meter.transform=CGAffineTransformMakeScale(1,2.4);
        [NSLayoutConstraint activateConstraints:@[[meter.leadingAnchor constraintEqualToAnchor:label.leadingAnchor],
            [meter.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-20],
            [meter.bottomAnchor constraintEqualToAnchor:panel.bottomAnchor constant:-22]]];
    }
    void (^render)(NSArray *) = ^(NSArray *entries) {
        UTDecorateTree(tree.layer,entries,YES);
        NSInteger total = 0, lit = 0;
        for (CLDStreakContactEntry *entry in entries) {
            if (entry.isExcluded || entry.days <= 0 || entry.status == CLDStreakDialogStatusExpired || entry.status == CLDStreakDialogStatusNotSelected) continue;
            total++;
            if (!entry.isGrey && (entry.status == CLDStreakDialogStatusActiveToday || entry.status == CLDStreakDialogStatusConfirmedExtended)) lit++;
        }
        meter.progress=total?(float)lit/total:0;
        label.text = total ? [NSString stringWithFormat:@"Гирлянда огоньков\nГорит %ld из %ld",(long)lit,(long)total] : @"Гирлянда огоньков\nНет данных об огоньках";
    };
    render(CLDStreak.shared.currentEntries);
    [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(NSArray *items, BOOL ok) {
        if (ok) dispatch_async(dispatch_get_main_queue(), ^{ render(items); });
    }];
    return panel;
}
