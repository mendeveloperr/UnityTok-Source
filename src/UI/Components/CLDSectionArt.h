// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.47 (owner: «в меню мода, где все разделы, вместо материал три формы должны быть картинки под раздел,
// минималистичные, а в самих разделах уже как и сейчас»): a small flat picture per section of the menu, drawn in two
// tones of the accent and the theme's muted ink. No shape behind it; the rows inside the sections keep their chips.
#import <UIKit/UIKit.h>

@interface CLDSectionArtView : UIView
- (instancetype)initWithSection:(NSString *)key;   // the section's Russian key («Оформление», «Чаты», …)
@end
