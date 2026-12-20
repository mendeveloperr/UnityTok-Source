#pragma once
#import "CLDTheme.h"
#import "CLDSettings.h"

static inline NSArray<NSString *> *UnityTokPaletteNames(void) {
    return @[@"Акцент темы",@"Лаванда",@"Океан",@"Мята",@"Роза",@"Янтарь",@"Закат",@"Аврора",@"Серебро",@"Неон",@"Лайм",@"Бронза",@"Своя"];
}
static NSArray *UnityTokPalette(NSUInteger i){
    CLDSettings *s=CLDSettings.shared;
    static const unsigned palettes[][3]={
        {0,0,0},{0x9966FF,0xF5B7FF,0x757FFF},{0x367BFF,0x65FFFF,0x0981F5},
        {0x13BD89,0xAEFFBF,0x21C9CE},{0xFF438B,0xFFADCD,0xFF6060},{0xFD782D,0xFFE783,0xFF9B1C},
        {0xFF5151,0xFFBC54,0xFF45B1},{0x23DFC8,0x9575FF,0xFF62D8},{0x75859C,0xF4FCFF,0x96AECA},
        {0xAB44FF,0xFF246E,0xFFB36B},{0x277DFD,0x83FB96,0xEBFF74},{0xAD6C46,0xFFD8B2,0xCA9351},
        {0xFF478B,0x945DFF,0x32DDEB}
    };

    if(i>=sizeof(palettes)/sizeof(palettes[0]))i=0;
    NSMutableArray *out=[NSMutableArray array];
    for(int k=0;k<3;k++){
        unsigned rgb=palettes[i][k];
        if(i==12){
            id str=[s objectForKey:[NSString stringWithFormat:@"profile.stop%d",k]];
            if([str isKindOfClass:NSString.class] && [str length]==6)[[NSScanner scannerWithString:str] scanHexInt:&rgb];
        }
        UIColor *color=[CLDTheme colorFromHex:rgb];
        if(i==0){
            UIColor *accent=CLDTheme.shared.accentBright;
            CGFloat h=0,sat=0,b=0,a=1;
            [accent getHue:&h saturation:&sat brightness:&b alpha:&a];
            color=k==0?accent:[UIColor colorWithHue:fmod(h+(k==1?.04:.92),1) saturation:sat*(k==1?.38:1) brightness:k==1?1:MAX(.45,b*.78) alpha:1];
        }
        [out addObject:(id)color.CGColor];
    }
    return out;
}
