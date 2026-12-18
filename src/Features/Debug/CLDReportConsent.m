// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.54 (owner: «при первом входе в скайток добавь такое же окно, которое спрашивает, можно ли отправлять сведения о
// крашах»; photo 1 of «апдейт 3»): once, a sheet from the bottom asks whether crash and freeze reports may go to the
// developer. The answers open after a short countdown (a filling bar), so the question is read before it is closed.
// Until it is answered nothing is sent (CLDAutoReportsOn). The choice lives in «Диагностика» → «Отчёты о сбоях».
#import <UIKit/UIKit.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDLoc.h"

BOOL CLDModDisabled(void);

@interface CLDReportConsentView : UIView
@end

@implementation CLDReportConsentView {
    UIView *_dim, *_sheet, *_track, *_fill;
    UILabel *_wait;
    UIStackView *_buttons;
    NSTimer *_timer;
    NSInteger _left;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    CLDTheme *t = CLDTheme.shared;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _dim = [[UIView alloc] initWithFrame:self.bounds];
    _dim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    [self addSubview:_dim];

    _sheet = [UIView new];
    _sheet.backgroundColor = t.surface;
    _sheet.layer.cornerRadius = 28;
    _sheet.layer.cornerCurve = kCACornerCurveContinuous;
    _sheet.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    [self addSubview:_sheet];

    UIView *grip = [UIView new];
    grip.backgroundColor = [t.textMuted colorWithAlphaComponent:0.4];
    grip.layer.cornerRadius = 2;
    grip.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *disc = [UIView new];
    disc.backgroundColor = t.accentPillBg;
    disc.layer.cornerRadius = 48;
    disc.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"cld_logo"]];
    icon.contentMode = UIViewContentModeScaleAspectFill;
    icon.layer.cornerRadius = 14;
    icon.layer.cornerCurve = kCACornerCurveContinuous;
    icon.clipsToBounds = YES;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [disc addSubview:icon];

    UILabel *title = [self label:CLDL(@"Помочь исправлять сбои?") font:[t displayFontOfSize:26 weight:UIFontWeightRegular] color:t.textPrimary];
    UILabel *body = [self label:CLDL(@"Если UnityTok вылетит или зависнет, он отправит разработчику технический след: версии мода, TikTok и iOS, модель телефона и список вызовов. Без сообщений, аккаунта и личных данных.")
                           font:[t bodyFontOfSize:16 weight:UIFontWeightRegular] color:t.textPrimary];
    UILabel *note = [self label:CLDL(@"Выбор можно изменить в настройках мода: «Диагностика» → «Отчёты о сбоях».")
                           font:[t bodyFontOfSize:14 weight:UIFontWeightRegular] color:t.textMuted];

    _track = [UIView new];
    _track.backgroundColor = [t.accentBright colorWithAlphaComponent:0.18];
    _track.layer.cornerRadius = 3;
    _track.translatesAutoresizingMaskIntoConstraints = NO;
    _fill = [UIView new];
    _fill.backgroundColor = t.accentBright;
    _fill.layer.cornerRadius = 3;
    [_track addSubview:_fill];
    _wait = [self label:@"" font:[t bodyFontOfSize:15 weight:UIFontWeightRegular] color:t.textMuted];

    UIButton *yes = [self button:CLDL(@"Отправлять") filled:YES action:@selector(allow)];
    UIButton *no = [self button:CLDL(@"Не отправлять") filled:NO action:@selector(deny)];
    _buttons = [[UIStackView alloc] initWithArrangedSubviews:@[yes, no]];
    _buttons.axis = UILayoutConstraintAxisVertical;
    _buttons.spacing = 8;
    _buttons.alpha = 0;
    _buttons.userInteractionEnabled = NO;
    _buttons.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[grip, disc, title, body, note]];
    col.axis = UILayoutConstraintAxisVertical;
    col.alignment = UIStackViewAlignmentCenter;
    col.spacing = 14;
    [col setCustomSpacing:28 afterView:grip];
    [col setCustomSpacing:24 afterView:disc];
    [col setCustomSpacing:10 afterView:title];
    [col setCustomSpacing:18 afterView:body];
    col.translatesAutoresizingMaskIntoConstraints = NO;
    [_sheet addSubview:col];
    [_sheet addSubview:_track];
    [_sheet addSubview:_wait];
    [_sheet addSubview:_buttons];

    UILayoutGuide *safe = _sheet.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [grip.widthAnchor constraintEqualToConstant:36], [grip.heightAnchor constraintEqualToConstant:4],
        [disc.widthAnchor constraintEqualToConstant:96], [disc.heightAnchor constraintEqualToConstant:96],
        [icon.widthAnchor constraintEqualToConstant:56], [icon.heightAnchor constraintEqualToConstant:56],
        [icon.centerXAnchor constraintEqualToAnchor:disc.centerXAnchor], [icon.centerYAnchor constraintEqualToAnchor:disc.centerYAnchor],
        [title.widthAnchor constraintEqualToAnchor:col.widthAnchor], [body.widthAnchor constraintEqualToAnchor:col.widthAnchor],
        [note.widthAnchor constraintEqualToAnchor:col.widthAnchor],
        [col.topAnchor constraintEqualToAnchor:_sheet.topAnchor constant:12],
        [col.leadingAnchor constraintEqualToAnchor:_sheet.leadingAnchor constant:24],
        [col.trailingAnchor constraintEqualToAnchor:_sheet.trailingAnchor constant:-24],
        [_track.topAnchor constraintEqualToAnchor:col.bottomAnchor constant:28],
        [_track.centerXAnchor constraintEqualToAnchor:_sheet.centerXAnchor],
        [_track.widthAnchor constraintEqualToConstant:160], [_track.heightAnchor constraintEqualToConstant:6],
        [_wait.topAnchor constraintEqualToAnchor:_track.bottomAnchor constant:14],
        [_wait.leadingAnchor constraintEqualToAnchor:col.leadingAnchor], [_wait.trailingAnchor constraintEqualToAnchor:col.trailingAnchor],
        [_buttons.topAnchor constraintEqualToAnchor:col.bottomAnchor constant:24],
        [_buttons.leadingAnchor constraintEqualToAnchor:col.leadingAnchor], [_buttons.trailingAnchor constraintEqualToAnchor:col.trailingAnchor],
        [_buttons.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-16],
    ]];
    _left = 3;
    [self tick];
    return self;
}

