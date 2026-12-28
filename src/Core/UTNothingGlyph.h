#pragma once
#import <UIKit/UIKit.h>

enum { UTGlyphInfo=15, UTGlyphBell, UTGlyphSettings, UTGlyphClose, UTGlyphBack, UTGlyphCheck, UTGlyphEdit };
// Nine-column monochrome glyphs. Each bit is one lit dot on the matrix.
static inline UIImage *UTNothingGlyph(NSInteger role) {
    static const unsigned short glyphs[][9]={
        {16,56,108,198,387,130,146,146,238}, // home
        {0,204,306,306,204,0,204,306,273}, // friends
        {0,254,257,257,341,257,254,64,128}, // messages
        {56,68,68,56,0,124,130,257,257}, // profile
        {56,68,68,511,325,257,257,257,254},
        {120,132,258,258,258,132,122,4,2},
        {0,16,16,16,254,16,16,16,0},
        {0,128,224,248,254,248,224,128,0},
        {56,68,130,130,511,273,273,257,254},
        {8,24,40,104,174,277,297,186,124},
        {124,130,297,257,337,270,144,72,48},
        {0,351,351,0,351,351,0,351,351},
        {16,16,56,68,387,68,56,16,16},
        {0,238,238,238,0,238,238,238,0},
        {288,292,300,308,292,292,292,484,0},
        {124,130,273,257,305,273,313,130,124}, // circled i
        {16,56,68,68,68,130,254,0,56},        // bell
        {0,64,511,64,0,4,511,4,0},            // controls
        {0,130,68,40,16,40,68,130,0},         // close
        {0,32,64,128,511,128,64,32,0},        // back
        {0,0,1,2,260,136,80,32,0},            // check
        {195,195,0,16,56,16,0,195,195}
    };
    if(role<0 || role>=sizeof(glyphs)/sizeof(glyphs[0]))return nil;
    static NSArray<UIImage *> *images;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSMutableArray *items=[NSMutableArray array];
        UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(22,22)];
        for(int i=0;i<sizeof(glyphs)/sizeof(glyphs[0]);i++){
            UIImage *img=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
                CGContextSetFillColorWithColor(ctx.CGContext,UIColor.blackColor.CGColor);
                for(int y=0;y<9;y++)for(int x=0;x<9;x++)
                    if(glyphs[i][y]&(256>>x))CGContextFillEllipseInRect(ctx.CGContext,CGRectMake(1+x*2.25,1+y*2.25,2,2));
            }];
            [items addObject:[img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
        }
        images=[items copy];
    });
    return images[role];
}
static inline UIImage *UTNothingTileGlyph(NSString *symbol) {
    static NSDictionary *map;
    static dispatch_once_t once;
    dispatch_once(&once,^{map=@{@"paintpalette":@10,@"person":@3,@"play":@7,@"bubble":@2,
        @"eye":@8,@"lock":@8,@"flame":@9,@"list":@11,@"sparkles":@12,@"square":@13,
        @"info":@(UTGlyphInfo),@"bell":@(UTGlyphBell),@"xmark":@(UTGlyphClose),@"checkmark":@(UTGlyphCheck),@"arrow":@14,@"ellipsis":@13,@"shield":@8,@"gearshape":@14,@"slider":@14,@"tray":@2,@"text":@2,@"magnifyingglass":@5,
        @"house":@0,@"video":@7,@"message":@2,@"heart":@12};});
    NSNumber *role=map[[symbol componentsSeparatedByString:@"."].firstObject?:@""];
    return role?UTNothingGlyph(role.integerValue):nil;
}
