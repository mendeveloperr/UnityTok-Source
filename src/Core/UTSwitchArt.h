#pragma once
#import <UIKit/UIKit.h>
// Normalized geometry from the two reference plates. Draw at display scale.
static inline UIImage *UTSwitchArt(BOOL mono,BOOL on,BOOL info,BOOL thumb,CGFloat width){
    CGFloat h=info||thumb?width:width*188/324;
    UIGraphicsImageRenderer *render=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(width,h)];
    return [[render imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        CGContextRef c=ctx.CGContext;
        CGFloat scale=width/(info?264:thumb?152:324);
        CGContextScaleCTM(c,scale,scale);
        UIColor *light=[UIColor colorWithWhite:.96 alpha:1], *dark=[UIColor colorWithWhite:.14 alpha:1];
        UIColor *face=[UIColor colorWithWhite:mono?.115:.87 alpha:1];
        void (^dot)(CGFloat,CGFloat,CGFloat,UIColor *)=^(CGFloat x,CGFloat y,CGFloat r,UIColor *color){
            [color setFill];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x-r,y-r,2*r,2*r)] fill];
        };
        void (^line)(CGFloat,CGFloat,CGFloat,CGFloat,CGFloat,UIColor *)=^(CGFloat x,CGFloat y,CGFloat a,CGFloat b,CGFloat w,UIColor *color){
            [color setStroke];CGContextSetLineWidth(c,w);CGContextSetLineCap(c,kCGLineCapRound);
            CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,a,b);CGContextStrokePath(c);
        };
        if(info||thumb){
            CGFloat d=info?264:152;
            UIBezierPath *path;
            if(mono)path=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3,3,d-6,d-6)];
            else{
                path=[UIBezierPath bezierPath];CGFloat r=d/2-3;
                for(int i=0;i<100;i++){
                    CGFloat t=i*M_PI/50,x=cos(t),y=sin(t);
                    CGPoint p=CGPointMake(d/2+r*copysign(pow(fabs(x),.72),x),d/2+r*copysign(pow(fabs(y),.72),y));
                    if(i)[path addLineToPoint:p];else [path moveToPoint:p];
                }
                [path closePath];
            }
            [(info?face:dark) setFill];[path fill];
            if(info||mono){[(info?light:UIColor.darkGrayColor) setStroke];path.lineWidth=info?5:2;[path stroke];}
            if(info && mono){
                UIBezierPath *inner=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(17,17,230,230)];
                [UIColor.darkGrayColor setStroke];inner.lineWidth=2;[inner stroke];
                for(int j=0;j<=8;j++)if(j!=3)dot(132,62+17.5*j,6.6,light);
                for(int i=-1;i<=1;i+=2)for(NSNumber *j in @[@1,@4,@8])dot(132+i*17.5,62+17.5*j.intValue,6.6,light);
            }else if(info){
                dot(132,71,18,dark);line(118,121,132,121,26,dark);line(132,121,132,193,26,dark);line(109,193,155,193,26,dark);
            }else if(mono){
                int counts[]={3,5,7,7,7,5,3};
                for(int y=0;y<7;y++)for(int x=0;x<counts[y];x++)
                    dot(76+18*(x-counts[y]/2),76+(y-3)*18,6.4,on?light:UIColor.grayColor);
            }else if(on){line(43,76,66,99,15,light);line(66,99,108,54,15,light);}
            else line(51,76,101,76,14,light);
        }else{
            UIBezierPath *capsule=[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3,3,318,182) cornerRadius:91];
            [(on?face:[UIColor colorWithWhite:.31 alpha:1]) setFill];[capsule fill];
            [light setStroke];capsule.lineWidth=6;[capsule stroke];
            CGFloat x=on?94:230;
            if(mono){
                for(int i=-1;i<=1;i++)dot(x+i*18,94,6.5,UIColor.grayColor);
                for(int y=25;y<=163;y+=138)line(94,y,230,y,3,UIColor.darkGrayColor);
            }else line(x-17,94,x+17,94,13,on?UIColor.grayColor:light);
        }
    }] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}
static inline UIImage *UTSwitchPreview(BOOL mono){
    return [[[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(54,32)] imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        [UTSwitchArt(mono,YES,NO,NO,54) drawAtPoint:CGPointZero];
        [UTSwitchArt(mono,YES,NO,YES,25.33) drawAtPoint:CGPointMake(25.67,3)];
    }] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}
