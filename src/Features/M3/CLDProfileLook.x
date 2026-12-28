// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// «Новый вид профиля», 2.1.10 (owner, photo 2 of 23.11; ТЗ 7.3): on top of the counters plate (CLDM3Hook.x) and the tab
// capsule (CLDProfileTabs.x):
//  - the bio, its link and TikTok's row of pills sit on one rounded tonal plate;
//  - TikTok's buttons under the counters («Изменить», «Поделиться», «Подписаться»…) become capsules, the first one a
//    stronger tone;
//  - the avatar's side can be chosen (profile.avatarSide: 0 as in TikTok, 1 left, 2 right). TikTok 47.8 builds the
//    side-avatar header from two views of TTKProfileHeaderViewComponent, `sideView` (the avatar) and `mainView` (name,
//    handle, counters); the two swap places, so the whole header is mirrored while the text inside keeps its own
//    alignment. A header without a side avatar (the classic one, avatar on top) stays as it is.
// And always, as a fix (owner's photo 4: the video grid ran up over the bio): when the grid's first row starts above the
// bottom of the profile header while the page is at its top, the grid's top inset is raised by the difference. If
// TikTok moves the header along with it (then the inset was not the cause), the change is taken back and not repeated.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "UTProfileTheme.h"
#import "CLDShapes.h"
#import "CLDTheme.h"
#import "CLDLogger.h"

BOOL CLDModDisabled(void);

static BOOL CLDLookOn(void) { return (UTLegacyProfileEnabled() || UTPortraitEnabled()); }
static NSInteger CLDAvatarSide(void) {
    if(UTPortraitEnabled())return 1;
    NSInteger s = [CLDSettings.shared integerForKey:@"profile.avatarSide"];
    return s >= 0 && s <= 2 ? s : 0;
}

static UIView *CLDCompView(id comp) {
    SEL g = NSSelectorFromString(@"getView");
    if (!comp || ![comp respondsToSelector:g]) return nil;
    id v = nil;
    @try { v = ((id (*)(id, SEL))objc_msgSend)(comp, g); } @catch (__unused NSException *e) { v = nil; }
    return [v isKindOfClass:UIView.class] ? v : nil;
}

#pragma mark - avatar side

// The header component's views, kept weakly on the header view so its own layout passes can re-apply the side.
@interface CLDHeaderParts : NSObject
@property (nonatomic, weak) id comp;
@end
@implementation CLDHeaderParts @end
static const void *kPartsKey = &kPartsKey;
// 2.1.14: the header's TikTok component, for CLDRecPlaque.x to ask TikTok to measure the header again.
id CLDProfileHeaderComponent(UIView *header) {
    CLDHeaderParts *p = header ? objc_getAssociatedObject(header, kPartsKey) : nil;
    return p.comp;
}

static char utOriginalX, utPlacedX;
static NSHashTable<UIView *> *utHeaders;