- (UILabel *)label:(NSString *)text font:(UIFont *)font color:(UIColor *)color {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = font;
    l.textColor = color;
    l.numberOfLines = 0;
    l.textAlignment = NSTextAlignmentCenter;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

- (UIButton *)button:(NSString *)title filled:(BOOL)filled action:(SEL)sel {
    CLDTheme *t = CLDTheme.shared;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [t bodyFontOfSize:16 weight:UIFontWeightSemibold];
    [b setTitleColor:filled ? t.controlOnFg : t.accentPillFg forState:UIControlStateNormal];
    b.backgroundColor = filled ? t.controlOn : t.accentPillBg;
    b.layer.cornerRadius = 26;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    [b.heightAnchor constraintEqualToConstant:52].active = YES;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = MIN(self.bounds.size.width, 520);
    CGSize fit = [_sheet systemLayoutSizeFittingSize:CGSizeMake(w, UILayoutFittingCompressedSize.height)
                       withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGFloat h = MIN(fit.height, self.bounds.size.height - 40);
    CGRect f = CGRectMake((self.bounds.size.width - w) / 2, self.bounds.size.height - h, w, h);
    if (!CGRectEqualToRect(_sheet.frame, f)) _sheet.frame = f;
}

- (void)tick {
    if (_left <= 0) {
        [_timer invalidate];
        _timer = nil;
        [UIView animateWithDuration:0.25 animations:^{
            self->_track.alpha = 0;
            self->_wait.alpha = 0;
            self->_buttons.alpha = 1;
        }];
        _buttons.userInteractionEnabled = YES;
        return;
    }
    _wait.text = [NSString stringWithFormat:CLDL(@"Ответить можно через %ld с"), (long)_left];
    _left--;
    if (!_timer) {
        _timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self layoutIfNeeded];
            self->_fill.frame = CGRectMake(0, 0, 0, 6);
            [UIView animateWithDuration:3 delay:0 options:UIViewAnimationOptionCurveLinear animations:^{
                self->_fill.frame = CGRectMake(0, 0, 160, 6);
            } completion:nil];
        });
    }
}

- (void)answer:(BOOL)on {
    [CLDSettings.shared setObject:@(on) forKey:@"privacy.autoReports"];
    [CLDSettings.shared setBool:YES forKey:@"reports.asked"];
    [UIView animateWithDuration:0.25 animations:^{
        self->_dim.alpha = 0;
        self->_sheet.transform = CGAffineTransformMakeTranslation(0, self->_sheet.bounds.size.height);
    } completion:^(__unused BOOL f) { [self removeFromSuperview]; }];
}
- (void)allow { [self answer:YES]; }
- (void)deny { [self answer:NO]; }

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) return;
    [self layoutIfNeeded];
    _dim.alpha = 0;
    _sheet.transform = CGAffineTransformMakeTranslation(0, _sheet.bounds.size.height);
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{
        self->_dim.alpha = 1;
        self->_sheet.transform = CGAffineTransformIdentity;
    } completion:nil];
}
@end

static void CLDMaybeAskReports(int tries) {
    if ([CLDSettings.shared boolForKey:@"reports.asked"] || tries > 20) return;
    UIWindow *w = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class]) for (UIWindow *x in ((UIWindowScene *)s).windows) if (x.isKeyWindow) w = x;
    UIViewController *top = w.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!w || UIApplication.sharedApplication.applicationState != UIApplicationStateActive || top.isBeingPresented || top.isBeingDismissed) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDMaybeAskReports(tries + 1); });
        return;
    }
    for (UIView *v in w.subviews) if ([v isKindOfClass:CLDReportConsentView.class]) return;
    CLDReportConsentView *v = [[CLDReportConsentView alloc] initWithFrame:w.bounds];
    [w addSubview:v];
}

__attribute__((constructor)) static void CLDReportConsentInit(void) {
    if (![NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokServiceURL"]) return;
    if (CLDModDisabled()) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDMaybeAskReports(0); });
}
