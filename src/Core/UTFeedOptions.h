#import <UIKit/UIKit.h>

static inline NSInteger UTOption(NSString *key, NSInteger fallback, NSInteger maximum) {
    id value = [CLDSettings.shared objectForKey:key];
    NSInteger index = [value respondsToSelector:@selector(integerValue)] ? [value integerValue] : fallback;
    return index >= 0 && index <= maximum ? index : fallback;
}

static inline NSArray<NSString *> *UTPauseSymbols(void) {
    return @[@"pause.fill", @"pause", @"pause.circle.fill", @"square.grid.3x3.fill"];
}

static inline UIImage *UTPauseImage(NSInteger style, CGFloat size) {
    if (style < 0 || style >= (NSInteger)UTPauseSymbols().count) return nil;
    UIImage *symbol = nil;
    if (style != 3) {
        UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:size * 0.92
                                                                                              weight:UIFontWeightMedium];
        symbol = [[UIImage systemImageNamed:UTPauseSymbols()[style] withConfiguration:config]
            imageWithTintColor:[UIColor colorWithWhite:1 alpha:0.76] renderingMode:UIImageRenderingModeAlwaysOriginal];
    }
    UIImage *rendered = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size)]
        imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
            if (symbol) {
                CGSize fit = symbol.size;
                [symbol drawAtPoint:CGPointMake((size - fit.width) / 2, (size - fit.height) / 2)];
            } else {
                [[UIColor colorWithWhite:1 alpha:0.76] setFill];
                CGFloat step = size * 0.18, dot = size * 0.125;
                for (NSInteger row = 0; row < 5; row++)
                    for (NSInteger col = 0; col < 2; col++)
                        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake((size - dot) / 2 + step * (2.5 * col - 1.25),
                                                                            (size - dot) / 2 + step * (row - 2), dot, dot)] fill];
            }
        }];
    return [rendered imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}
