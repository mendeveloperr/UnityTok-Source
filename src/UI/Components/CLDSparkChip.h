// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// CLDSparkChip — reusable scalloped icon chip (accent fill + SF Symbol glyph).
#import <UIKit/UIKit.h>

enum { UTMaterialRowShapeCount = 16 };

@interface CLDSparkChip : UIView
@property (nonatomic, strong, readonly) UIImageView *glyph;
@property (nonatomic, assign) BOOL soft;   // soft = translucent accent fill + accent-coloured glyph
// 2.1.6: Material 3 Expressive shapes (photo 6): 0 the chip spark, 1 cookie, 2 four-leaf, 3 eight-leaf, 4 soft burst, 5 sunny
@property (nonatomic, assign) NSInteger shapeKind;
- (instancetype)initWithSymbol:(NSString *)symbol soft:(BOOL)soft;
- (void)applyTheme;
@end
