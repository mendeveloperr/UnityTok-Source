#import "UTSwitchArt.h"
#import "UTNothingGlyph.h"
// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// 2.1.22 (owner: «переделай окошки при нажатии на бейдж на такие же, как в маргиТ»; «бейджи одного цвета, а при нажатии
// окошко другого цвета»): the reference's dialog, drawn here. A card in the middle of the screen (up to 320 pt, 86 % of
// the width), the page's own surface, corners of 28, 24 pt inside; the title large at the start, the words under it
// muted, the picture big (96 pt) in its own colours, and one full-width button in the accent at the bottom. The screen
// dims to 60 %; a tap outside closes it. The card is neutral: only the picture carries the badge's colour, so the two
// never disagree.
#import "CLDInfoCard.h"
#import "CLDTheme.h"
#import "CLDLoc.h"

@interface CLDInfoCardView : UIView
@end
@implementation CLDInfoCardView {
    UIView *_dim, *_card;
    UILabel *_monoLabel;
    UIImageView *_monoIcon;
    UIImageView *_picture;
    UILabel *_title, *_body, *_details;
    UIButton *_ok;
    UIScrollView *_actionContent;
    NSArray<UIButton *> *_links;
    BOOL _closing;
}
static UIColor *CLDOnAccent(UIColor *a) {
    CGFloat r = 0, g = 0, b = 0, al = 1;
    [a getRed:&r green:&g blue:&b alpha:&al];
    return (r * 299 + g * 587 + b * 114) / 1000 > 0.59 ? [UIColor colorWithRed:0x1C / 255.0 green:0x2C / 255.0 blue:0x24 / 255.0 alpha:1] : UIColor.whiteColor;
}
- (instancetype)initWithFrame:(CGRect)f icon:(UIImage *)icon tint:(UIColor *)tint title:(NSString *)title body:(NSString *)body details:(NSArray<NSString *> *)details {
    if ((self = [super initWithFrame:f])) {
        CLDTheme *t = CLDTheme.shared;
        BOOL nothing = t.design == CLDDesignNothing;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _dim = [[UIView alloc] initWithFrame:self.bounds];
        _dim.autoresizingMask = self.autoresizingMask;
        _dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
        [_dim addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismiss)]];
        [self addSubview:_dim];
        _card = [UIView new];
        _card.backgroundColor = nothing?t.surface:t.surface2;
        _card.layer.cornerRadius = nothing ? 21 : t.design==CLDDesignExpressive?32:28;
        _card.layer.borderWidth = nothing ? 1 : 0;
        _card.layer.borderColor = [t.controlOn colorWithAlphaComponent:.15].CGColor;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_card];
        if(nothing){
            _actionContent=[UIScrollView new];
            _actionContent.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
            _actionContent.showsVerticalScrollIndicator=NO;
            _card.clipsToBounds=YES;[_card addSubview:_actionContent];
            _monoIcon=[[UIImageView alloc]initWithImage:UTSwitchArt(YES,YES,YES,NO,32)];
            _monoIcon.backgroundColor=UIColor.clearColor;_monoIcon.tintColor=UIColor.whiteColor;
            _monoIcon.contentMode=UIViewContentModeCenter;_monoIcon.layer.cornerRadius=19;
            _monoLabel=[UILabel new];_monoLabel.text=@"UNITYTOK  /  INFO";
            _monoLabel.font=[UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
            _monoLabel.textColor=t.textMuted;
            [_actionContent addSubview:_monoIcon];[_actionContent addSubview:_monoLabel];
        }
        _title = [UILabel new];
        _title.text = title;
        _title.font = nothing ? [UIFont systemFontOfSize:23 weight:UIFontWeightSemibold] : [t displayFontOfSize:24 weight:UIFontWeightRegular];
        _title.textColor = t.textPrimary;
        _title.numberOfLines = nothing?0:2;
        _body = [UILabel new];
        _body.text = body;
        _body.font = [t bodyFontOfSize:14 weight:UIFontWeightRegular];
        _body.textColor = t.textMuted;
        _body.numberOfLines = 0;
        _details = [UILabel new];
        _details.text = [details componentsJoinedByString:@"\n"];
        _details.font = [t bodyFontOfSize:13 weight:UIFontWeightRegular];
        _details.textColor = t.textMuted;
        _details.numberOfLines = 0;
        _picture = [[UIImageView alloc] initWithImage:icon];
        _picture.contentMode = UIViewContentModeScaleAspectFit;
        _picture.tintColor = t.controlOn;
        _card.tintColor=t.controlOn;
        _picture.hidden = icon == nil;
        UIColor *acc = t.controlOn;
        _ok = [UIButton buttonWithType:UIButtonTypeSystem];
        [_ok setTitle:CLDL(@"Понятно") forState:UIControlStateNormal];
        _ok.titleLabel.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
        [_ok setTitleColor:CLDOnAccent(acc) forState:UIControlStateNormal];
        _ok.backgroundColor = acc;
        _ok.layer.cornerCurve = kCACornerCurveContinuous;
        [_ok addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
        for (UIView *v in @[_title, _body, _details, _picture, _ok]) [(_actionContent?:_card) addSubview:v];
    }
    return self;
}
- (void)configureActions:(NSArray<UIAction *> *)actions {
    self.accessibilityViewIsModal=YES;
    if(!_actionContent)_actionContent=[UIScrollView new];
    _actionContent.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    _card.clipsToBounds=YES;
    [_card addSubview:_actionContent];
    [_actionContent addSubview:_title];
    [_actionContent addSubview:_body];
    NSMutableArray *buttons=[NSMutableArray array];
    CLDTheme *theme=CLDTheme.shared;
    UIColor *accent=theme.controlOn;
    for(UIAction *action in actions){
        BOOL primary=buttons.count==0;
        UIButtonConfiguration *style=[UIButtonConfiguration filledButtonConfiguration];
        style.title=action.title;
        style.image=action.image;
        style.imagePadding=8;
        style.baseForegroundColor=primary?CLDOnAccent(accent):theme.textPrimary;
        style.baseBackgroundColor=primary?accent:[accent colorWithAlphaComponent:.16];
        style.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
        UIButton *button=[UIButton buttonWithConfiguration:style primaryAction:action];
        button.titleLabel.adjustsFontSizeToFitWidth=YES;
        [button addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
        [_actionContent addSubview:button];
        [buttons addObject:button];
    }
    _links=buttons.copy;
    [_ok setTitle:CLDL(@"Позже") forState:UIControlStateNormal];
    _ok.backgroundColor=UIColor.clearColor;
    [_ok setTitleColor:theme.textMuted forState:UIControlStateNormal];
    [_actionContent addSubview:_ok];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = MIN(320, self.bounds.size.width * 0.86), pad = 24, inner = W - pad * 2, y = pad;
    if(_monoIcon){
        _monoIcon.frame=CGRectMake(pad,y,38,38);
        _monoLabel.frame=CGRectMake(pad+49,y,inner-49,38);
        y+=53;
    }
    CGFloat th = ceil([_title sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
    _title.frame = CGRectMake(pad, y, inner, th);
    y += th + 8;
    if (_body.text.length) {
        CGFloat h = ceil([_body sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
        _body.frame = CGRectMake(pad, y, inner, h); y += h + 6;
    }
    if (_details.text.length) {
        CGFloat h = ceil([_details sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
        _details.frame = CGRectMake(pad, y, inner, h); y += h + 6;
    }
    if (!_picture.hidden) {
        y += 10;
        _picture.frame = CGRectMake((W - 96) / 2, y, 96, 96);
        y += 96;
    }
    y += 16;
    for(UIButton *button in _links){
        button.frame=CGRectMake(pad,y,inner,48);
        y+=56;
    }
    _ok.frame = CGRectMake(pad, y, inner, 44);
    _ok.layer.cornerRadius = 22;
    if(_monoIcon)_ok.layer.cornerCurve=kCACornerCurveCircular;
    y += 44 + 20;
    // placed by bounds and centre (the card is scaled while it opens and closes)
    UIEdgeInsets sa = self.safeAreaInsets;
    CGFloat H = self.bounds.size.height - sa.top - sa.bottom;
    _card.bounds = CGRectMake(0, 0, W, MIN(y, H - 24));
    _card.center = CGPointMake(self.bounds.size.width / 2, sa.top + H / 2);
    _actionContent.frame=_card.bounds;
    _actionContent.contentSize=CGSizeMake(W,y);
}
- (void)present {
    [self layoutIfNeeded];
    _dim.alpha = 0;
    _card.alpha = 0;
    _card.transform = _monoIcon?CGAffineTransformMakeTranslation(0,18):CGAffineTransformMakeScale(0.92, 0.92);
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self->_dim.alpha = 1;
        self->_card.alpha = 1;
    } completion:nil];
    [UIView animateWithDuration:_monoIcon?.24:.4 delay:0 usingSpringWithDamping:_monoIcon?1:.82 initialSpringVelocity:0.3
                        options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_card.transform = CGAffineTransformIdentity;
    } completion:nil];
}
- (void)dismiss {
    if (_closing) return;   // the dim and the button may both be tapped
    _closing = YES;
    self.userInteractionEnabled = NO;
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState animations:^{
        self->_dim.alpha = 0;
        self->_card.alpha = 0;
        self->_card.transform = CGAffineTransformMakeScale(0.95, 0.95);
    } completion:^(__unused BOOL f) { [self removeFromSuperview]; }];
}
@end

@implementation CLDInfoCard
+ (void)showInWindow:(UIWindow *)window title:(NSString *)title body:(NSString *)body actions:(NSArray<UIAction *> *)actions {
    if(!window || !actions.count)return;
    for(UIView *item in window.subviews)if([item isKindOfClass:CLDInfoCardView.class])return;
    CLDInfoCardView *card=[[CLDInfoCardView alloc] initWithFrame:window.bounds icon:nil tint:nil title:title body:body details:@[]];
    [card configureActions:actions];
    [window addSubview:card];
    [card present];
}
+ (void)showWithIcon:(UIImage *)icon tint:(UIColor *)tint title:(NSString *)title body:(NSString *)body details:(NSArray<NSString *> *)details {
    UIWindow *win = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class] || s.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) win = w;
    }
    if (!win) return;
    CLDInfoCardView *v = [[CLDInfoCardView alloc] initWithFrame:win.bounds icon:icon tint:tint title:title body:body details:details];
    [win addSubview:v];
    [v present];
}
@end
