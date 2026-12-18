#import "UTAudience.h"
#import "CLDSealToggle.h"
#import "CLDTheme.h"

static NSString *const UTEndpoint = @"https://unitytok-active-117-8dcb08c.nity-ok.workers.dev/v1/active";
static NSString *const UTConsent = @"ut.audience.participate";
static NSString *const UTLastPing = @"ut.audience.success";
static NSString *const UTDevice = @"ut.audience.random";
static NSURLSessionDataTask *request;
static __weak UILabel *counter;
static NSNumber *lastCount;
static BOOL offline;

static void UTDisplay(void) {
    if (!counter) return;
    if (lastCount) {
        NSString *number = [NSNumberFormatter localizedStringFromNumber:lastCount numberStyle:NSNumberFormatterDecimalStyle];
        counter.text = offline ? [number stringByAppendingString:@" · нет связи"] : number;
    } else counter.text = offline ? @"Нет связи" : @"Обновление…";
}

static void UTRefresh(BOOL viewing) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSTimeInterval age = NSDate.date.timeIntervalSince1970 - [d doubleForKey:UTLastPing];
    BOOL send = [d boolForKey:UTConsent] && (age > 43200 || age < 0);
    if ((!viewing && !send) || request) return;
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:UTEndpoint]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12];
    if (send) {
        NSString *token = [d stringForKey:UTDevice];
        if (!token.length) {
            token = NSUUID.UUID.UUIDString;
            [d setObject:token forKey:UTDevice];
        }
        r.HTTPMethod = @"POST";
        r.HTTPBody = [token dataUsingEncoding:NSUTF8StringEncoding];
        [r setValue:@"text/plain" forHTTPHeaderField:@"Content-Type"];
    }
    static NSURLSession *session;
    if (!session) {
        NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.HTTPCookieStorage = nil;
        cfg.URLCredentialStorage = nil;
        cfg.URLCache = nil;
        session = [NSURLSession sessionWithConfiguration:cfg];
    }
    request = [session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *err) {
        id payload = !err && data.length && data.length < 2048 && [(NSHTTPURLResponse *)response statusCode]==200
            ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        id value = [payload isKindOfClass:NSDictionary.class] ? payload[@"active"] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            request = nil;
            offline = ![value isKindOfClass:NSNumber.class] || [value integerValue] < 0;
            if (!offline) {
                lastCount = value;
                if (send) [d setDouble:NSDate.date.timeIntervalSince1970 forKey:UTLastPing];
            }
            UTDisplay();
            if (!send && [d boolForKey:UTConsent]) UTRefresh(NO);
        });
    }];
    [request resume];
}

void UTAudienceStart(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
        UTRefresh(counter.window != nil);
    }];
    dispatch_async(dispatch_get_main_queue(), ^{ UTRefresh(NO); });
}

@interface UTAudienceView : UIStackView
@property(nonatomic,strong) NSTimer *refresh;
@property(nonatomic,strong) UILabel *countLabel;
@end
@implementation UTAudienceView
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self.refresh invalidate];
    self.refresh = nil;
    if (!self.window) return;
    counter = self.countLabel;
    UTDisplay();
    UTRefresh(YES);
    __weak typeof(self) weakSelf = self;
    self.refresh = [NSTimer scheduledTimerWithTimeInterval:90 repeats:YES block:^(NSTimer *timer) {
        if (!weakSelf.window) { [timer invalidate]; return; }
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) UTRefresh(YES);
    }];
}
- (void)participate:(CLDSealToggle *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.on forKey:UTConsent];
    if (sender.on) UTRefresh(NO);
    else if ([request.originalRequest.HTTPMethod isEqualToString:@"POST"]) [request cancel];
}
@end

UIView *UTAudiencePanel(void) {
    CLDTheme *t = CLDTheme.shared;
    UTAudienceView *panel = [UTAudienceView new];
    panel.axis = UILayoutConstraintAxisVertical;
    panel.spacing = 8;
    panel.layoutMarginsRelativeArrangement = YES;
    panel.layoutMargins = UIEdgeInsetsMake(16, 18, 16, 18);
    panel.backgroundColor = t.surface;
    panel.layer.cornerRadius = UTCornerRadius(20);
    panel.layer.cornerCurve = kCACornerCurveContinuous;
    UILabel *title = [UILabel new];
    title.text = @"Активные установки · 30 дней";
    title.font = [t bodyFontOfSize:15 weight:UIFontWeightSemibold];
    title.textColor = t.textPrimary;
    title.numberOfLines = 0;

    panel.countLabel = [UILabel new];
    panel.countLabel.font = [UIFont monospacedDigitSystemFontOfSize:32 weight:UIFontWeightBold];
    panel.countLabel.textColor = t.accentBright;
    panel.countLabel.adjustsFontSizeToFitWidth = YES;
    panel.countLabel.textAlignment = NSTextAlignmentCenter;
    panel.countLabel.minimumScaleFactor = .6;
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[title,panel.countLabel]];
    top.alignment = UIStackViewAlignmentCenter;
    top.axis = UILayoutConstraintAxisVertical;
    title.textAlignment = NSTextAlignmentCenter;
    top.spacing = 4;
    UIView *line = [UIView new];
    line.backgroundColor = [t.accentBright colorWithAlphaComponent:.2];
    [line.heightAnchor constraintEqualToConstant:1].active=YES;
    [title setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    [panel addArrangedSubview:top];
    [panel addArrangedSubview:line];
    UILabel *label = [UILabel new];
    label.text = @"Участвовать в подсчёте";
    label.textColor = t.textPrimary;
    label.numberOfLines = 0;
    label.font = [t bodyFontOfSize:15 weight:UIFontWeightMedium];
    CLDSealToggle *toggle = [CLDSealToggle new];
    [toggle.widthAnchor constraintEqualToConstant:52].active = YES;
    [toggle.heightAnchor constraintEqualToConstant:44].active = YES;
    toggle.isAccessibilityElement = YES;
    toggle.accessibilityLabel = label.text;
    [toggle setOn:[NSUserDefaults.standardUserDefaults boolForKey:UTConsent] animated:NO];
    [toggle addTarget:panel action:@selector(participate:) forControlEvents:UIControlEventValueChanged];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[label,toggle]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8;
    [panel addArrangedSubview:row];
    UILabel *info = [UILabel new];
    info.numberOfLines = 0;
    info.font = [t bodyFontOfSize:12 weight:UIFontWeightRegular];
    info.textColor = t.textMuted;
    info.text = @"Только установки участников. Хеш случайного кода и время активности хранятся 30 дней. Без данных TikTok.";
    [panel addArrangedSubview:info];
    return panel;
}
