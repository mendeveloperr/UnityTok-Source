// UnityTok — modified version. Original code © 2025-2026 its original authors.
// UnityTok cube with rotating loading arc.
#import <UIKit/UIKit.h>

@interface CLDMorphLoader : UIView
- (void)startAnimating;
- (void)stopAnimating;
- (void)refreshColor;   // re-read the background under the view
@end
