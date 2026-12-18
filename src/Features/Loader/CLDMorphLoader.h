// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDMorphLoader — Material-3-Expressive-style loading indicator: one filled shape that
// morphs soft pentagon → oval → 8-point burst → rounded square → 9-point cookie → …
// while it spins. The colour follows the background it sits on: a light tone of the
// mod's accent on dark backgrounds, a deep tone on light ones.
#import <UIKit/UIKit.h>

@interface CLDMorphLoader : UIView
- (void)startAnimating;
- (void)stopAnimating;
- (void)refreshColor;   // re-read the background under the view
@end
