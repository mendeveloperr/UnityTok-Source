// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.61 (owner, photo 1: «кнопку скачать стикер поставь как системную, я обвёл куда, остальные кнопки подвинь»): in the
// sticker's own sheet (AWEIMStickerPreviewPanelViewController: «Поделиться», «Сохранить») a «Скачать» button of the same
// kind sits between the two, and the pill that lay over the sticker picture is hidden. The row is TikTok's stack, so the
// button joins it as one more item; the others make room by themselves (no frames are set by hand: no layout loop).
// It saves the sticker file to Photos (animated: as GIF), the same way as the long press in the comments.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDLoc.h"
#import "CLDLogger.h"
#import "CLDSettings.h"

void CLDStickerSave(NSURL *url, BOOL asVideo, void (^done)(BOOL ok));   // CLDStickerSaver.m
BOOL CLDModDisabled(void);

@interface CLDStickerDownloadButton : UIButton
@property (nonatomic, copy) NSURL *url;
@end
@implementation CLDStickerDownloadButton
@end

static const void *kDLKey = &kDLKey;

static id CLDSPGet(id o, NSString *k) {
    if (!o || !k.length) return nil;
    SEL s = NSSelectorFromString(k);
    if (![o respondsToSelector:s]) return nil;
    @try { return [o valueForKey:k]; } @catch (__unused NSException *e) { return nil; }
}
static NSURL *CLDSPURL(id x) {
    if ([x isKindOfClass:NSURL.class]) return x;
    if ([x isKindOfClass:NSString.class] && [x hasPrefix:@"http"]) return [NSURL URLWithString:x];
    for (NSString *k in @[@"originURLList", @"URLList", @"urlList"]) {
        id l = CLDSPGet(x, k);
        if ([l isKindOfClass:NSArray.class]) for (id u in l) if ([u isKindOfClass:NSString.class] && [u hasPrefix:@"http"]) return [NSURL URLWithString:u];
    }
    return nil;
}
static NSURL *CLDSPStickerURL(id vc) {
    NSURL *u = CLDSPURL(CLDSPGet(vc, @"stickerUrl"));
    if (!u) u = CLDSPURL(CLDSPGet(CLDSPGet(vc, @"stickerModel"), @"stickerUrl"));
    if (!u) u = CLDSPURL(CLDSPGet(CLDSPGet(CLDSPGet(vc, @"viewModel"), @"stickerModel"), @"stickerUrl"));
    return u;
}
static UILabel *CLDSPLabelOf(UIView *b) {
    if ([b isKindOfClass:UIButton.class]) return ((UIButton *)b).titleLabel;
    NSMutableArray *q = [NSMutableArray arrayWithObject:b];
    for (int n = 0; q.count && n < 20; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if ([v isKindOfClass:UILabel.class]) return (UILabel *)v;
        [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

%hook AWEIMStickerPreviewPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try {
        UIViewController *vc = (UIViewController *)self;
        if (![CLDSettings.shared boolForKey:@"feature.downloads"]) return;
        UIView *share = CLDSPGet(vc, @"shareBtn"), *fav = CLDSPGet(vc, @"favBtn");
        UIView *row = [share isKindOfClass:UIView.class] ? share.superview : nil;
        CLDStickerDownloadButton *b = objc_getAssociatedObject(vc, kDLKey);
        if (!b) {
            static int said;
            if (said++ < 3) CLDLog(@"sticker sheet: row %@, share %@, fav %@", row ? NSStringFromClass(row.class) : @"-",
                                   share ? NSStringFromClass(share.class) : @"-", fav ? NSStringFromClass(fav.class) : @"-");
            if (![row isKindOfClass:UIStackView.class]) return;   // anything else: TikTok's frames are left alone
            NSURL *url = CLDSPStickerURL(vc);
            if (!url) { CLDLog(@"sticker sheet: no sticker file"); return; }
            b = [CLDStickerDownloadButton buttonWithType:UIButtonTypeSystem];
            b.url = url;
            UILabel *own = CLDSPLabelOf(share);
            [b setTitle:CLDL(@"Скачать") forState:UIControlStateNormal];
            b.titleLabel.font = own.font ?: [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
            [b setTitleColor:own.textColor ?: UIColor.labelColor forState:UIControlStateNormal];
            b.backgroundColor = share.backgroundColor;
            b.layer.cornerRadius = share.layer.cornerRadius;
            b.layer.cornerCurve = share.layer.cornerCurve;
            b.clipsToBounds = YES;
            __weak CLDStickerDownloadButton *wb = b;
            [b addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
                CLDStickerDownloadButton *x = wb;
                if (!x || !x.enabled) return;
                x.enabled = NO;
                [[UIImpactFeedbackGenerator.alloc initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
                NSString *ext = x.url.pathExtension.lowercaseString;
                CLDStickerSave(x.url, [ext isEqualToString:@"mp4"] || [ext isEqualToString:@"mov"], ^(BOOL ok) {
                    CLDStickerDownloadButton *y = wb;
                    if (!y) return;
                    y.enabled = YES;
                    [y setTitle:ok ? CLDL(@"Сохранено") : CLDL(@"Не вышло") forState:UIControlStateNormal];
                    [[UINotificationFeedbackGenerator new] notificationOccurred:ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
                });
            }] forControlEvents:UIControlEventTouchUpInside];
            UIStackView *st = (UIStackView *)row;
            NSUInteger i = [st.arrangedSubviews indexOfObject:share];
            [st insertArrangedSubview:b atIndex:i == NSNotFound ? 0 : i + 1];
            if (st.distribution == UIStackViewDistributionFill) st.distribution = UIStackViewDistributionFillEqually;
            objc_setAssociatedObject(vc, kDLKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDLog(@"sticker sheet: download button added (%@)", url.lastPathComponent);
        }
        // TikTok's pill over the picture with the same word goes (its place is the row now)
        NSString *word = CLDL(@"Скачать");
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:vc.view];
        for (int n = 0; q.count && n < 400; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (v == row || v.hidden) continue;
            if ([v isKindOfClass:UILabel.class] && [((UILabel *)v).text isEqualToString:word]) {
                UIView *pill = v.superview;
                if (pill && pill != vc.view && pill.bounds.size.height < 60) pill.hidden = YES;
                continue;
            }
            [q addObjectsFromArray:v.subviews];
        }
    } @catch (__unused NSException *e) {}
}
%end

%ctor {
    if (CLDModDisabled()) return;
    if (!objc_getClass("AWEIMStickerPreviewPanelViewController")) return;
    %init;
}
