// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import "CLDDownloadHUD.h"
#import "CLDMorphLoader.h"
#import "CLDSettings.h"
#import "CLDLoc.h"

@implementation CLDDownloadHUD {
    UIWindow *_window;
    UIView *_card;
    UILabel *_title, *_subtitle;
    UIProgressView *_progress;
    UIView *_indicator;
    UIStackView *_row;
    BOOL _done;
}

+ (instancetype)showInKeyWindow {
    CLDDownloadHUD *hud = [CLDDownloadHUD new];
    [hud build];
    return hud;
}

- (void)build {
    UIWindowScene *scene = nil;
    for (UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
        if ([candidate isKindOfClass:UIWindowScene.class] && candidate.activationState == UISceneActivationStateForegroundActive) {
            scene = (UIWindowScene *)candidate;
            break;
        }
    }
    if (!scene) return;
    CGFloat top = 20;
    for (UIWindow *window in scene.windows) if (window.isKeyWindow) top = MAX(top, window.safeAreaInsets.top);
    _window = [[UIWindow alloc] initWithWindowScene:scene];
    _window.windowLevel = UIWindowLevelAlert + 5;
    _window.userInteractionEnabled = NO;
    _window.rootViewController = [UIViewController new];
    UIView *root = _window.rootViewController.view;
    CGFloat width = MIN(286, CGRectGetWidth(scene.coordinateSpace.bounds) - 40);
    _card = [[UIView alloc] initWithFrame:CGRectMake((CGRectGetWidth(scene.coordinateSpace.bounds) - width) / 2, top + 8, width, 64)];
    _card.backgroundColor = [UIColor colorWithWhite:0.11 alpha:0.97];
    _card.layer.cornerRadius = 19;
    _card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _card.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    [root addSubview:_card];

    _title = [UILabel new];
    _title.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _title.text = CLDL(@"Загрузка");
    _title.textColor = UIColor.whiteColor;
    _subtitle = [UILabel new];
    _subtitle.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
    _subtitle.textColor = [UIColor colorWithWhite:1 alpha:0.65];
    _subtitle.hidden = YES;
    _progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _progress.progressTintColor = [UIColor colorWithWhite:1 alpha:0.9];
    _progress.trackTintColor = [UIColor colorWithWhite:1 alpha:0.16];
    _progress.hidden = YES;
    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[_title, _subtitle, _progress]];
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = 4;
    if ([CLDSettings.shared boolForKey:@"loader.unitytok"]) {
        CLDMorphLoader *loader = [CLDMorphLoader new];
        loader.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        [loader startAnimating];
        _indicator = loader;
    } else {
        UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        [spinner startAnimating];
        _indicator = spinner;
    }
    [_indicator.widthAnchor constraintEqualToConstant:34].active = YES;
    [_indicator.heightAnchor constraintEqualToConstant:34].active = YES;
    _row = [[UIStackView alloc] initWithArrangedSubviews:@[_indicator, labels]];
    _row.spacing = 10;
    _row.alignment = UIStackViewAlignmentCenter;
    _row.translatesAutoresizingMaskIntoConstraints = NO;
    [_card addSubview:_row];
    [NSLayoutConstraint activateConstraints:@[
        [_row.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:12],
        [_row.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-16],
        [_row.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
    ]];
    _window.hidden = NO;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 240 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        CLDDownloadHUD *hud = weakSelf;
        if (!hud) return;
        hud->_window.hidden = YES;
        hud->_window = nil;
    });
}

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle {
    _title.text = title;
    _subtitle.text = subtitle;
    _subtitle.hidden = !subtitle.length;
}

- (void)setProgress:(double)fraction {
    if (_done || !isfinite(fraction)) return;
    _progress.hidden = NO;
    [_progress setProgress:MAX(0, MIN(1, fraction)) animated:YES];
}

- (void)finishWithTitle:(NSString *)title subtitle:(NSString *)subtitle {
    [self finish:title subtitle:subtitle symbol:@"checkmark.circle"];
}

- (void)failWithTitle:(NSString *)title {
    [self finish:title subtitle:nil symbol:@"exclamationmark.circle"];
}

- (void)finish:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol {
    if (_done) return;
    _done = YES;
    [self setTitle:title subtitle:subtitle];
    _progress.hidden = YES;
    if ([_indicator isKindOfClass:CLDMorphLoader.class]) [(CLDMorphLoader *)_indicator stopAnimating];
    [_row removeArrangedSubview:_indicator];
    [_indicator removeFromSuperview];
    UIImageView *status = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    status.tintColor = UIColor.whiteColor;
    status.contentMode = UIViewContentModeScaleAspectFit;
    [status.widthAnchor constraintEqualToConstant:30].active = YES;
    [status.heightAnchor constraintEqualToConstant:30].active = YES;
    [_row insertArrangedSubview:status atIndex:0];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.2 animations:^{ self->_card.alpha = 0; } completion:^(__unused BOOL complete) {
            self->_window.hidden = YES;
            self->_window = nil;
        }];
    });
}
@end
