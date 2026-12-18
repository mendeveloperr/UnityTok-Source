#import <UIKit/UIKit.h>
#import "CLDSettings.h"
#import "CLDTheme.h"

extern void CLDPickPhoto(UIViewController *host, void (^done)(UIImage *img));

// Both the window mark and exported screenshots use the same theme tokens.
static void UTFace(CGContextRef c, UIColor *color, const CGPoint *points, size_t count) {
    CGContextSetFillColorWithColor(c, color.CGColor);
    CGContextAddLines(c, points, count);
    CGContextClosePath(c);
    CGContextFillPath(c);
}

static UIImage *UTMarkImage(void) {
    CLDTheme *theme = CLDTheme.shared;
    BOOL winter = theme.winter, dots = theme.design == CLDDesignNothing;
    UIColor *ink = theme.accentBright;
    CGFloat r = 0, g = 0, b = 0;
    [ink getRed:&r green:&g blue:&b alpha:NULL];
    if (r*.21 + g*.72 + b*.07 < .46)
        ink = [UIColor colorWithRed:.48+.52*r green:.48+.52*g blue:.48+.52*b alpha:1];
    UIFont *font = [theme displayFontOfSize:15 weight:UIFontWeightBold];
    if (dots) font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(124,36)];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [UIColor.blackColor setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,124,36) cornerRadius:18] fill];
        CGContextRef c = ctx.CGContext;
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, 9, winter ? 10 : 6);
        CGFloat scale = winter ? .225 : .25;
        CGContextScaleCTM(c,scale,scale);
        const CGPoint top[] = {{5,25},{45,2},{45,18},{29,27},{50,39},{71,27},{55,18},{55,2},{95,25},{50,51}};
        const CGPoint left[] = {{5,25},{50,51},{50,99},{9,76},{23,68},{42,79},{42,57},{20,44},{20,60},{5,69}};
        const CGPoint right[] = {{95,25},{50,51},{50,99},{91,76},{77,68},{58,79},{58,57},{80,44},{80,60},{95,69}};
        UTFace(c,UIColor.whiteColor,top,10);
        UTFace(c,[ink colorWithAlphaComponent:.72],left,10);
        UTFace(c,ink,right,10);
        CGContextRestoreGState(c);
        if (winter) [[UIImage imageNamed:@"ut_santa"] drawInRect:CGRectMake(14,2,18,13)];
        if (dots) {
            [[CLDTheme colorFromHex:0xFA3939] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(109,16,4,4)] fill];
        }
        NSDictionary *attrs = @{NSFontAttributeName:font, NSForegroundColorAttributeName:ink};
        NSString *word = @"UnityTok";
        CGSize size = [word sizeWithAttributes:attrs];
        CGFloat width = dots ? 69 : 78;
        CGFloat fit = MIN(1, MIN(width / MAX(1,size.width), 23 / MAX(1,size.height)));
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, 37+(width-size.width*fit)/2, (36-size.height*fit)/2);
        CGContextScaleCTM(c,fit,fit);
        [word drawAtPoint:CGPointZero withAttributes:attrs];
        CGContextRestoreGState(c);
    }];
}

// iOS delivers screenshot notifications after capture. Keep the mark behind
// the sensor area throughout the active scene, independently of feed/player state.
@interface UTMarkHost : UIView
@property(nonatomic,strong) UIImageView *badge;
@end
@implementation UTMarkHost
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        self.layer.zPosition = 10000;
        _badge = [UIImageView new];
        [self addSubview:_badge];
    }
    return self;
}
- (void)safeAreaInsetsDidChange { [super safeAreaInsetsDidChange]; [self setNeedsLayout]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat inset = self.window.safeAreaInsets.top;
    _badge.hidden = inset < 54 || self.bounds.size.width >= self.bounds.size.height;
    _badge.frame = CGRectMake(round(CGRectGetMidX(self.bounds)-62),round(inset/2-18),124,36);
}
@end

static void UTRefreshMarks(void) {
    static NSMapTable<UIWindow *, UTMarkHost *> *hosts;
    if (!hosts) hosts = [NSMapTable weakToWeakObjectsMapTable];
    NSMutableSet<UIWindow *> *active = [NSMutableSet set];
    if ([CLDSettings.shared boolForKey:@"settings.screenshotMark"]) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
            UIWindow *window = ((UIWindowScene *)scene).keyWindow;
            if (!window || window.traitCollection.userInterfaceIdiom != UIUserInterfaceIdiomPhone ||
                window.windowLevel != UIWindowLevelNormal || !window.rootViewController) continue;
            [active addObject:window];
            UTMarkHost *host = [hosts objectForKey:window];
            if (!host) {
                host = [[UTMarkHost alloc] initWithFrame:window.bounds];
                [window addSubview:host];
                [hosts setObject:host forKey:window];
            }
            host.badge.image = UTMarkImage();
            [host setNeedsLayout];
        }
    }
    for (UIWindow *w in hosts.keyEnumerator.allObjects) {
        if (![active containsObject:w]) {
            [[hosts objectForKey:w] removeFromSuperview];
            [hosts removeObjectForKey:w];
        }
    }
}

void UTInstallScreenshotMark(void) {
    for (NSString *name in @[UIWindowDidBecomeKeyNotification, UISceneDidActivateNotification,
                             UISceneDidEnterBackgroundNotification, UIApplicationDidBecomeActiveNotification,
                             CLDDesignDidChangeNotification, CLDSettingsDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) {
                static BOOL scheduled;
                if (scheduled) return;
                scheduled = YES;
                dispatch_async(dispatch_get_main_queue(), ^{ scheduled = NO; UTRefreshMarks(); });
            }];
    }
    UTRefreshMarks();
}

// The picker grants access only to the selected image. Never replace the original.
void UTShareMarkedScreenshot(UIViewController *host) {
    __weak UIViewController *weakHost = host;
    CLDPickPhoto(host, ^(UIImage *image) {
        if (!image || !weakHost.view.window) return;
        CGSize pixels = CGSizeMake(image.size.width * image.scale, image.size.height * image.scale);
        if (pixels.width < 1 || pixels.height < 1 || pixels.width * pixels.height > 24000000) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"UnityTok" message:@"Выбери снимок экрана до 24 Мп." preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [weakHost presentViewController:alert animated:YES completion:nil];
            return;
        }
        UIImage *badge = UTMarkImage();
        CGFloat scale = MIN(pixels.width,pixels.height) / MAX(320, MIN(weakHost.view.bounds.size.width,weakHost.view.bounds.size.height));
        CGFloat y = MAX(11, (weakHost.view.window.safeAreaInsets.top-36)*.5);
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 1;
        format.opaque = YES;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:pixels format:format];
        UIImage *copy = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
            [image drawInRect:(CGRect){CGPointZero,pixels}];
            [badge drawInRect:CGRectMake(round(pixels.width/2-62*scale),round(y*scale),124*scale,36*scale)];
        }];
        void (^share)(void) = ^{
            UIViewController *vc = weakHost;
            if (!vc.view.window || vc.presentedViewController) return;
            UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[copy] applicationActivities:nil];
            sheet.popoverPresentationController.sourceView = vc.view;
            sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(vc.view.bounds),CGRectGetMidY(vc.view.bounds),1,1);
            [vc presentViewController:sheet animated:YES completion:nil];
        };
        id<UIViewControllerTransitionCoordinator> transition = weakHost.presentedViewController.transitionCoordinator;
        if (!transition || ![transition animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context) { share(); }])
            dispatch_async(dispatch_get_main_queue(), share);
    });
}