static CGFloat UTNativeX(UIView *v) { return v.center.x; }
static void UTPlacePart(UIView *v, CGFloat dx,CGFloat dy,CGFloat scale) {
    NSValue *last = objc_getAssociatedObject(v,&utPlacedX);
    CGAffineTransform native = v.transform;
    if (last && CGAffineTransformEqualToTransform(native,last.CGAffineTransformValue))
        native = [objc_getAssociatedObject(v,&utOriginalX) CGAffineTransformValue];
    CGAffineTransform placed = native;
    placed=CGAffineTransformScale(placed,scale,scale);
    placed.tx += dx; placed.ty += dy;
    if (!CGAffineTransformEqualToTransform(v.transform,placed)) {
        [UIView performWithoutAnimation:^{ v.transform = placed; }];
        [v.layer removeAnimationForKey:@"position"];
    }
    objc_setAssociatedObject(v,&utOriginalX,(dx || dy || scale!=1) ? [NSValue valueWithCGAffineTransform:native] : nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(v,&utPlacedX,(dx || dy || scale!=1) ? [NSValue valueWithCGAffineTransform:placed] : nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void UTMoveX(UIView *v,CGFloat dx){UTPlacePart(v,dx,0,1);}

extern NSSet<NSString *> *UTProfileCounterWords(void);
// Measure in header coordinates so a narrow native name column cannot constrain the metrics.
static char utCardKey;
static NSArray<UILabel *> *UTProfileLabels(UIView *root);
static UIImage *UTShareNodes(void);
static UIImage *UTActionIcon(UIView *view);
static NSString *UTActionLabel(UIControl *button);
static void UTStyleLabel(UILabel *label,BOOL own);
static UIViewController *UTNameOwner(UIView *view);

extern void UTSpinProfileOutline(CALayer *ring);
extern void UTShapePortrait(UIImageView *v);
static BOOL UTStoryOutline(UIView *root,int depth){
    if(!root || root.hidden || root.alpha<.02 || depth<0)return NO;
    NSString *name=NSStringFromClass(root.class);
    if([name containsString:@"StoryBorder"] || [name containsString:@"StoryRing"] || [name containsString:@"AvatarRing"]){
        if(!CGRectIsEmpty(root.bounds) && !root.layer.hidden && root.layer.opacity>.02)return YES;
    }
    for(UIView *v in root.subviews)if(UTStoryOutline(v,depth-1))return YES;
    return NO;
}
extern void UTShapeNativePortrait(UIImageView *image,UIView *side);
@interface UTPortraitCard : UIView
@property(nonatomic,strong) UIImageView *portrait;
@property(nonatomic,strong) UIView *matrix;
@property(nonatomic,strong) CAShapeLayer *utOutline;
@property(nonatomic,strong) UIImageView *storyBadge;
@property(nonatomic,weak) UIControl *storyButton;
@property(nonatomic,strong) UILabel *nameLine,*handleLine,*about;
@property(nonatomic,strong) NSArray<UIView *> *metrics;
@property(nonatomic,strong) UIView *actions;
@property(nonatomic,copy) NSArray<UIControl *> *sources;
@property(nonatomic,weak) UIView *avatarSource,*bio,*identity;
@property(nonatomic,copy) NSArray *pairs;
@property(nonatomic,strong) NSHashTable<UIView *> *covered;
@end

static UILabel *UTPortraitText(UIView *parent){
    UILabel *label=[UILabel new];
    label.textColor=CLDTheme.shared.textPrimary;
    label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.62;
    [parent addSubview:label];return label;
}
static UIImageView *UTPortraitImage(UIView *source){
    NSMutableArray *q=[NSMutableArray arrayWithObject:source];
    UIImageView *largest=nil;
    for(NSUInteger i=0;i<q.count && i<120;i++){
        UIView *v=q[i];if(v.hidden)continue;
        if([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image &&
           v.bounds.size.width>largest.bounds.size.width && v.bounds.size.height>32)largest=(UIImageView *)v;
        [q addObjectsFromArray:v.subviews];
    }
    return largest;
}
@implementation UTPortraitCard
- (instancetype)initWithFrame:(CGRect)frame {
    if((self=[super initWithFrame:frame])){
        self.backgroundColor=CLDTheme.shared.surface;
        self.clipsToBounds=YES;
        _portrait=[UIImageView new];_portrait.clipsToBounds=YES;
        _portrait.contentMode=UIViewContentModeScaleAspectFill;[self addSubview:_portrait];
        _nameLine=UTPortraitText(self);_handleLine=UTPortraitText(self);_about=UTPortraitText(self);
        _about.numberOfLines=2;_about.backgroundColor=UIColor.clearColor;
        NSMutableArray *boxes=[NSMutableArray array];
        for(int i=0;i<3;i++){
            UIView *box=[UIView new];[self addSubview:box];[boxes addObject:box];
            box.layer.cornerCurve=kCACornerCurveContinuous;
            UTPortraitText(box);UTPortraitText(box);
            UILabel *delta=UTPortraitText(box);delta.clipsToBounds=YES;delta.textAlignment=NSTextAlignmentCenter;
        }
        _metrics=boxes;_actions=[UIView new];[self addSubview:_actions];
        _covered=[NSHashTable weakObjectsHashTable];
    }
    return self;
}
- (void)cover:(NSArray *)views {
    for(UIView *v in _covered.allObjects)if(![views containsObject:v]){
        if([v.layer.mask.name isEqual:@"ut.portrait.cover"])v.layer.mask=nil;
        [_covered removeObject:v];
    }
    for(UIView *v in views)if(!v.layer.mask || (v==_avatarSource && [v.layer.mask.name isEqual:@"cld.mask"])){
        CALayer *mask=[CALayer layer];mask.name=@"ut.portrait.cover";v.layer.mask=mask;
        [_covered addObject:v];
    }
}
- (void)reset {
    [self cover:@[]];self.hidden=YES;self.sources=nil;self.pairs=nil;self.bio=nil;
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit=[super hitTest:point withEvent:event];if(!hit)return nil;
    UIView *native=nil;
    if([hit isKindOfClass:UIButton.class] && hit.superview==_actions && hit.tag<_sources.count){
        UIControl *control=_sources[hit.tag];
        if(!(control.allControlEvents & (UIControlEventTouchUpInside|UIControlEventPrimaryActionTriggered)))native=control;
    }
    if(_storyButton && CGRectContainsPoint(CGRectInset(_storyBadge.frame,-6,-6),point))native=_storyButton;
    else if(CGRectContainsPoint(_portrait.frame,point))native=_avatarSource;
    else if(CGRectContainsPoint(_nameLine.frame,point))native=_identity;
    else if(CGRectContainsPoint(_about.frame,point))native=_bio;
    for(NSUInteger i=0;i<_pairs.count;i++)if(CGRectContainsPoint(_metrics[i].frame,point))native=_pairs[i][0];
    if(native && [native isDescendantOfView:self.superview]){
        CGPoint middle=CGPointMake(CGRectGetMidX(native.bounds),CGRectGetMidY(native.bounds));
        return [native hitTest:middle withEvent:event] ?: native.superview;
    }
    return hit;
}
- (void)forwardTap:(UIButton *)sender {
    if(sender.tag>=self.sources.count)return;
    UIControl *control=self.sources[sender.tag];
    if(!control.enabled || control.hidden || !control.window || ![control isDescendantOfView:self.superview])return;
    [control sendActionsForControlEvents:(control.allControlEvents & UIControlEventTouchUpInside)?UIControlEventTouchUpInside:UIControlEventPrimaryActionTriggered];
}
- (void)render:(BOOL)own {
    CGFloat k=self.bounds.size.width/1005;
    CLDTheme *theme=CLDTheme.shared;
    UIColor *primary=theme.textPrimary,*secondary=[primary colorWithAlphaComponent:.79];
    self.backgroundColor=theme.surface;
    self.layer.cornerRadius=58*k;self.layer.cornerCurve=kCACornerCurveContinuous;
    BOOL mono=UTNothingProfile();
    BOOL compactOwn=mono && own && !_sources.count;
    CGFloat ky=compactOwn?self.bounds.size.height/445:k;
    _portrait.frame=mono?CGRectMake(746*k,35*k,215*k,215*k):CGRectMake(40*k,28*k,226*k,226*k);
    UTShapePortrait(_portrait);
    CGFloat start=_about.text.length?35:68;
    _nameLine.frame=CGRectMake(302*k,start*k,660*k,84*k);
    _nameLine.font=[UIFont systemFontOfSize:68*k weight:UIFontWeightBold];
    _nameLine.textColor=primary;
    _handleLine.frame=CGRectMake(302*k,(start+85)*k,660*k,44*k);
    _handleLine.font=[UIFont systemFontOfSize:35*k weight:UIFontWeightMedium];
    _handleLine.textColor=secondary;
    _about.frame=CGRectMake(302*k,166*k,660*k,88*k);
    _about.textColor=secondary;
    _about.font=[UIFont systemFontOfSize:33*k weight:UIFontWeightRegular];
    _matrix.hidden=!mono;
    if(mono){
        // Left reading column and a separate portrait dial. Never cover the native links.
        self.layer.cornerRadius=46*k;
        self.backgroundColor=theme.bg;
        CGFloat diameter=MIN(248*ky,254*k);
        _portrait.frame=CGRectMake(837*k-diameter/2,140*ky-diameter/2,diameter,diameter);
        UTShapePortrait(_portrait);
        _nameLine.frame=CGRectMake(39*k,start*ky,664*k,74*ky);
        _nameLine.font=[UIFont systemFontOfSize:62*k weight:UIFontWeightSemibold];
        _handleLine.frame=CGRectMake(84*k,(start+78)*ky,628*k,46*ky);
        _handleLine.font=[UIFont monospacedSystemFontOfSize:32*k weight:UIFontWeightMedium];
        _handleLine.textColor=theme.textMuted;
        _about.frame=CGRectMake(40*k,166*k,660*k,84*k);
        if(!_matrix){
            _matrix=[UIView new];_matrix.userInteractionEnabled=NO;[self addSubview:_matrix];
            for(int i=0;i<9;i++){
                CALayer *dot=[CALayer layer];dot.backgroundColor=theme.nothingRed.CGColor;
                [_matrix.layer addSublayer:dot];
            }
        }
        _matrix.frame=CGRectMake(42*k,(start+87)*ky,28*k,28*k);
        int n=0;
        for(CALayer *dot in _matrix.layer.sublayers){
            dot.frame=CGRectMake((n%3)*10*k,(n/3)*10*k,7*k,7*k);
            dot.cornerRadius=3.5*k;n++;
        }
    }
    BOOL hasRing=mono && UTStoryOutline(_avatarSource,8);
    if(hasRing){
        if(!_utOutline){
            _utOutline=[CAShapeLayer layer];_utOutline.fillColor=UIColor.clearColor.CGColor;
            [self.layer insertSublayer:_utOutline below:_portrait.layer];
        }
        [CATransaction begin];[CATransaction setDisableActions:YES];
        _utOutline.bounds=_portrait.bounds;_utOutline.position=_portrait.center;
        _utOutline.strokeColor=theme.nothingRed.CGColor;_utOutline.lineWidth=2;
        CAShapeLayer *cut=(CAShapeLayer *)_portrait.layer.mask;
        _utOutline.path=[cut isKindOfClass:CAShapeLayer.class] && cut.path?cut.path:[UIBezierPath bezierPathWithOvalInRect:_portrait.bounds].CGPath;
        _utOutline.transform=CATransform3DMakeScale(1.09,1.09,1);
        UTSpinProfileOutline(_utOutline);
        [CATransaction commit];
    }
    _utOutline.hidden=!hasRing;
    if(!hasRing)[_utOutline removeAnimationForKey:@"cld.spin"];
    if(_storyButton && !_storyBadge){
        _storyBadge=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"plus.circle.fill"]];
        _storyBadge.layer.borderWidth=2;_storyBadge.clipsToBounds=YES;[self addSubview:_storyBadge];
    }
    _storyBadge.hidden=!_storyButton;
    if(_storyButton){
        CGFloat size=MAX(22,62*k);
        _storyBadge.frame=CGRectMake(CGRectGetMaxX(_portrait.frame)-size*.86,CGRectGetMaxY(_portrait.frame)-size*.86,size,size);
        _storyBadge.tintColor=primary;_storyBadge.backgroundColor=theme.bg;
        _storyBadge.layer.borderColor=theme.bg.CGColor;_storyBadge.layer.cornerRadius=size/2;
    }
    UTStyleLabel(_nameLine,own);UTStyleLabel(_handleLine,own);
    for(int i=0;i<3;i++){
        UIView *box=_metrics[i];box.frame=CGRectMake((42+314*i)*k,280*ky,293*k,137*ky);
        box.layer.cornerRadius=47*k;
        box.backgroundColor=[primary colorWithAlphaComponent:.085];
        UILabel *value=box.subviews[0],*caption=box.subviews[1];
        value.textColor=primary;caption.textColor=secondary;
        value.textAlignment=caption.textAlignment=NSTextAlignmentCenter;
        value.frame=CGRectMake(9*k,12*ky,275*k,64*ky);
        caption.frame=CGRectMake(8*k,81*ky,277*k,40*ky);
        value.font=[UIFont systemFontOfSize:52*k weight:UIFontWeightBold];
        caption.font=[UIFont systemFontOfSize:30*k weight:UIFontWeightMedium];
        value.text=[_pairs[i][1] text];caption.text=[_pairs[i][2] text];
        if(mono){
            box.layer.cornerRadius=34*k;
            box.backgroundColor=i==1?primary:theme.surface;
            value.font=[UIFont monospacedDigitSystemFontOfSize:49*k weight:UIFontWeightSemibold];
            caption.font=[UIFont monospacedSystemFontOfSize:29*k weight:UIFontWeightRegular];
            value.textColor=i==1?theme.bg:primary;
            caption.textColor=i==1?[theme.bg colorWithAlphaComponent:.84]:theme.textMuted;
        }
        UILabel *delta=box.subviews[2];delta.hidden=YES;delta.textColor=primary;
        for(UILabel *extra in UTProfileLabels(_pairs[i][0])){
            if(extra==_pairs[i][1] || ![extra.text hasPrefix:@"+"] || extra.text.length>7)continue;
            CGFloat x=CGRectGetMidX(value.frame)+value.intrinsicContentSize.width*.5+5*k;
            if(x>193*k)break;
            delta.frame=CGRectMake(x,23*ky,80*k,36*ky);delta.layer.cornerRadius=18*k;
            delta.font=[UIFont systemFontOfSize:26*k weight:UIFontWeightBold];
            delta.backgroundColor=mono?theme.nothingRed:[CLDTheme.shared.accentBright colorWithAlphaComponent:.24];
            if(mono)delta.textColor=UIColor.whiteColor;
            delta.text=extra.text;delta.hidden=NO;break;
        }
    }
    UIView *row=_actions;NSArray<UIControl *> *buttons=_sources;
    row.hidden=compactOwn;
    if(compactOwn)return;
    CGFloat height=MAX(44,118*k);row.frame=CGRectMake(42*k,443*k,923*k,height);
    if(row.subviews.count!=buttons.count){
        for(UIView *old in row.subviews)[old removeFromSuperview];
        for(NSUInteger i=0;i<buttons.count;i++){
            UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i;
            b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.64;
            b.contentEdgeInsets=UIEdgeInsetsMake(0,6,0,6);
            b.imageView.contentMode=UIViewContentModeScaleAspectFit;
            [b addTarget:self action:@selector(forwardTap:) forControlEvents:UIControlEventTouchUpInside];
            [row addSubview:b];
        }
    }
    CGFloat gap=(mono?17:10)*k,compactWidth=mono?height:MAX(height,137*k);
    NSMutableIndexSet *icons=[NSMutableIndexSet indexSet];
    for(NSUInteger i=1;i<buttons.count;i++){
        NSString *title=UTActionLabel(buttons[i]).lowercaseString;
        if([title containsString:@"подел"] || [title containsString:@"share"] ||
            (buttons[i].bounds.size.width<68 && UTActionIcon(buttons[i])))[icons addIndex:i];
    }
    CGFloat x=0,large=(row.bounds.size.width-gap*(buttons.count-1)-icons.count*compactWidth)/(buttons.count-icons.count);
    UIColor *accent=theme.controlOn;
    UIColor *tint=[accent colorWithAlphaComponent:.19];
    for(NSUInteger i=0;i<buttons.count;i++){
        UIControl *original=buttons[i];UIButton *b=row.subviews[i];
        b.titleLabel.font=[UIFont systemFontOfSize:35*k weight:UIFontWeightBold];
        BOOL small=[icons containsIndex:i];
        CGFloat w=small?compactWidth:large;
        b.frame=CGRectMake(x,0,w,height);x+=w+gap;
        CGFloat l=i?19*k:height*.5,r=i+1==buttons.count?height*.5:19*k;
        if(mono)l=r=MIN(w,height)*.5;
        UIBezierPath *path=[UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(l,0)];
        [path addArcWithCenter:CGPointMake(w-r,r) radius:r startAngle:-M_PI_2 endAngle:0 clockwise:YES];
        [path addArcWithCenter:CGPointMake(w-r,height-r) radius:r startAngle:0 endAngle:M_PI_2 clockwise:YES];
        [path addArcWithCenter:CGPointMake(l,height-l) radius:l startAngle:M_PI_2 endAngle:M_PI clockwise:YES];
        [path addArcWithCenter:CGPointMake(l,l) radius:l startAngle:M_PI endAngle:M_PI*1.5 clockwise:YES];[path closePath];
        CAShapeLayer *mask=(CAShapeLayer *)b.layer.mask;
        if(!mask){mask=[CAShapeLayer layer];b.layer.mask=mask;}
        mask.frame=b.bounds;mask.path=path.CGPath;
        UIColor *ink=i?primary:theme.controlOnFg;
        b.backgroundColor=i?tint:accent;
        if(mono){
            b.backgroundColor=i?theme.surface:theme.nothingRed;
            ink=i?primary:UIColor.whiteColor;
            b.titleLabel.font=[UIFont systemFontOfSize:35*k weight:UIFontWeightSemibold];
        }
        b.tintColor=ink;[b setTitleColor:ink forState:UIControlStateNormal];
        b.enabled=original.enabled;b.alpha=b.enabled?1:.56;
        NSString *label=UTActionLabel(original);
        BOOL share=[label.lowercaseString containsString:@"подел"] || [label.lowercaseString containsString:@"share"];
        [b setTitle:small?nil:label forState:UIControlStateNormal];
        UIImage *icon=share?UTShareNodes():UTActionIcon(original);
        [b setImage:(small || !label.length)?[icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]:nil forState:UIControlStateNormal];
        b.accessibilityLabel=label;
    }
}
@end
static NSArray<UILabel *> *UTProfileLabels(UIView *root){
    NSMutableArray *out=[NSMutableArray array];
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<queue.count && i<180;i++){
        UIView *v=queue[i];
        if(v.hidden || v.alpha<.01 || [v isKindOfClass:UTPortraitCard.class])continue;
        if([v isKindOfClass:UILabel.class] && ((UILabel *)v).text.length)[out addObject:v];
        else [queue addObjectsFromArray:v.subviews];
    }
    return out;
}
// Prefer native label references. This also handles localized or abbreviated captions.
static char utPairKey;
@interface UTMetricReference : NSObject
@property(nonatomic,weak) UILabel *count;
@property(nonatomic,weak) id owner;
@end
@implementation UTMetricReference @end
static void UTRegisterMetric(id owner){
    UILabel *title=CLDSafeKV(owner,@"titleLabel"), *number=CLDSafeKV(owner,@"countLabel");
    if(![title isKindOfClass:UILabel.class] || ![number isKindOfClass:UILabel.class])return;
    UTMetricReference *ref=[UTMetricReference new];ref.count=number;ref.owner=owner;
    objc_setAssociatedObject(title,&utPairKey,ref,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSArray *UTMetricPair(UILabel *caption,UIView *main){
    UTMetricReference *ref=objc_getAssociatedObject(caption,&utPairKey);
    UILabel *value=ref.count;
    if(value && [value isDescendantOfView:main]){
        for(UIView *v=caption.superview;v && v!=main;v=v.superview){
            if([value isDescendantOfView:v])return @[v,value,caption];
        }
    }
    for(UIView *box=caption.superview;box && box!=main;box=box.superview){
        if(box.bounds.size.width>main.bounds.size.width*.55)break;
        for(UILabel *count in UTProfileLabels(box)){
            if(count==caption || [count.text rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location==NSNotFound)continue;
            if([count.text hasPrefix:@"+"])continue;
            if(count.bounds.size.width>0 && caption.bounds.size.width>0)return @[box,count,caption];
        }
    }
    return nil;
}
UILabel *UTProfileMetricNumber(UILabel *caption,UIView *host) {
    NSArray *pair=UTMetricPair(caption,host);
    return pair.count==3?pair[1]:nil;
}
static char utOwnBusy;
static CGFloat UTCompactHeight(CGFloat width, CGFloat available){
    return MIN(width*474/1005,available);
}
static BOOL UTLayoutProfile(id comp,UIView *header,UIView *side,UIView *main){
    UTPortraitCard *card=objc_getAssociatedObject(header,&utCardKey);
    id actionComponent=CLDSafeKV(comp,@"ctaComponent");
    UIView *cta=CLDSafeKV(actionComponent,@"containerView");
    if(![cta isKindOfClass:UIView.class])cta=CLDCompView(actionComponent);
    if(!cta || cta.hidden || ![cta isDescendantOfView:header] || cta.bounds.size.height<20){
        if(!UTNothingProfile() || ![UTNameOwner(header) isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")])return NO;
        cta=nil;
        for(UILabel *label in UTProfileLabels(header)){
            NSString *text=label.text.lowercaseString;
            if(![text containsString:@"изменить профиль"] && ![text containsString:@"edit profile"] && ![text containsString:@"редактировать профиль"])continue;
            for(UIView *box=label.superview;box && box!=header;box=box.superview){
                if(box.bounds.size.height>=28 && box.bounds.size.height<=76 && box.bounds.size.width>=header.bounds.size.width*.62 && ![box isKindOfClass:UIControl.class]){
                    cta=box;break;
                }
            }
            if(cta)break;
        }
        // The pencil in the navigation bar replaces the action row on personal profiles.
    }
    NSMutableArray *items=[NSMutableArray array];
    for(UILabel *label in UTProfileLabels(main)){
        NSString *word=[label.text.lowercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if(!objc_getAssociatedObject(label,&utPairKey) && ![UTProfileCounterWords() containsObject:word])continue;
        NSArray *pair=UTMetricPair(label,main);
        if(pair && ![items containsObject:pair])[items addObject:pair];
    }
    if(items.count!=3 || items[0][0]==items[1][0] || items[1][0]==items[2][0] || items[0][0]==items[2][0])return NO;
    [items sortUsingComparator:^NSComparisonResult(NSArray *a,NSArray *b){
        UIView *x=a[0],*y=b[0];
        CGFloat left=[x.superview convertPoint:x.center toView:main].x;
        CGFloat right=[y.superview convertPoint:y.center toView:main].x;
        return left<right?NSOrderedAscending:left>right?NSOrderedDescending:NSOrderedSame;
    }];
    CGRect actions=cta?[cta convertRect:cta.bounds toView:header]:CGRectZero;
    UIViewController *owner=UTNameOwner(header);
    BOOL own=[owner isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")];
    CGFloat width=MIN(480,header.bounds.size.width*(own?(UTNothingProfile()?.962:.928):.948));
    CGFloat h=width*471/1005+MAX(44,width*118/1005);
    if(width<240 || ![side isDescendantOfView:header])return NO;
    NSMutableArray<UIControl *> *buttons=[NSMutableArray array];
    NSMutableArray<UIView *> *queue=cta?[NSMutableArray arrayWithObject:cta]:nil;
    for(NSUInteger i=0;i<queue.count && i<180;i++){
        UIView *v=queue[i];if(v.hidden || v.alpha<.05)continue;
        if(v!=cta && [v isKindOfClass:UIControl.class] && v.bounds.size.height>=26 && v.bounds.size.width>=30){
            [buttons addObject:(UIControl *)v];continue;
        }
        [queue addObjectsFromArray:v.subviews];
    }
    BOOL compactOwn=own && UTNothingProfile() && !buttons.count;
    if(compactOwn)cta=nil;
    if((!buttons.count && !compactOwn) || buttons.count>4)return NO;
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a,UIView *b){
        CGFloat x=[a convertRect:a.bounds toView:cta].origin.x,y=[b convertRect:b.bounds toView:cta].origin.x;
        return x<y?NSOrderedAscending:x>y?NSOrderedDescending:NSOrderedSame;
    }];
    UIImageView *image=UTPortraitImage(side);
    id user=CLDSafeKV(owner,@"user") ?: CLDSafeKV(comp,@"user");
    id nickname=CLDSafeKV(user,@"nickname"),handle=CLDSafeKV(user,@"uniqueID");
    NSString *name=[nickname isKindOfClass:NSString.class]?nickname:nil;
    NSString *username=[handle isKindOfClass:NSString.class]?handle:nil;
    UILabel *title=nil,*handleLabel=nil;
    for(UILabel *label in UTProfileLabels(main)){
        BOOL metric=NO;
        for(NSArray *pair in items)if([label isDescendantOfView:pair[0]])metric=YES;
        if(metric || (cta && [label isDescendantOfView:cta]) || [label isDescendantOfView:side])continue;
        if(compactOwn && CGRectGetMidY([label convertRect:label.bounds toView:header])>CGRectGetMaxY([side convertRect:side.bounds toView:header])+6)continue;
        if([label.text hasPrefix:@"@"]){username=label.text;handleLabel=label;continue;}
        if(!title || label.font.pointSize>title.font.pointSize)title=label;
    }
    if(main==header && !title)return NO;
    if(!name.length)name=title.text;
    if(!name.length)return NO;
    UIImage *photo=image.image;
    if(!photo){
        // Some TikTok avatars draw directly into the layer instead of UIImageView.image.
        NSMutableArray<CALayer *> *layers=[NSMutableArray arrayWithObject:side.layer];
        CGFloat size=32;
        for(NSUInteger i=0;i<layers.count && i<96;i++){
            CALayer *layer=layers[i];
            if(layer.hidden)continue;
            if(layer.sublayers.count)[layers addObjectsFromArray:layer.sublayers];
            if(layer.bounds.size.width<=size || !layer.contents || fabs(layer.bounds.size.height-layer.bounds.size.width)>6)continue;
            if(CFGetTypeID((__bridge CFTypeRef)layer.contents)==CGImageGetTypeID()){
                photo=[UIImage imageWithCGImage:(__bridge CGImageRef)layer.contents];
                size=layer.bounds.size.width;
            }
        }
        if(!photo)return NO;
    }
    if(username.length && ![username hasPrefix:@"@"])username=[@"@" stringByAppendingString:username];
    UIView *bio=CLDCompView(CLDSafeKV(comp,@"bioComponent"));
    NSArray<UILabel *> *lines=bio && !bio.hidden && [bio isDescendantOfView:header]?UTProfileLabels(bio):nil;
    BOOL shortBio=!compactOwn && lines.count==1 && lines.firstObject.text.length<=56 && bio.bounds.size.height<=56;
    CGFloat bottom=CGRectGetMaxY(actions)+5;
    if(shortBio)bottom=MAX(bottom,CGRectGetMaxY([bio convertRect:bio.bounds toView:header]));
    CGFloat y=MAX(0,bottom-h);
    UIControl *plus=nil;
    if(compactOwn){
        // Fit the same Nothing card above the native bio and below the toolbar.
        CGRect face=[side convertRect:side.bounds toView:header];
        CGRect area=CGRectUnion(face,[title convertRect:title.bounds toView:header]);
        for(NSArray *pair in items){
            UIView *box=pair[0];area=CGRectUnion(area,[box convertRect:box.bounds toView:header]);
        }
        y=MAX(0,CGRectGetMinY(area)-12);
        bottom=MIN(header.bounds.size.height,CGRectGetMaxY(area)+19);
        if(bio && bio.window && !bio.hidden){
            CGFloat bioTop=CGRectGetMinY([bio convertRect:bio.bounds toView:header]);
            if(bioTop>CGRectGetMaxY(area))bottom=MIN(bottom,bioTop-3);
        }
        h=UTCompactHeight(width,bottom-y);
        if(h<96)return NO;
        y+=(bottom-y-h)*.5;
        NSMutableArray<UIView *> *children=[NSMutableArray arrayWithObject:side];
        for(NSUInteger i=0;i<children.count && i<72;i++){
            UIView *child=children[i];
            if(child.hidden || child.alpha<.05)continue;
            CGRect frame=[child convertRect:child.bounds toView:header];
            if([child isKindOfClass:UIControl.class] && child.userInteractionEnabled && frame.size.width>=16 &&
               frame.size.width<face.size.width*.65 && CGRectGetMidX(frame)>CGRectGetMidX(face) && CGRectGetMidY(frame)>CGRectGetMidY(face)){
                plus=(UIControl *)child;break;
            }
            [children addObjectsFromArray:child.subviews];
        }
    }
    if(!card){
        card=[[UTPortraitCard alloc]initWithFrame:CGRectZero];
        objc_setAssociatedObject(header,&utCardKey,card,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [header addSubview:card];
    }
    card.hidden=NO;card.frame=CGRectMake((header.bounds.size.width-width)*.5,y,width,h);
    card.storyButton=plus;card.sources=buttons;card.pairs=items;card.avatarSource=side;card.identity=title.superview;
    card.portrait.image=photo;card.nameLine.text=name;card.handleLine.text=username;
    card.bio=shortBio?bio:nil;card.about.text=shortBio?lines.firstObject.text:nil;
    UIView *textSource=[main isDescendantOfView:side.superview]?main:CLDSafeKV(comp,@"mainView");
    if(textSource==side.superview || ![textSource isKindOfClass:UIView.class])textSource=title.superview;
    NSMutableArray *covered=[NSMutableArray arrayWithObjects:side,cta,nil];
    if(compactOwn && handleLabel)[covered addObject:handleLabel];
    if(!compactOwn && textSource && textSource!=header && ![cta isDescendantOfView:textSource])[covered addObject:textSource];
    for(NSArray *pair in items)if(![covered containsObject:pair[0]])[covered addObject:pair[0]];
    if(main==header && title){
        UIView *labels=title.superview;
        BOOL group=compactOwn && labels!=header && labels.bounds.size.height<=100 && ![side isDescendantOfView:labels];
        [covered addObject:group?labels:title];
    }
    if(shortBio)[covered addObject:bio];
    [card cover:covered];
    [card render:own];
    if(header.subviews.lastObject!=card)[header bringSubviewToFront:card];
    return YES;
}
BOOL UTHasProfileCard(UIView *header){
    UIView *card=objc_getAssociatedObject(header,&utCardKey);
    return card && !card.hidden;
}
static void CLDApplySide(id comp, UIView *header) {
    if (!utHeaders) utHeaders = [NSHashTable weakObjectsHashTable];
    [utHeaders addObject:header];
    static char decorKey;
    CAShapeLayer *decor=objc_getAssociatedObject(header,&decorKey);
    if(!UTNothingProfile() && [CLDSettings.shared boolForKey:@"ut.profileShapes"]){
        if(!decor){
            decor=[CAShapeLayer layer];
            [header.layer insertSublayer:decor atIndex:0];
            objc_setAssociatedObject(header,&decorKey,decor,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        decor.hidden=NO;
        NSString *prefix=[NSString stringWithFormat:@"ut.decor.%ld.",CLDTheme.shared.winter?9L:(long)CLDTheme.shared.design];
        NSInteger form=[CLDSettings.shared integerForKey:[prefix stringByAppendingString:@"shape"]];
        NSInteger scale=[CLDSettings.shared integerForKey:[prefix stringByAppendingString:@"size"]];
        NSInteger hue=[CLDSettings.shared integerForKey:[prefix stringByAppendingString:@"tint"]];
        UIColor *ink=hue==1?UIColor.systemMintColor:hue==2?UIColor.systemPurpleColor:hue==3?UIColor.systemOrangeColor:CLDTheme.shared.accentBright;
        decor.fillColor=[ink colorWithAlphaComponent:.13].CGColor;
        CGFloat side=scale==1?78:scale==2?148:112;
        CGRect rect=CGRectMake(header.bounds.size.width-side-6,8,side,side);
        UIBezierPath *path=form==2?[UIBezierPath bezierPathWithOvalInRect:rect]:[CLDShapes sparkPathInRect:rect lobes:form==1?5:8 amplitude:form==1?.26:.14];
        [path appendPath:[CLDShapes sparkPathInRect:CGRectMake(6,MAX(0,header.bounds.size.height-side*.6),side*.55,side*.55) lobes:7 amplitude:.14]];
        decor.path=path.CGPath;
    }else decor.hidden=YES;
    NSInteger want = CLDLookOn() ? CLDAvatarSide() : 0;
    UIView *side = CLDSafeKV(comp, @"sideView"), *main = CLDSafeKV(comp, @"mainView");
    if (![side isKindOfClass:UIView.class] || ![main isKindOfClass:UIView.class] ||
        !side.superview || side.superview != main.superview || side.hidden || side.bounds.size.width < 20 ||
        side.bounds.size.width > header.bounds.size.width*.49 || main.bounds.size.width<40) {
        side = nil; main = nil;
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:header];
        for (int i=0; queue.count && i<160; i++) {
            UIView *v=queue.firstObject;
            [queue removeObjectAtIndex:0];
            if (v.hidden || v.alpha<.02) continue;
            NSString *n=NSStringFromClass(v.class);
            if (([n containsString:@"ProfileAvatar"] || [n containsString:@"TTKAvatarView"]) &&
                v.bounds.size.width>=44 && v.bounds.size.width<header.bounds.size.width*.48) {
                side=v;
                break;
            }
            [queue addObjectsFromArray:v.subviews];
        }
        if (!side) return;
        while (side.superview && side.superview != header && side.superview.bounds.size.width<=side.bounds.size.width+12)
            side=side.superview;
        for (UIView *peer in side.superview.subviews) {
            if (peer==side || !peer.userInteractionEnabled || peer.hidden || peer.bounds.size.width<90 || peer.bounds.size.width+side.bounds.size.width>side.superview.bounds.size.width+2) continue;
            if (fabs(peer.center.y-side.center.y) > MAX(peer.bounds.size.height,side.bounds.size.height)*.48) continue;
            if (!main || peer.bounds.size.width>main.bounds.size.width) main=peer;
        }
    }
    if (!side.superview || side.superview.bounds.size.width < 120) return;
    BOOL ownMono=UTNothingProfile() && [UTNameOwner(header) isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")];
    BOOL modern=UTPortraitEnabled();
    UTPortraitCard *card=objc_getAssociatedObject(header,&utCardKey);
    if(modern && comp && main){
        if(UTLayoutProfile(comp,header,side,main))return;
        // A separate statistics container is used in some external profiles.
        if(main.superview && main.superview!=header && UTLayoutProfile(comp,header,side,main.superview))return;
    }
    if(ownMono && UTLayoutProfile(comp,header,side,header))return;
    if(card && !card.hidden)[card reset];

    if(modern){UTShapeNativePortrait(UTPortraitImage(side),side);return;}
    if (!want) { UTMoveX(side,0); if (main) UTMoveX(main,0); return; }
    CGFloat W=side.superview.bounds.size.width, sw=side.bounds.size.width;
    CGFloat sx=UTNativeX(side);
    if (W < sw+35) return;
    CGFloat mw = main.bounds.size.width;

    CGFloat inset = MIN(16,MAX(0,(W-sw-mw-8)/2));
    CGFloat target = want==1 ? inset+sw/2 : W-inset-sw/2;
    UTMoveX(side,target-sx);
    if (main) {
        CGFloat mainTarget = want==1 ? W-inset-mw/2 : inset+mw/2;
        UTMoveX(main,mainTarget-UTNativeX(main));
    }
}

#pragma mark - bio plate and capsule buttons

static const void *kBioPlateKey = &kBioPlateKey;
static char utBaseBio;
static NSHashTable<UIView *> *utBars;
static void UTJoinBio(UIView *header, UIView *bar, UIView *base) {
    UIView *plate = objc_getAssociatedObject(header,kBioPlateKey);
    if (!plate || plate.hidden || !plate.window || header.window != bar.window || !base.superview) return;
    CGRect natural = [objc_getAssociatedObject(plate,&utBaseBio) CGRectValue];
    CGRect tab = [bar convertRect:bar.bounds toView:header];
    if (fabs(CGRectGetMidX(tab)-CGRectGetMidX(natural))>20) return;
    CGFloat gap = CGRectGetMinY(tab)-CGRectGetMaxY(natural);
    BOOL joined = !UTPortraitEnabled() && gap >= -6 && gap < 42 && CGRectGetMinY(tab) > natural.origin.y+12;
    if (joined) natural.size.height = CGRectGetMinY(tab)-natural.origin.y;
    plate.frame = natural;
    plate.layer.maskedCorners = joined ? (kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner) : 15;
    base.layer.maskedCorners = joined ? (kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner) : 15;
}
static char utTabBackground;
void UTProfileTabBackground(UIView *bar, UIView *base) {
    if (!utBars) utBars = [NSHashTable weakObjectsHashTable];
    [utBars addObject:bar];
    objc_setAssociatedObject(bar,&utTabBackground,base,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIView *header in utHeaders.allObjects) UTJoinBio(header,bar,base);
}
static const void *kBtnBgKey = &kBtnBgKey;

static BOOL CLDNeutral(UIColor *c, CGFloat *alphaOut) {
    if (!c) return NO;
    CGFloat h = 0, s = 0, b = 0, a = 0;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) {
        CGFloat w = 0;
        if (![c getWhite:&w alpha:&a]) return NO;
        s = 0;
    }
    if (alphaOut) *alphaOut = a;
    return a > 0.04 && s < 0.18;
}

// The view that paints a button's fill: the button itself, else a full-size child with a colour.
static UIView *CLDFillView(UIView *b) {
    if (b.backgroundColor && CGColorGetAlpha(b.backgroundColor.CGColor) > 0.04) return b;
    for (UIView *v in b.subviews) {
        if (fabs(v.bounds.size.width - b.bounds.size.width) > 2 || fabs(v.bounds.size.height - b.bounds.size.height) > 2) continue;
        if (v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.04) return v;
    }
    return nil;
}

// Forward only the event actually exposed by the original button. A different
// profile can change follow status or replace its buttons while the header is visible.

static UIImage *UTShareNodes(void){
    static UIImage *icon;static dispatch_once_t once;
    dispatch_once(&once,^{
        UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(26,26)];
        icon=[[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
            [UIColor.blackColor setStroke];
            UIBezierPath *path=[UIBezierPath bezierPath];
            [path moveToPoint:CGPointMake(7.5,11.5)];[path addLineToPoint:CGPointMake(18,6)];
            [path moveToPoint:CGPointMake(7.5,14.5)];[path addLineToPoint:CGPointMake(18,20)];
            for(NSValue *v in @[[NSValue valueWithCGPoint:CGPointMake(5,13)],[NSValue valueWithCGPoint:CGPointMake(20.5,4.5)],[NSValue valueWithCGPoint:CGPointMake(20.5,21.5)]]){
                CGPoint p=v.CGPointValue;
                [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(p.x-3,p.y-3,6,6)]];
            }
            path.lineWidth=2;[path stroke];
        }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    });
    return icon;
}
static NSString *UTActionLabel(UIControl *button){
    NSString *title=[button isKindOfClass:UIButton.class]?((UIButton *)button).currentTitle:nil;
    if(!title.length)title=UTProfileLabels(button).firstObject.text;
    return title.length?title:button.accessibilityLabel;
}
static UIImage *UTActionIcon(UIView *view){
    if([view isKindOfClass:UIButton.class] && ((UIButton *)view).currentImage)return ((UIButton *)view).currentImage;
    for(UIView *child in view.subviews){
        if(child.hidden)continue;
        if([child isKindOfClass:UIImageView.class] && ((UIImageView *)child).image)return ((UIImageView *)child).image;
        UIImage *nested=UTActionIcon(child);if(nested)return nested;
    }
    return nil;
}

static void CLDStyleButtons(UIView *container) {
    if (!container.window) return;
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:container];
    for (int n = 0; q.count && n < 200; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05 || v.tag==621901) continue;
        CGSize sz = v.bounds.size;
        if (v != container && [v isKindOfClass:UIControl.class] && sz.height >= 26 && sz.height <= 60 && sz.width >= 32) { [buttons addObject:v]; continue; }
        [q addObjectsFromArray:v.subviews];
    }
    if (!buttons.count || UTPortraitEnabled()) return;
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat xa = [a convertRect:a.bounds toView:nil].origin.x, xb = [b convertRect:b.bounds toView:nil].origin.x;
        return xa < xb ? NSOrderedAscending : xa > xb ? NSOrderedDescending : NSOrderedSame;
    }];

    BOOL on = CLDLookOn();
    UIColor *acc = CLDTheme.shared.accentBright;
    BOOL first = YES;
    for (UIView *b in buttons) {
        UIView *fill = CLDFillView(b) ?: b;
        NSDictionary *saved = objc_getAssociatedObject(b, kBtnBgKey);
        if (!on) {
            if (saved) {
                fill.backgroundColor = saved[@"c"] == NSNull.null ? nil : saved[@"c"];
                b.layer.cornerRadius = [saved[@"r"] doubleValue];
                objc_setAssociatedObject(b, kBtnBgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            continue;
        }
        CGFloat h = b.bounds.size.height;
        UIColor *cur = fill.backgroundColor;
        UIColor *mine = first ? [acc colorWithAlphaComponent:0.34] : [acc colorWithAlphaComponent:0.16];
        if (!saved) {
            // Only TikTok's grey buttons are recoloured; a coloured one («Подписаться» in red) keeps its colour.
            BOOL neutral = CLDNeutral(cur, NULL) || !cur;
            saved = @{ @"c": cur ?: (id)NSNull.null, @"r": @(b.layer.cornerRadius), @"n": @(neutral) };
            objc_setAssociatedObject(b, kBtnBgKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (cur && ![cur isEqual:mine] && !CLDNeutral(cur, NULL)) {
            // TikTok changed the button's own colour since (followed → «Подписан»): take that as its colour now.
            saved = @{ @"c": cur, @"r": saved[@"r"], @"n": @NO };
            objc_setAssociatedObject(b, kBtnBgKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if ([saved[@"n"] boolValue] && ![cur isEqual:mine]) fill.backgroundColor = mine;
        b.layer.cornerCurve = kCACornerCurveContinuous;
        b.layer.cornerRadius = h/2;
        if (fill != b) { fill.layer.cornerCurve = kCACornerCurveContinuous; fill.layer.cornerRadius = h / 2; }
        first = NO;
    }
}

// 2.1.13 (owner: «новый вид профиля как у эталон, прям такой же»; the owner's dump: the card started 12 pt above the bio and
// covered the counters). One card holds the bio and TikTok's chip row under it: from the bio's first line (after the
// «Изменить» · «Поделиться» row on your own profile) to the chips' foot, 12 pt from the screen's edges, 14 pt of padding,
// 24 pt corners, and never above the header's top block.
static void CLDBioPlate(id comp, UIView *header) {
    UIView *plate = objc_getAssociatedObject(header, kBioPlateKey);
    UIView *bio = CLDCompView(CLDSafeKV(comp, @"bioComponent"));
    UIView *adv = CLDCompView(CLDSafeKV(comp, @"advancedComponent"));
    if(UTPortraitEnabled()){
        plate.hidden=YES;
        if([adv.layer.mask.name isEqual:@"cld.chipsMask"])adv.layer.mask=nil;
        // Keep native link hit targets and attributes for multi-line biographies.
        if(bio && !bio.hidden && [bio isDescendantOfView:header]){
            bio.backgroundColor=UIColor.clearColor;
            for(UILabel *label in UTProfileLabels(bio)){
                if(label.font.pointSize>12.5)label.font=[label.font fontWithSize:12.5];
                label.backgroundColor=UIColor.clearColor;
            }
        }
        return;
    }
    if (!CLDLookOn() || !header.window) {
        plate.hidden = YES;
        if ([adv isKindOfClass:UIView.class] && [adv.layer.mask.name isEqualToString:@"cld.chipsMask"]) adv.layer.mask = nil;
        return;
    }
    UTPortraitCard *activeCard=objc_getAssociatedObject(header,&utCardKey);
    if(activeCard.bio==bio)bio=nil;
    // What the bio really shows: its visible content, not our buttons, not empty room.
    CGRect u = CGRectNull;
    for (UIView *part in @[bio ?: (UIView *)NSNull.null, adv ?: (UIView *)NSNull.null]) {
        if (![part isKindOfClass:UIView.class] || part.hidden || part.alpha < 0.05 || ![part isDescendantOfView:header]) continue;
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:part.subviews];
        for (int n = 0; q.count && n < 300; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (v.hidden || v.alpha < 0.05 || [NSStringFromClass(v.class) isEqualToString:@"CLDOwnButton"]) continue;
            BOOL leaf = [v isKindOfClass:UILabel.class] || [v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UIControl.class]
                     || [NSStringFromClass(v.class) hasPrefix:@"TTT"];
            if (leaf && v.bounds.size.width > 4 && v.bounds.size.height > 4) { u = CGRectUnion(u, [v convertRect:v.bounds toView:header]); continue; }
            [q addObjectsFromArray:v.subviews];
        }
    }
    if (CGRectIsNull(u) || u.size.height < 12) {
        plate.hidden = YES;
        if ([adv.layer.mask.name isEqualToString:@"cld.chipsMask"]) adv.layer.mask = nil;
        return;
    }
    // Size to the visible text and chips without translating TikTok's content.
    CGFloat W = header.bounds.size.width;
    CGFloat left = 10;
    CGFloat y = MAX(4, CGRectGetMinY(u)-10);
    UIView *cta = CLDCompView(CLDSafeKV(comp, @"ctaComponent"));
    if (cta && !cta.hidden && [cta isDescendantOfView:header]) {
        CGRect cr = [cta convertRect:cta.bounds toView:header];
        if (CGRectGetMaxY(cr) <= CGRectGetMinY(u))
            y = MIN(CGRectGetMinY(u), MAX(y,CGRectGetMaxY(cr)+6));
    }
    CGFloat bottom = MIN(header.bounds.size.height - 3, CGRectGetMaxY(u)+10);
    if (bottom-y<12 || W<80) { plate.hidden=YES; return; }
    CGRect f = CGRectMake(left,y,W-2*left,bottom-y);
    if (!plate) {
        plate = [UIView new];
        plate.userInteractionEnabled = NO;
        plate.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(header, kBioPlateKey, plate, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIView *under = bio && [bio isDescendantOfView:header] ? bio : adv;
    while (under && under.superview != header) under = under.superview;
    if (plate.superview != header || (under && [header.subviews indexOfObject:plate] > [header.subviews indexOfObject:under])) {
        [plate removeFromSuperview];
        if (under) [header insertSubview:plate belowSubview:under]; else [header insertSubview:plate atIndex:0];
    }
    BOOL dark = header.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
    plate.frame = f;
    plate.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    plate.layer.cornerRadius = MIN(UTCornerRadius(18), f.size.height*.42);
    UIColor *acc = CLDTheme.shared.accentBright;
    plate.backgroundColor = [acc colorWithAlphaComponent:UTPortraitEnabled()?.16:.10];
    if(UTPortraitEnabled())plate.layer.cornerRadius=MIN(26,f.size.height*.4);
    plate.layer.borderWidth = 0;
    objc_setAssociatedObject(plate,&utBaseBio,[NSValue valueWithCGRect:f],OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    plate.hidden = NO;
    for (UIView *bar in utBars.allObjects) UTJoinBio(header,bar,objc_getAssociatedObject(bar,&utTabBackground));
    // 2.1.62 (owner's photo: a black box behind «+ Добавить колледж»): a container of TikTok's in the card painted with the
    // page's own colour (opaque black / white) showed as a box on the card. Such page-coloured containers inside the card
    // become clear; their chips keep their own colour.
    {
        static const void *kClearedKey = &kClearedKey;
        NSMutableArray<UIView *> *q = [NSMutableArray array];
        for (UIView *part in @[bio ?: (UIView *)NSNull.null, adv ?: (UIView *)NSNull.null])
            if ([part isKindOfClass:UIView.class] && [part isDescendantOfView:header]) [q addObject:part];
        for (int n = 0; q.count && n < 400; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (v.hidden || [NSStringFromClass(v.class) hasPrefix:@"CLD"]) continue;
            [q addObjectsFromArray:v.subviews];
            UIColor *bg = v.backgroundColor;
            CGFloat w = 0, al = 0;
            if (!v.subviews.count || !bg || ![bg getWhite:&w alpha:&al] || al < 0.95) continue;
            if (!((dark && w < 0.06) || (!dark && w > 0.97))) continue;
            CGRect r = [v convertRect:v.bounds toView:header];
            if (!CGRectContainsRect(CGRectInset(f, -2, -2), r)) continue;
            v.backgroundColor = UIColor.clearColor;
            objc_setAssociatedObject(v, kClearedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    // 2.1.58 (owner's photo 2: «капсулы с тг, рекомендовано и т. д. при листании не должны выходить за капсулу»): the row of
    // chips (TikTok's own list, wider than the card) is cut at the card's sides, 10 pt in, like icons scrolled under a
    // folder's edge. The mask is on the component's container, which does not scroll.
    if ([adv isKindOfClass:UIView.class] && [adv isDescendantOfView:header]) {
        CGRect inAdv = [header convertRect:f toView:adv];
        CALayer *m = adv.layer.mask;
        if (![m.name isEqualToString:@"cld.chipsMask"]) {
            m = [CALayer layer];
            m.name = @"cld.chipsMask";
            m.backgroundColor = UIColor.blackColor.CGColor;
            m.cornerCurve = kCACornerCurveContinuous;
            adv.layer.mask = m;
        }
        // 2.1.61 (owner: «капсулы должны обрезаться чётко по капсуле описания, а не раньше»): exactly the card, its round
        // corners too (it was 10 pt inside its sides).
        CGRect mf = inAdv;
        if (!CGRectEqualToRect(m.frame, mf) || m.cornerRadius != plate.layer.cornerRadius) {
            [CATransaction begin]; [CATransaction setDisableActions:YES];
            m.frame = mf; m.cornerRadius = plate.layer.cornerRadius;
            [CATransaction commit];
        }
    }
}

static void CLDLookApply(id comp) {
    @try {
        UIView *header = CLDCompView(comp);
        if (!header) return;
        CLDApplySide(comp,header);
        CLDHeaderParts *p = objc_getAssociatedObject(header, kPartsKey);
        if (!p) { p = [CLDHeaderParts new]; objc_setAssociatedObject(header, kPartsKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        p.comp = comp;
        CLDBioPlate(comp, header);
        UIView *cta = CLDCompView(CLDSafeKV(comp, @"ctaComponent"));
        UIView *box = CLDSafeKV(CLDSafeKV(comp, @"ctaComponent"), @"containerView");
        if ([box isKindOfClass:UIView.class]) cta = box;
        if (cta) CLDStyleButtons(cta);
    } @catch (__unused NSException *e) {}
}

%group UTMetrics
%hook TTKProfileUserRelationInfoItemComponent
- (void)updateUI {
    %orig;
    UTRegisterMetric(self);
}
%end
%hook TTKProfileExternalUserRelationInfoFollowerComponent
- (void)updateUI {
    %orig;
    UTRegisterMetric(self);
}
%end
%hook TTKProfileExternalUserRelationInfoFollowingComponent
- (void)updateUI {
    %orig;
    UTRegisterMetric(self);
}
%end
%hook TTKProfileExternalUserRelationInfoLikeComponent
- (void)updateUI {
    %orig;
    UTRegisterMetric(self);
}
%end
%end

%group Look
%hook TTKProfileHeaderViewComponent
- (void)updateUI {
    %orig;
    UIView *header = CLDCompView(self);
    if (!header) return;
    CLDHeaderParts *parts = objc_getAssociatedObject(header,kPartsKey);
    if (!parts) {
        parts = [CLDHeaderParts new];
        objc_setAssociatedObject(header,kPartsKey,parts,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    parts.comp = self;
    CLDLookApply(self);
    [header setNeedsLayout];
    if(UTPortraitEnabled()){
        // Avatar fetches can complete without invalidating the header's layout.
        static char revisionKey;
        NSObject *revision=[NSObject new];
        objc_setAssociatedObject(header,&revisionKey,revision,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        __weak UIView *weakHeader=header;
        for(NSNumber *delay in @[@.28,@1.2,@4.5,@12]){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
                UIView *view=weakHeader;
                if(view.window && objc_getAssociatedObject(view,&revisionKey)==revision)[view setNeedsLayout];
            });
        }
    }
}
%end

%end
%group UTHeader
%hook TTKProfileHeaderView

- (void)layoutSubviews {
    %orig;
    CLDHeaderParts *p = objc_getAssociatedObject(self, kPartsKey);
    if (p.comp) CLDLookApply(p.comp);
    else CLDApplySide(nil,(UIView *)self);
}
%end

%end
// TikTok reflows the nested container independently after loading avatar and metrics.
static void UTReapplySide(UIView *container) {
    if (!container.window) return;
    UIView *header = container;
    while (header && ![header isKindOfClass:NSClassFromString(@"TTKProfileHeaderView")])
        header = header.superview;
    id comp = CLDProfileHeaderComponent(header);
    [UIView performWithoutAnimation:^{
        CLDApplySide(comp,header ?: container);
    }];
}
%group UTPosition
%hook TTKProfileHeaderTopContainerView
- (void)layoutSubviews {
    %orig;
    UTReapplySide((UIView *)self);
}
- (void)updateFrame:(CGRect)frame isForce:(BOOL)force {
    %orig;
    UTReapplySide((UIView *)self);
}
%end
%end
%group UTButtons
%hook TTKProfileCTAComponent
- (CGFloat)topPadding {
    CGFloat native=%orig;
    return native+(UTPortraitEnabled()?MAX(32,MIN(281,UIScreen.mainScreen.bounds.size.width*.544)-148):0);
}
- (void)p_relayoutItems {
    %orig;
    @try {
        UIView *box = CLDSafeKV(self, @"containerView");
        if ([box isKindOfClass:UIView.class]) CLDStyleButtons(box);
    } @catch (__unused NSException *e) {}
}
%end
%end

#pragma mark - the grid under the header (always on)

static const void *kGridFixKey = &kGridFixKey;   // NSMutableDictionary {added, tries, before, off}

static UIView *CLDFindClass(UIView *root, NSString *name, int depth) {
    Class c = NSClassFromString(name);
    if (!c) return nil;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:root];
    for (int d = 0; d < depth && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) { if ([v isKindOfClass:c]) return v; [next addObjectsFromArray:v.subviews]; }
        level = next;
    }
    return nil;
}

static UIScrollView *CLDTabScroll(UIViewController *tab) {
    if (!tab.isViewLoaded) return nil;
    UIScrollView *best = nil;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:tab.view];
    for (int n = 0; q.count && n < 120; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden) continue;
        if ([v isKindOfClass:UICollectionView.class] && v.bounds.size.height >= 300) {
            if (!best || v.bounds.size.height > best.bounds.size.height) best = (UIScrollView *)v;
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return best;
}

static void CLDGridGuard(UIViewController *vc) {
    if (!vc.isViewLoaded || !vc.view.window) return;
    UIView *container = CLDFindClass(vc.view, @"TTKProfileHeaderTopContainerView", 9);
    if (!container || container.hidden) return;
    UIWindow *win = vc.view.window;
    if (container.bounds.size.height > win.bounds.size.height * 0.9) return;   // not a header-sized view
    id tab = CLDSafeKV(container, @"currentViewController");
    if (![tab isKindOfClass:UIViewController.class]) return;
    UIScrollView *sv = CLDTabScroll(tab);
    if (!sv || !sv.window || [container isDescendantOfView:sv]) return;
    NSMutableDictionary *st = objc_getAssociatedObject(sv, kGridFixKey);
    if ([st[@"off"] boolValue]) return;
    if (sv.isDragging || sv.isDecelerating || sv.isTracking) return;
    CGFloat top = -sv.adjustedContentInset.top;
    if (fabs(sv.contentOffset.y - top) > 1) return;   // only at rest at the top: then the header is in its own place
    CGFloat headerBottom = CGRectGetMaxY([container convertRect:container.bounds toView:nil]);
    CGFloat contentTop = [sv convertPoint:CGPointZero toView:nil].y;
    CGFloat diff = headerBottom - contentTop;
    if (!st) { st = [NSMutableDictionary dictionary]; objc_setAssociatedObject(sv, kGridFixKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    CGFloat added = [st[@"added"] doubleValue];
    NSInteger tries = [st[@"tries"] integerValue];
    if (st[@"before"] && diff > 12 && diff >= [st[@"before"] doubleValue] - 2) {
        // The last raise did not help (the header moved down with the grid): take it back, never again here.
        UIEdgeInsets in = sv.contentInset; in.top -= added; sv.contentInset = in;
        sv.contentOffset = CGPointMake(sv.contentOffset.x, -sv.adjustedContentInset.top);
        st[@"off"] = @YES; st[@"added"] = @0;
        CLDLog(@"profile grid: raising the inset did not help (%.0f pt), taken back", diff);
        return;
    }
    [st removeObjectForKey:@"before"];
    if (diff <= 12 || diff > 420 || tries >= 4) return;
    UIEdgeInsets in = sv.contentInset;
    in.top += diff;
    sv.contentInset = in;
    sv.contentOffset = CGPointMake(sv.contentOffset.x, -sv.adjustedContentInset.top);
    st[@"added"] = @(added + diff);
    st[@"tries"] = @(tries + 1);
    st[@"before"] = @(diff);
    CLDLog(@"profile grid: the first row was %.0f pt under the header, inset raised", diff);
}

static void CLDGridGuardSoon(UIViewController *vc) {
    UIView *header = CLDFindClass(vc.view,@"TTKProfileHeaderView",12);
    if (header) UTReapplySide(header);
    else {
        UIView *container = CLDFindClass(vc.view,@"TTKProfileHeaderTopContainerView",9);
        if (container) CLDApplySide(nil,container);
    }
    __weak UIViewController *w = vc;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try { if (w) CLDGridGuard(w); } @catch (__unused NSException *e) {}
    });
}

static char UTGradientKey;
static NSHashTable<UILabel *> *UTNames;
#import "UnityTokPalette.h"
#import "UnityTokMotion.h"
@interface UnityTokNameInk : UIView <UnityTokMotionTarget>
@property(nonatomic,strong) UILabel *stencil;
@property(nonatomic,copy) NSArray *signature;
@property(nonatomic) CGPoint fromPoint;
@property(nonatomic) CGPoint toPoint;
@property(nonatomic) double period;
@end
@implementation UnityTokNameInk
+ (Class)layerClass{return CAGradientLayer.class;}
- (instancetype)initWithFrame:(CGRect)frame{
    if((self=[super initWithFrame:frame])){
        self.userInteractionEnabled=NO;self.accessibilityElementsHidden=YES;
        _stencil=[UILabel new];self.maskView=_stencil;
        self.layer.name=@"cld.UnityTok.name";
        self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    }
    return self;
}
- (void)layoutSubviews{[super layoutSubviews];self.stencil.frame=self.bounds;}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [UnityTokMotion observe:self active:self.window && self.period>0];
}
- (void)unityTokFrame:(CFTimeInterval)time {
    // Two matching periods slide one full cycle without a seam.
    CGFloat phase=self.period>0 ? fmod(time,self.period)/self.period-1 : 0;
    CGPoint delta=CGPointMake(_toPoint.x-_fromPoint.x,_toPoint.y-_fromPoint.y);
    CAGradientLayer *layer=(CAGradientLayer *)self.layer;
    layer.startPoint=CGPointMake(_fromPoint.x+phase*delta.x,_fromPoint.y+phase*delta.y);
    CGFloat end=phase+(self.period>0?2:1);
    layer.endPoint=CGPointMake(_fromPoint.x+end*delta.x,_fromPoint.y+end*delta.y);
}
@end

static void UTStyleLabel(UILabel *label,BOOL own){
    CLDSettings *s=CLDSettings.shared;
    UnityTokNameInk *ink=objc_getAssociatedObject(label,&UTGradientKey);
    if(![s boolForKey:@"profile.gradient"] || (!own && ![s boolForKey:@"profile.gradientOthers"]) ||
       !label.text.length){
        [ink removeFromSuperview];objc_setAssociatedObject(label,&UTGradientKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);return;
    }
    if(!ink){
        ink=[[UnityTokNameInk alloc]initWithFrame:label.bounds];
        objc_setAssociatedObject(label,&UTGradientKey,ink,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [label addSubview:ink];
    }
    if(ink.superview!=label)[label addSubview:ink];
    ink.frame=label.bounds;
    ink.stencil.frame=ink.bounds;
    UILabel *mask=ink.stencil;
    mask.font=label.font;mask.textAlignment=label.textAlignment;mask.numberOfLines=label.numberOfLines;
    mask.lineBreakMode=label.lineBreakMode;mask.adjustsFontSizeToFitWidth=label.adjustsFontSizeToFitWidth;
    mask.minimumScaleFactor=label.minimumScaleFactor;mask.baselineAdjustment=label.baselineAdjustment;
    if(label.attributedText.length)mask.attributedText=label.attributedText;else mask.text=label.text;
    NSArray *colors=UnityTokPalette([s integerForKey:@"profile.gradientTone"]);
    NSInteger direction=[s integerForKey:@"profile.flowDirection"];
    NSInteger speed=[s integerForKey:@"profile.flowSpeed"];
    BOOL still=CLDPerfMode() || [s boolForKey:@"profile.flowStatic"];
    NSArray *signature=@[colors,@(direction),@(speed),@(still)];
    if([ink.signature isEqual:signature])return;
    ink.signature=signature;
    CAGradientLayer *layer=(CAGradientLayer *)ink.layer;
    ink.fromPoint=direction==1?CGPointMake(1,.5):direction==2?CGPointZero:direction==3?CGPointMake(.5,0):CGPointMake(0,.5);
    ink.toPoint=CGPointMake(1-ink.fromPoint.x,1-ink.fromPoint.y);
    ink.period=still?0:(speed==1?6:speed==2?1.8:3.4);
    [CATransaction begin];[CATransaction setDisableActions:YES];
    layer.colors=still?colors:@[colors[0],colors[1],colors[2],colors[0],colors[1],colors[2],colors[0]];
    [ink unityTokFrame:CACurrentMediaTime()];
    [CATransaction commit];
    [UnityTokMotion observe:ink active:ink.window && !still];
}
static UIViewController *UTNameOwner(UIView *view){
    for(UIResponder *r=view;r;r=r.nextResponder){
        if([r isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")] ||
           [r isKindOfClass:NSClassFromString(@"TTKProfileOtherViewController")])return (UIViewController *)r;
    }
    return nil;
}
static void UTMarkName(UILabel *label){
    if(![label isKindOfClass:UILabel.class] || !label.text.length)return;
    if(!UTNames)UTNames=[NSHashTable weakObjectsHashTable];
    [UTNames addObject:label];
    UIViewController *owner=UTNameOwner(label);
    if(owner)UTStyleLabel(label,[owner isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")]);
}
static void UTMatchName(UIView *view,NSString *name,int depth){
    if(!view || depth>12 || [view isKindOfClass:UnityTokNameInk.class] || [view isKindOfClass:UICollectionView.class] || [view isKindOfClass:UITableView.class])return;
    if([view isKindOfClass:UILabel.class]){
        UILabel *label=(UILabel *)view;
        if([label.text isEqualToString:name])UTMarkName(label);
        return;
    }
    for(UIView *child in view.subviews)UTMatchName(child,name,depth+1);
}
static void UTUpdateName(id component,BOOL handle){
    __weak id weak=component;
    dispatch_async(dispatch_get_main_queue(),^{
        id c=weak;if(!c)return;
        id label=CLDSafeKV(c,handle?@"userNameLabel":@"otherPageNameLabel");
        if([label isKindOfClass:UILabel.class])UTMarkName(label);
        if(handle)return;
        id name=CLDSafeKV(c,@"p_getNickname");
        if(![name isKindOfClass:NSString.class] || ![name length])return;
        id root=CLDSafeKV(c,@"customView");
        if([root isKindOfClass:UIView.class])UTMatchName(root,name,0);
        id common=CLDSafeKV(c,@"common");
        id owner=CLDSafeKV(common,@"viewController");
        if([owner isKindOfClass:UIViewController.class]){
            UTMatchName([owner viewIfLoaded],name,0);
            UTMatchName([owner navigationItem].titleView,name,0);
        }
    });
}
%group UTNameDisplay
%hook TTKProfileExternalInfoAccountNickNameComponent
- (void)updateUI { %orig; UTUpdateName(self,NO); }
%end
%end
%group UTNameUser
%hook TTKProfileExternalInfoUserNameComponent
- (void)updateUI { %orig; UTUpdateName(self,YES); }
%end
%end
%group UTNameNavigation
%hook TTKProfileNickNameComponent
- (void)updateUI { %orig; UTUpdateName(self,NO); }
- (void)updateUIAfterNavbarLayout { %orig; UTUpdateName(self,NO); }
%end
%end
static void UTFindOwnLabels(UIView *view,NSString *name,NSString *handle,int depth){
    if(depth>10 || [view isKindOfClass:UnityTokNameInk.class] || [view isKindOfClass:UICollectionView.class] || [view isKindOfClass:UITableView.class])return;
    if([view isKindOfClass:UILabel.class]){
        UILabel *label=(UILabel *)view;
        if(![UTNames containsObject:label] && ([label.text isEqualToString:name] || [label.text isEqualToString:handle]))UTMarkName(label);
        return;
    }
    for(UIView *child in view.subviews)UTFindOwnLabels(child,name,handle,depth+1);
}
static void UTRefreshNames(UIViewController *owner){
    if(owner && [CLDSettings.shared boolForKey:@"profile.gradient"] && [owner isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")]){
        id user=CLDSafeKV(owner,@"user");
        NSString *name=CLDSafeKV(user,@"nickname"),*uid=CLDSafeKV(user,@"uniqueID");
        if([name isKindOfClass:NSString.class] && name.length){
            NSString *handle=[uid isKindOfClass:NSString.class] && uid.length?[@"@" stringByAppendingString:uid]:nil;
            UTFindOwnLabels(owner.view,name,handle,0);
        }
    }
    for(UILabel *label in UTNames.allObjects){
        UIViewController *vc=UTNameOwner(label);
        if(vc && (!owner || owner==vc))UTStyleLabel(label,[vc isKindOfClass:NSClassFromString(@"TTKProfileHomeViewController")]);
    }
}
static void UTRefreshOwnProfile(UIViewController *owner){
    if(!owner.viewIfLoaded.window)return;
    UIView *header=CLDFindClass(owner.view,@"TTKProfileHeaderView",12) ?:
                   CLDFindClass(owner.view,@"TTKProfileHeaderAdaptorView",12) ?:
                   CLDFindClass(owner.view,@"TTKProfileHeaderTopContainerView",12);
    if(!header || objc_getAssociatedObject(header,&utOwnBusy))return;
    if(!UTNothingProfile())return;
    objc_setAssociatedObject(header,&utOwnBusy,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
        UIView *avatar=CLDFindClass(header,@"TTKProfileAvatarContainerView",9) ?:
                       CLDFindClass(header,@"TTKProfileAvatarSectionView",9) ?:
                       CLDFindClass(header,@"TTKAvatarView",9);
        if(!UTHasProfileCard(header) && UTNothingProfile() && avatar)
            UTLayoutProfile(CLDProfileHeaderComponent(header),header,avatar,header);

    } @finally {
        objc_setAssociatedObject(header,&utOwnBusy,nil,OBJC_ASSOCIATION_ASSIGN);
    }
}
%group Grid
%hook TTKProfileHomeViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *owner=(UIViewController *)self;
    UTRefreshNames(owner);CLDGridGuardSoon(owner);
    UTRefreshOwnProfile(owner);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if(!UTNothingProfile())return;
    __weak UIViewController *owner=(UIViewController *)self;
    for(NSNumber *delay in @[@.12,@.65,@2.0]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            if(owner.viewIfLoaded.window)UTRefreshOwnProfile(owner);
        });
    }
}
%end
%hook TTKProfileOtherViewController
- (void)viewDidLayoutSubviews { %orig; UTRefreshNames((UIViewController *)self); CLDGridGuardSoon((UIViewController *)self); }
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    if(class_getInstanceMethod(NSClassFromString(@"TTKProfileExternalInfoAccountNickNameComponent"),@selector(updateUI))){ %init(UTNameDisplay); }
    if(class_getInstanceMethod(NSClassFromString(@"TTKProfileExternalInfoUserNameComponent"),@selector(updateUI))){ %init(UTNameUser); }
    if(class_getInstanceMethod(NSClassFromString(@"TTKProfileNickNameComponent"),NSSelectorFromString(@"updateUIAfterNavbarLayout"))){ %init(UTNameNavigation); }
    if (class_getInstanceMethod(NSClassFromString(@"TTKProfileUserRelationInfoItemComponent"),@selector(updateUI)) &&
        NSClassFromString(@"TTKProfileExternalUserRelationInfoFollowerComponent") &&
        NSClassFromString(@"TTKProfileExternalUserRelationInfoFollowingComponent") &&
        NSClassFromString(@"TTKProfileExternalUserRelationInfoLikeComponent")) { %init(UTMetrics); }
    if (class_getInstanceMethod(NSClassFromString(@"TTKProfileHeaderViewComponent"), @selector(updateUI))) { %init(Look); }
    if (NSClassFromString(@"TTKProfileHeaderTopContainerView")) { %init(UTPosition); }
    if (NSClassFromString(@"TTKProfileHeaderView")) { %init(UTHeader); }
    if (class_getInstanceMethod(NSClassFromString(@"TTKProfileCTAComponent"), NSSelectorFromString(@"p_relayoutItems"))) { %init(UTButtons); }
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
        UTRefreshNames(nil);
        for (UIView *header in utHeaders.allObjects) [header setNeedsLayout];
    }];
    if (NSClassFromString(@"TTKProfileHomeViewController") && NSClassFromString(@"TTKProfileOtherViewController")) %init(Grid);
}
