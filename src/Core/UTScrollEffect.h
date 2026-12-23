#import "CLDTheme.h"
#import "UTFeedOptions.h"

static inline NSArray<NSString *> *UTScrollNames(void) {
    return @[@"Без эффекта", @"По теме", @"Material Old", @"Nothing UI", @"Куб", @"Глубина", @"Стопка", @"Отдаление", @"Наклон", @"Затухание"];
}

static inline NSInteger UTScrollStyle(NSInteger selection) {
    if (selection == 1) return CLDTheme.shared.design == CLDDesignNothing ? 3 : 2;
    return selection;
}

static inline CGFloat UTScrollIntensity(void) {
    if (![CLDSettings.shared boolForKey:@"feed.intensityEnabled"]) return 0.65;
    const CGFloat values[] = {0.28, 0.65, 1};
    return values[UTOption(@"feed.themeScrollIntensity", 1, 2)];
}

static inline void UTScrollPaint(CALayer *layer, CAShapeLayer *dots, NSInteger style, CGFloat position) {
    CGFloat phase = MIN(1, fabs(position));
    CGFloat amount = sin(phase * M_PI) * UTScrollIntensity();
    CGFloat scale = style == 2 ? 1 - amount * 0.16 : 1;
    CGFloat sign=position<0?-1:1;
    CATransform3D t=CATransform3DIdentity;
    if(style==4){
        t.m34=-1./MAX(600.,layer.bounds.size.height*1.6);
        CGFloat edge=-sign*layer.bounds.size.height*.5;
        t=CATransform3DTranslate(t,0,edge,0);
        t=CATransform3DRotate(t,position*M_PI_2*UTScrollIntensity(),1,0,0);
        t=CATransform3DTranslate(t,0,-edge,0);
    }
    if(style==5)scale=1-.32*phase*UTScrollIntensity();
    if(style==6 && position<0){
        scale=1-.12*phase;
        t=CATransform3DTranslate(t,0,-position*layer.bounds.size.height*.74*UTScrollIntensity(),0);
    }
    if(style==7)scale=1-.38*amount;
    if(style==8)t=CATransform3DRotate(t,sign*amount*.18,0,0,1);
    if(style==9)layer.opacity=1-.94*phase*UTScrollIntensity();
    layer.transform=CATransform3DScale(t,scale,scale,1);
    dots.opacity = style == 3 ? amount * 0.93 : 0;
    if (style != 3 || !dots) return;
    if (CGRectEqualToRect(dots.frame, layer.bounds) && dots.path) return;
    dots.frame = layer.bounds;
    dots.fillColor = UIColor.whiteColor.CGColor;
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGFloat width = CGRectGetWidth(dots.bounds), height = CGRectGetHeight(dots.bounds);
    for (CGFloat x = 14; x < width - 8; x += 16) {
        for (NSInteger row = 0; row < 3; row++) {
            CGFloat size = row == 0 ? 3 : 2;
            CGFloat y = 12 + row * 9;
            [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, y, size, size)]];
            [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, height - y - size, size, size)]];
        }
    }
    dots.path = path.CGPath;
}
