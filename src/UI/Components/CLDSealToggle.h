#import <UIKit/UIKit.h>
@interface CLDSealToggle : UIControl
@property (nonatomic, getter=isOn) BOOL on;
- (void)setOn:(BOOL)on animated:(BOOL)animated;
@end
