// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// «Новый вид чатов» (always on since 2.1.6, owner: «убери переключатель… он должен быть всегда включён»; 2.1.4, owner: «чаты должны выглядеть точно так же, как на фото 9» —
// Material You: a deep accent-toned page, the back button in a tonal circle, call / menu in tonal rounded squares,
// «Написать…» as a pill, round tonal buttons around it). TikTok's chat screen (AWEIMMessageListViewController) is
// restyled on its own layout passes, by what things ARE (a text input at the bottom, small buttons in the header,
// message bubbles) — TikTok's layout, hit areas and behaviour stay as they are. Switching it off gives every changed
// view its colour / corners back.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDLogger.h"
#import "CLDGlassPlate.h"

static BOOL CLDChatLookOn(void) {
    CLDDesign design=CLDTheme.shared.design;
    if(design==CLDDesignNothing || design==CLDDesignExpressive)return YES;
    return ![[CLDSettings.shared objectForKey:@"inbox.m3"] isEqual:@NO]; }
static const void *kSavedKey = &kSavedKey;
static const void *kMaskKey = &kMaskKey;   // our corner mask of a header button
static const CGFloat kHeadPlate = 38;      // 2.1.48: the header buttons' plates, a little under TikTok's 44-46 pt buttons

static void CLDRestyle(UIView *v, UIColor *bg, CGFloat radius) {
    if (!objc_getAssociatedObject(v, kSavedKey))
        objc_setAssociatedObject(v, kSavedKey, @[v.backgroundColor ?: (id)NSNull.null, @(v.layer.cornerRadius), @(v.layer.masksToBounds)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (bg && ![v.backgroundColor isEqual:bg]) v.backgroundColor = bg;
    if (fabs(v.layer.cornerRadius - radius) > 0.5) { v.layer.cornerRadius = radius; v.layer.cornerCurve = kCACornerCurveContinuous; }
}
__attribute__((unused)) static void CLDRestore(UIView *root) {   // the look is always on (2.1.6); kept for switching it off
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    for (int k = 0; q.count && k < 600; k++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        NSArray *s = objc_getAssociatedObject(v, kSavedKey);
        if (s) {
            v.backgroundColor = s[0] == NSNull.null ? nil : s[0];
            v.layer.cornerRadius = [s[1] doubleValue];
            v.layer.masksToBounds = [s[2] boolValue];
            objc_setAssociatedObject(v, kSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (v.layer.mask && v.layer.mask == objc_getAssociatedObject(v, kMaskKey)) v.layer.mask = nil;
        }
        [q addObjectsFromArray:v.subviews];
    }
}

// 2.1.10 (owner, photo 3 of 23.11): call and menu in the header are one connected group (outer corners round, inner
// ones nearly square), the buttons round the input are tonal circles, TikTok's quick replies above the input are
// rounded tonal chips.
static UIBezierPath *CLDCornerPath(CGRect r, CGFloat tl, CGFloat tr, CGFloat br, CGFloat bl) {
    CGFloat m = MIN(r.size.width, r.size.height) / 2;
    tl = MIN(tl, m); tr = MIN(tr, m); br = MIN(br, m); bl = MIN(bl, m);
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(CGRectGetMinX(r) + tl, CGRectGetMinY(r))];
    [p addLineToPoint:CGPointMake(CGRectGetMaxX(r) - tr, CGRectGetMinY(r))];
    [p addArcWithCenter:CGPointMake(CGRectGetMaxX(r) - tr, CGRectGetMinY(r) + tr) radius:tr startAngle:-M_PI_2 endAngle:0 clockwise:YES];
    [p addLineToPoint:CGPointMake(CGRectGetMaxX(r), CGRectGetMaxY(r) - br)];
    [p addArcWithCenter:CGPointMake(CGRectGetMaxX(r) - br, CGRectGetMaxY(r) - br) radius:br startAngle:0 endAngle:M_PI_2 clockwise:YES];
    [p addLineToPoint:CGPointMake(CGRectGetMinX(r) + bl, CGRectGetMaxY(r))];
    [p addArcWithCenter:CGPointMake(CGRectGetMinX(r) + bl, CGRectGetMaxY(r) - bl) radius:bl startAngle:M_PI_2 endAngle:M_PI clockwise:YES];
    [p addLineToPoint:CGPointMake(CGRectGetMinX(r), CGRectGetMinY(r) + tl)];
    [p addArcWithCenter:CGPointMake(CGRectGetMinX(r) + tl, CGRectGetMinY(r) + tl) radius:tl startAngle:M_PI endAngle:-M_PI_2 clockwise:YES];
    [p closePath];
    return p;
}
// 2.1.48 (owner: «кнопки чуть меньше»): the plate is drawn inside the button (`r`), the button keeps its size and hit area.
static void CLDGroupMask(UIView *v, CGRect r, CGFloat tl, CGFloat tr, CGFloat br, CGFloat bl) {
    CAShapeLayer *m = objc_getAssociatedObject(v, kMaskKey);
    if (v.layer.mask && v.layer.mask != m) return;   // TikTok's own mask stays
    if (!m) { m = [CAShapeLayer layer]; objc_setAssociatedObject(v, kMaskKey, m, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    m.frame = v.bounds;
    m.path = CLDCornerPath(r, tl, tr, br, bl).CGPath;
    if (v.layer.mask != m) v.layer.mask = m;
    [CATransaction commit];
}

// 2.1.48 (owner: «новый вид чатов сделай и под ликвид глас»): with the Liquid Glass design every surface of the chat look is
// the tab bar's glass (CLDGlassPlate, one shared capture for the whole chat) instead of a tonal fill. `r` is in the host's
// bounds; `shape` (or a radius) is the plate's outline. Nil host / not glass: the plate goes.
static const void *kGlassPlateKey = &kGlassPlateKey;
static void CLDChatGlass(UIView *host, BOOL on, CGRect r, UIBezierPath *shape, CGFloat radius, BOOL lightUI) {
    CLDGlassPlate *g = objc_getAssociatedObject(host, kGlassPlateKey);
    if (!on) {
        if (g) { [g removeFromSuperview]; objc_setAssociatedObject(host, kGlassPlateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return;
    }
    if (!g) {
        g = [[CLDGlassPlate alloc] initWithGroup:@"cld.chat.glass"];
        objc_setAssociatedObject(host, kGlassPlateKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (g.superview != host) [host insertSubview:g atIndex:0];
    else if (host.subviews.firstObject != g) [host sendSubviewToBack:g];
    if (!CGRectEqualToRect(g.frame, r)) g.frame = r;
    g.lightUI = lightUI;
    if (shape) {
        UIBezierPath *p = [shape copy];
        [p applyTransform:CGAffineTransformMakeTranslation(-r.origin.x, -r.origin.y)];
        g.shape = p;
    } else { g.shape = nil; g.radius = radius; }
}

// 2.1.14 (owner: «новый вид чатов не работает, кнопки интерфейса должны быть как на фото»; the photo is the reference's chat).
// TikTok 47.8 draws its own round plate inside each header button (a view of the button's size, black at 50 %), over
// the button's own background: the mod's colour was under it. Such plates are cleared (and given back when the look
// goes) and the button wears the colour itself.
static void CLDClearPlates(UIView *b) {
    CGSize bs = b.bounds.size;
    for (UIView *s in b.subviews) {
        if ([s isKindOfClass:UIImageView.class] || [s isKindOfClass:UILabel.class] || s.hidden) continue;
        if (!s.backgroundColor || CGColorGetAlpha(s.backgroundColor.CGColor) < 0.05) continue;
        if (fabs(s.bounds.size.width - bs.width) > 6 || fabs(s.bounds.size.height - bs.height) > 6) continue;
        CLDRestyle(s, UIColor.clearColor, s.layer.cornerRadius);
    }
}

// A sticker or a picture message: an image view of 60 pt or more inside.
static BOOL CLDHoldsPicture(UIView *v, int depth) {
    for (UIView *c in v.subviews) {
        if ([c isKindOfClass:UIImageView.class] && c.bounds.size.width >= 60 && c.bounds.size.height >= 60) return YES;
        if (depth > 0 && CLDHoldsPicture(c, depth - 1)) return YES;
    }
    return NO;
}
// Decorate only the text plate. TikTok retains message rendering, attachments,
// spoiler masks, attributed links, reactions and all hit targets.
static char utTextPlate,utPlateOwner;
static void UTRestoreTextPlate(UIView *cell){
    UIView *plate=objc_getAssociatedObject(cell,&utTextPlate);
    if(!plate)return;
    NSArray *state=objc_getAssociatedObject(plate,&utPlateOwner);
    if(state && [plate isDescendantOfView:cell]){
        if([plate.backgroundColor isEqual:state[0]])plate.backgroundColor=state[1]==NSNull.null?nil:state[1];
        plate.layer.cornerRadius=[state[2] doubleValue];
        plate.layer.maskedCorners=[state[3] unsignedIntegerValue];
        plate.layer.borderWidth=[state[4] doubleValue];
        plate.layer.borderColor=state[5]==NSNull.null?nil:((UIColor *)state[5]).CGColor;
    }
    objc_setAssociatedObject(plate,&utPlateOwner,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(cell,&utTextPlate,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void UTStyleTextMessage(UIView *cell){
    if(!cell.window)return;
    CLDTheme *theme=CLDTheme.shared;
    BOOL mono=theme.design==CLDDesignNothing;
    if(!mono && theme.design!=CLDDesignExpressive){UTRestoreTextPlate(cell);return;}
    CGFloat width=cell.window.bounds.size.width;
    UIView *body=nil,*plate=nil;UIColor *ink=nil;
    CGFloat best=0;
    NSMutableArray *q=[NSMutableArray arrayWithObject:cell];
    for(NSUInteger i=0;i<q.count && i<100;i++){
        UIView *v=q[i];
        if(v.hidden || v.alpha<.05)continue;
        NSString *name=NSStringFromClass(v.class);
        if([name containsString:@"Quote"] || [name containsString:@"Reaction"] ||
           [name containsString:@"Accessory"] || [name containsString:@"UnderBubble"] ||
           [name containsString:@"AboveBubble"] || [name containsString:@"Translation"])continue;
        if([v isKindOfClass:UILabel.class] || [v isKindOfClass:UITextView.class]){
            UILabel *label=(UILabel *)v;
            CGFloat score=v.bounds.size.width*v.bounds.size.height;
            if(label.text.length && label.font.pointSize>=13 && score>best){
                best=score;body=v;
                ink=label.attributedText.length?[label.attributedText attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:nil]:nil;
                if(![ink isKindOfClass:UIColor.class])ink=label.textColor;
            }
        }else [q addObjectsFromArray:v.subviews];
    }
    for(UIView *v=body;v && v!=cell && [v isDescendantOfView:cell];v=v.superview){
        if(v.bounds.size.width>width*.90)break;
        if(v.bounds.size.height>=27 && v.bounds.size.width>=30 &&
           ((v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor)>.1) ||
            [NSStringFromClass(v.class) containsString:@"Bubble"])){plate=v;break;}
    }
    UIView *old=objc_getAssociatedObject(cell,&utTextPlate);
    if(old && old!=plate)UTRestoreTextPlate(cell);
    if(!plate || !ink || plate.layer.mask || CLDHoldsPicture(plate,3)){
        if(old)UTRestoreTextPlate(cell);
        return;
    }
    CGRect rect=[plate convertRect:plate.bounds toView:cell.window];
    BOOL sent=CGRectGetMidX(rect)>width*.5;
    CGFloat r=0,g=0,b=0,a=1;
    if(![[ink resolvedColorWithTraitCollection:cell.traitCollection] getRed:&r green:&g blue:&b alpha:&a])return;
    BOOL lightInk=.299*r+.587*g+.114*b>.55;
    CGFloat base=lightInk?(sent?.205:.135):(sent?.855:.937);
    CGFloat mix=mono?0:(sent?(lightInk?.23:.32):.065);
    [theme.accentBright getRed:&r green:&g blue:&b alpha:&a];
    UIColor *fill=[UIColor colorWithRed:base+(r-base)*mix green:base+(g-base)*mix blue:base+(b-base)*mix alpha:1];
    NSArray *saved=objc_getAssociatedObject(plate,&utPlateOwner);
    if(!saved || ![plate.backgroundColor isEqual:saved[0]]){
        UIColor *border=plate.layer.borderColor?[UIColor colorWithCGColor:plate.layer.borderColor]:nil;
        saved=@[fill,plate.backgroundColor?:(id)NSNull.null,@(plate.layer.cornerRadius),@(plate.layer.maskedCorners),@(plate.layer.borderWidth),border?:(id)NSNull.null];
    }else if(![saved[0] isEqual:fill]){
        NSMutableArray *updated=[saved mutableCopy];updated[0]=fill;saved=updated;
    }
    objc_setAssociatedObject(plate,&utPlateOwner,saved,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(cell,&utTextPlate,plate,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(![plate.backgroundColor isEqual:fill])plate.backgroundColor=fill;
    plate.layer.cornerRadius=MIN(plate.bounds.size.height*.5,mono?13:24);
    plate.layer.maskedCorners=kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner|
        (mono?(kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner):(sent?kCALayerMinXMaxYCorner:kCALayerMaxXMaxYCorner));
    plate.layer.borderWidth=mono?.65:0;
    plate.layer.borderColor=[ink colorWithAlphaComponent:.15].CGColor;
}

static void CLDChatLookApply(UIViewController *vc) {
    UIView *root = vc.view;
    if (!root.window) return;
    CLDTheme *t = CLDTheme.shared;
    BOOL dark = root.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    // 2.1.16 (owner: «новый вид чатов работает, но сделай элементы менее прозрачными»): solid surfaces, the accent mixed in
    CGFloat ar = 0, ag = 0, ab = 0, aa = 1;
    [t.accentBright getRed:&ar green:&ag blue:&ab alpha:&aa];
    CGFloat sv = dark ? 0.15 : 0.92, mixA = dark ? 0.32 : 0.24;
    UIColor *tonal = [UIColor colorWithRed:sv + (ar - sv) * mixA green:sv + (ag - sv) * mixA blue:sv + (ab - sv) * mixA alpha:0.97];
    // the reference's chat: the back button, the input and the round buttons by it on a neutral surface, call · menu in the accent
    UIColor *plain = dark ? [UIColor colorWithWhite:0.16 alpha:0.96] : [UIColor colorWithWhite:0.93 alpha:0.97];
    BOOL mono=t.design==CLDDesignNothing;
    if(mono)tonal=plain;
    if(t.design==CLDDesignExpressive)plain=[UIColor colorWithRed:sv+(ar-sv)*.115 green:sv+(ag-sv)*.115 blue:sv+(ab-sv)*.115 alpha:1];
    BOOL glass = t.design == CLDDesignGlass;
    // 2.1.6 (owner: «новый вид чатов делает обои в чатах чёрными, хотя должен менять только интерфейс»): the page itself
    // (and with it the chat's wallpaper) is left alone; only the input, the header's buttons and the bubbles change.
    CGFloat H = root.bounds.size.height, W = root.bounds.size.width;
    Class listCls = NSClassFromString(@"AWEIMMessageListCollectionView");
    NSMutableArray<UIView *> *headRight = [NSMutableArray array], *bottom = [NSMutableArray array], *chips = [NSMutableArray array];
    UIView *inputBox = nil, *backBtn = nil;
    NSMutableArray<NSArray *> *q = [NSMutableArray array];
    for (UIView *v in root.subviews) [q addObject:@[v, @NO]];
    for (int k = 0; q.count && k < 900; k++) {
        NSArray *it = q.firstObject; [q removeObjectAtIndex:0];
        UIView *v = it[0];
        BOOL inList = [it[1] boolValue] || (listCls && [v isKindOfClass:listCls]) ||
            [v isKindOfClass:UITableViewCell.class] || [NSStringFromClass(v.class) containsString:@"MessageCell"] || [NSStringFromClass(v.class) containsString:@"MessageList"];
        if (v.hidden || v.alpha < 0.01) continue;
        CGRect f = [v convertRect:v.bounds toView:root];
        NSString *cls = NSStringFromClass(v.class);
        if([v isKindOfClass:NSClassFromString(@"AWEIMTextMessageCellView")]){
            UTStyleTextMessage(v);continue;
        }
        // the text input's capsule at the bottom
        if (!inList && ([v isKindOfClass:UITextView.class] || [v isKindOfClass:UITextField.class]) && CGRectGetMinY(f) > H * 0.6) {
            UIView *box = v;
            for (int up = 0; up < 3 && box.superview && box.superview != root; up++) {
                CGRect bf = [box.superview convertRect:box.superview.bounds toView:root];
                if (bf.size.height <= 64 && bf.size.width > 140 && bf.size.width < W - 20) box = box.superview; else break;
            }
            CGFloat br = MIN(box.bounds.size.height / 2, 26);
            CLDRestyle(box, glass ? UIColor.clearColor : plain, br);
            if(mono || t.design==CLDDesignExpressive){
                box.layer.borderWidth=mono?.8:0;
                box.layer.borderColor=[t.textPrimary colorWithAlphaComponent:.2].CGColor;
                v.tintColor=mono?t.nothingRed:t.accentBright;
            }
            CLDChatGlass(box, glass, box.bounds, nil, br, !dark);
            inputBox = box;
            continue;
        }
        // small buttons in the header: the back button a tonal circle, the ones on the right a connected group
        if (!inList && [v isKindOfClass:UIButton.class] && CGRectGetMaxY(f) < H * 0.16 && f.size.width >= 24 && f.size.width <= 56 && f.size.height >= 24 && f.size.height <= 56) {
            CLDClearPlates(v);
            if (CGRectGetMidX(f) < W * 0.25) backBtn = v;
            else if (CGRectGetMidX(f) > W * 0.5) [headRight addObject:v];
            else { CLDRestyle(v, glass ? UIColor.clearColor : plain, 14); CLDChatGlass(v, glass, v.bounds, nil, 14, !dark); }
            continue;
        }
        // the buttons round the input (camera, gallery, stickers, «+», the heart)
        if (!inList && [v isKindOfClass:UIButton.class] && CGRectGetMinY(f) > H * 0.72 && f.size.width >= 30 && f.size.width <= 52
            && f.size.height >= 30 && f.size.height <= 52) {
            [bottom addObject:v];
            continue;
        }
        // TikTok's quick replies above the input: cells of a sideways list
        if (!inList && [v isKindOfClass:UICollectionViewCell.class] && CGRectGetMinY(f) > H * 0.6 && f.size.height >= 28 && f.size.height <= 48
            && f.size.width >= 60 && f.size.width < W * 0.8) {
            UIView *sv = v.superview;
            UICollectionViewFlowLayout *fl = [sv isKindOfClass:UICollectionView.class] && [((UICollectionView *)sv).collectionViewLayout isKindOfClass:UICollectionViewFlowLayout.class]
                ? (UICollectionViewFlowLayout *)((UICollectionView *)sv).collectionViewLayout : nil;
            if (fl.scrollDirection == UICollectionViewScrollDirectionHorizontal) { [chips addObject:v]; continue; }
        }
        // message bubbles (inside a message cell, never the page-wide wallpaper / background views): rounder corners
        // 2.1.22 (owner: «стикеры закругляются, даже если функция вырублена»): a bubble that holds a sticker or a picture
        // keeps its corners unless «Круглые стикеры» is on.
        if ([cls containsString:@"Bubble"] && ![cls containsString:@"Background"] && ![cls containsString:@"Wallpaper"]
            && f.size.width > 40 && f.size.height > 24 && f.size.width < W * 0.9 && f.size.height < H * 0.6
            && ([CLDSettings.shared boolForKey:@"stickers.round"] || !CLDHoldsPicture(v, 4))) {
            CLDRestyle(v, nil, MIN(22, f.size.height / 2));
            if(!v.subviews.count) v.layer.masksToBounds = YES;
        }
        for (UIView *s in v.subviews) [q addObject:@[s, @(inList)]];
    }
    // The header's right buttons, left to right: neighbours (gap ≤ 12 pt) form one group.
    [headRight sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat xa = [a convertRect:a.bounds toView:root].origin.x, xb = [b convertRect:b.bounds toView:root].origin.x;
        return xa < xb ? NSOrderedAscending : xa > xb ? NSOrderedDescending : NSOrderedSame;
    }];
    for (NSUInteger i = 0; i < headRight.count; i++) {
        UIView *v = headRight[i];
        CGRect f = [v convertRect:v.bounds toView:root];
        CGRect pf = i > 0 ? [headRight[i - 1] convertRect:headRight[i - 1].bounds toView:root] : CGRectNull;
        CGRect nf = i + 1 < headRight.count ? [headRight[i + 1] convertRect:headRight[i + 1].bounds toView:root] : CGRectNull;
        BOOL joinL = !CGRectIsNull(pf) && CGRectGetMinX(f) - CGRectGetMaxX(pf) <= 12 && fabs(CGRectGetMidY(f) - CGRectGetMidY(pf)) < 6;
        BOOL joinR = !CGRectIsNull(nf) && CGRectGetMinX(nf) - CGRectGetMaxX(f) <= 12 && fabs(CGRectGetMidY(f) - CGRectGetMidY(nf)) < 6;
        CGFloat inV = MAX(0, (v.bounds.size.height - kHeadPlate) / 2), inH = MIN(2.5, inV);
        CGRect r = CGRectInset(v.bounds, inH, inV);
        CGFloat big = MIN(r.size.width, r.size.height) / 2, small = 5;
        if(mono){
            joinL=joinR=NO;
            r=CGRectMake(CGRectGetMidX(r)-big,CGRectGetMidY(r)-big,big*2,big*2);
        }
        CGFloat tl = joinL ? small : big, tr = joinR ? small : big;
        if (glass) {
            CLDRestyle(v, UIColor.clearColor, 0);
            CAShapeLayer *m = objc_getAssociatedObject(v, kMaskKey);
            if (m && v.layer.mask == m) v.layer.mask = nil;
            CLDChatGlass(v, YES, r, CLDCornerPath(r, tl, tr, tr, tl), 0, !dark);
        } else {
            CLDChatGlass(v, NO, CGRectZero, nil, 0, NO);
            CLDRestyle(v, tonal, 0);
            CLDGroupMask(v, r, tl, tr, tr, tl);
        }
    }
    // 2.1.47 (owner: «кружок для стрелочки назад чуть меньше»): the back button's circle was the button's own size, a
    // few points under the call · menu group beside it. The circle is now as tall as that group (a plate behind the
    // arrow, centred on it; the button and its hit area stay TikTok's).
    // 2.1.48: as tall as the group's plates (kHeadPlate), smaller than the button when the button is bigger
    // 2.1.62 (owner: «в новом виде чата убери подложку круглую под стрелочкой назад»): the arrow stands on its own — no
    // plate, no glass, and TikTok's own dark circle in the button is cleared too.
    if (backBtn) {
        CGFloat own = MIN(backBtn.bounds.size.width, backBtn.bounds.size.height);
        static const void *kPlateKey = &kPlateKey;
        CALayer *plate = objc_getAssociatedObject(backBtn, kPlateKey);
        if (plate) { [plate removeFromSuperlayer]; objc_setAssociatedObject(backBtn, kPlateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        CLDRestyle(backBtn, UIColor.clearColor, own / 2);
        CLDChatGlass(backBtn, NO, backBtn.bounds, nil, own / 2, !dark);
        CLDClearPlates(backBtn);
    }
    for (UIView *v in bottom) {
        if (inputBox && [v isDescendantOfView:inputBox]) continue;   // the mic inside the input stays plain
        CLDClearPlates(v);
        CGFloat rr = MIN(v.bounds.size.width, v.bounds.size.height) / 2;
        NSString *action=v.accessibilityLabel.lowercaseString;
        BOOL send=[action containsString:@"отправить"] || [action isEqual:@"send"] || [NSStringFromClass(v.class) containsString:@"SendButton"];
        UIColor *color=mono?plain:tonal;
        if(send && (mono || t.design==CLDDesignExpressive))continue;
        CLDRestyle(v, glass ? UIColor.clearColor : color, rr);
        CLDChatGlass(v, glass, v.bounds, nil, rr, !dark);
    }
    for (UIView *c in chips) {
        UIView *cv = ((UICollectionViewCell *)c).contentView;
        CLDRestyle(cv, glass ? UIColor.clearColor : plain, MIN(mono?24:12, cv.bounds.size.height / 2));
        if(mono || t.design==CLDDesignExpressive){
            cv.layer.borderWidth=mono?.6:1;
            cv.layer.borderColor=[(mono?t.textPrimary:t.accentBright) colorWithAlphaComponent:mono?.19:.36].CGColor;
        }
        CLDChatGlass(cv, glass, cv.bounds, nil, MIN(14, cv.bounds.size.height / 2), !dark);
        cv.layer.masksToBounds = YES;
    }
    // 2.1.19 (owner's photo 5: «когда в чате нет обоев, то всё норм, а когда есть, появляется такая полоса»): with a
    // wallpaper TikTok leaves the strip under the input see-through, and the accent tint of TikTok's surfaces turned that
    // strip into a full-width band of the accent. On a chat with a wallpaper the full-width plates the input sits in
    // stay clear (their own colour comes back without a wallpaper).
    {
        BOOL wall = NO;
        NSMutableArray<UIView *> *wq = [NSMutableArray arrayWithObject:root];
        for (int k = 0; wq.count && k < 400 && !wall; k++) {
            UIView *v = wq.firstObject; [wq removeObjectAtIndex:0];
            if (v.hidden || v.alpha < 0.01) continue;
            NSString *cn = NSStringFromClass(v.class);
            if (([cn containsString:@"Wallpaper"] || [cn containsString:@"ChatBackground"]) && v.bounds.size.width >= W * 0.9) { wall = YES; break; }
            if (!listCls || ![v isKindOfClass:listCls]) [wq addObjectsFromArray:v.subviews];
        }
        static const void *kStripKey = &kStripKey;
        for (UIView *b = inputBox.superview; b && b != root; b = b.superview) {
            CGRect bf = [b convertRect:b.bounds toView:root];
            if (bf.size.width < W * 0.95 || CGRectGetMinY(bf) < H * 0.55) continue;
            id saved = objc_getAssociatedObject(b, kStripKey);
            if (wall) {
                if (!saved) objc_setAssociatedObject(b, kStripKey, b.backgroundColor ?: (id)NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (b.backgroundColor && CGColorGetAlpha(b.backgroundColor.CGColor) > 0.01) b.backgroundColor = UIColor.clearColor;
            } else if (saved) {
                b.backgroundColor = saved == NSNull.null ? nil : saved;
                objc_setAssociatedObject(b, kStripKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        static int toldWall;
        if (wall && toldWall++ < 2) CLDLog(@"chat look: wallpaper chat, strip under the input kept clear");
    }
    {   // once a minute at most: what the look found on this chat screen (the developer report)
        static CFTimeInterval said;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - said > 60) {
            said = now;
            CLDLog(@"chat look: input %@, header right %lu, round %lu, chips %lu", inputBox ? @"yes" : @"no",
                   (unsigned long)headRight.count, (unsigned long)bottom.count, (unsigned long)chips.count);
        }
    }
}

// 2.1.15 (owner: «новый вид чата всё так же не отображается»): in TikTok 47.8 the chat is a container — the header is
// the container's, the list of messages (AWEIMMessageListViewController) and the input (TikTokIMImplSwift's
// ChatInputViewController) are children of it. The look only looked inside the list, where neither the header's buttons
// nor the input are. It now goes over the whole chat screen: the outermost view controller above the list or the input
// that is still the chat's own (the one a navigation or tab controller holds).
static UIViewController *CLDChatScreen(UIViewController *vc) {
    UIViewController *top = vc;
    while (top.parentViewController && ![top.parentViewController isKindOfClass:UINavigationController.class]
           && ![top.parentViewController isKindOfClass:UITabBarController.class]) top = top.parentViewController;
    return top;
}
static BOOL CLDHoldsMessageList(UIViewController *vc, int depth) {
    static Class list;
    if (!list) list = NSClassFromString(@"AWEIMMessageListViewController");
    if (!vc || depth > 4 || !list) return NO;
    if ([vc isKindOfClass:list]) return YES;
    for (UIViewController *c in vc.childViewControllers) if (CLDHoldsMessageList(c, depth + 1)) return YES;
    return NO;
}
// 2.1.47 (owner: «в новом виде чатов материал 3 появляется только после любого взаимодействия с чатом»): the first
// passes came while the chat was still sliding in (no window yet), and each one used up the half-second limit; the
// header and the input TikTok lays out right after were then left as they were until a touch laid the screen out again.
// A pass without a window does not count, a pass the limit holds back runs at the end of it, and the look is put on
// again a little after the chat has opened.
static void CLDChatLookPass(UIViewController *vc) {
    @try {
        UIViewController *screen = CLDChatScreen(vc);
        if (!screen.view.window) return;
        if (!CLDHoldsMessageList(screen, 0)) return;   // the input is a chat's only when a list of messages is beside it
        static CFTimeInterval last;
        static __weak UIViewController *lastScreen;
        static BOOL trailing;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - last < 0.5 && lastScreen == screen) {   // at most 2 passes a second per screen; the held one comes after
            if (!trailing) {
                trailing = YES;
                __weak UIViewController *ws = screen;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.5 - (now - last) + 0.02) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    trailing = NO;
                    if (ws) CLDChatLookPass(ws);
                });
            }
            return;
        }
        last = now;
        lastScreen = screen;
        objc_setAssociatedObject(screen, kSavedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDChatLookApply(screen);
    } @catch (__unused NSException *e) {}
}

%hook AWEIMMessageListViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (CLDChatLookOn()) CLDChatLookPass((UIViewController *)self);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (!CLDChatLookOn()) return;
    UIViewController *vc = (UIViewController *)self;
    // the input and the header are laid out after the list: one more pass once all of it is there
    __weak UIViewController *wvc = vc;
    for (NSNumber *after in @[@0.05, @0.6, @1.6]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (wvc) CLDChatLookPass(wvc);
        });
    }
}
%end

// This decoration never owns the tap, menu, enabled state or accessibility action.
@interface UTSendFace : UIView
@property(nonatomic) BOOL dots;
@property(nonatomic,strong) UIColor *ink;
@end
@implementation UTSendFace
- (void)drawRect:(CGRect)rect {
    [_ink setFill];
    CGFloat size=MIN(self.bounds.size.width,self.bounds.size.height);
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(ctx,CGRectGetMidX(self.bounds)-size/2,CGRectGetMidY(self.bounds)-size/2);
    CGContextScaleCTM(ctx,size/40,size/40);
    if(_dots){
        const unsigned short rows[]={16,56,84,146,273,16,16,16,16};
        for(int y=0;y<9;y++)for(int x=0;x<9;x++)if(rows[y]&(1<<x))
            CGContextFillEllipseInRect(ctx,CGRectMake(9+x*2.5,9+y*2.5,2.1,2.1));
    }else{
        UIBezierPath *path=[UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(10,11)];
        [path addQuadCurveToPoint:CGPointMake(12,10) controlPoint:CGPointMake(10,9)];
        [path addLineToPoint:CGPointMake(31,19)];
        [path addQuadCurveToPoint:CGPointMake(31,21) controlPoint:CGPointMake(33,20)];
        [path addLineToPoint:CGPointMake(12,30)];
        [path addQuadCurveToPoint:CGPointMake(10,29) controlPoint:CGPointMake(10,31)];
        [path addLineToPoint:CGPointMake(12,22)];[path addLineToPoint:CGPointMake(23,20)];
        [path addLineToPoint:CGPointMake(12,18)];[path closePath];[path fill];
    }
}
@end
static char utSendFaceKey;
static BOOL UTIsSendButton(UIControl *button){
    NSString *title=(button.accessibilityLabel ?: @"").lowercaseString;
    if([@[@"отправить",@"отправить сообщение",@"send",@"send message",@"надіслати",@"адправіць",@"жіберу"] containsObject:title])return YES;
    NSString *key=button.accessibilityIdentifier.lowercaseString;
    if([key containsString:@"sendbutton"] || [key containsString:@"send_button"] ||
       [NSStringFromClass(button.class) containsString:@"SendButton"])return YES;
    if(title.length)return NO;
    for(id target in button.allTargets){
        for(NSString *action in [button actionsForTarget:target forControlEvent:UIControlEventTouchUpInside]){
            NSString *a=action.lowercaseString;
            if([a containsString:@"sendbutton"] || [a containsString:@"sendmessage"] || [a containsString:@"sendtext"])return YES;
        }
    }
    return NO;
}
static void UTRefreshSendButton(UIView *root){
    CLDTheme *theme=CLDTheme.shared;
    BOOL mono=theme.design==CLDDesignNothing,active=mono || theme.design==CLDDesignExpressive;
    NSMutableArray *q=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<q.count && i<180;i++){
        UIView *v=q[i];
        if([v isKindOfClass:UTSendFace.class] || [v isKindOfClass:UITextView.class] ||
           [v isKindOfClass:UICollectionView.class] || [v isKindOfClass:UITableView.class])continue;
        [q addObjectsFromArray:v.subviews];
        if(![v isKindOfClass:UIControl.class])continue;
        UIControl *button=(UIControl *)v;
        UTSendFace *face=objc_getAssociatedObject(v,&utSendFaceKey);
        CGFloat side=MIN(v.bounds.size.width,v.bounds.size.height);
        if(!active || side<22 || side>64 || v.bounds.size.width>78 || !UTIsSendButton(button)){
            if(face){[face removeFromSuperview];objc_setAssociatedObject(v,&utSendFaceKey,nil,OBJC_ASSOCIATION_ASSIGN);}
            continue;
        }
        if(!face){
            face=[UTSendFace new];face.userInteractionEnabled=NO;face.accessibilityElementsHidden=YES;
            face.contentMode=UIViewContentModeRedraw;face.opaque=NO;
            objc_setAssociatedObject(v,&utSendFaceKey,face,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if(face.superview!=v)[v addSubview:face];
        if(v.subviews.lastObject!=face)[v bringSubviewToFront:face];
        face.frame=CGRectMake(CGRectGetMidX(v.bounds)-side*.5,CGRectGetMidY(v.bounds)-side*.5,side,side);
        face.layer.cornerRadius=side*(mono?.5:.36);face.clipsToBounds=YES;
        BOOL accent=[CLDSettings.shared boolForKey:@"chat.sendAccent"];
        UIColor *fill=accent?theme.accentBright:(mono?theme.nothingRed:theme.accentPillBg);
        if(!button.enabled)fill=theme.surface2;
        CGFloat r=0,g=0,b=0,a=1;
        [[fill resolvedColorWithTraitCollection:v.traitCollection] getRed:&r green:&g blue:&b alpha:&a];
        UIColor *ink=.299*r+.587*g+.114*b>.55?UIColor.blackColor:UIColor.whiteColor;
        if(!button.enabled)ink=theme.textMuted;
        if(face.dots!=mono || ![face.ink isEqual:ink]){
            face.dots=mono;face.ink=ink;[face setNeedsDisplay];
        }
        if(![face.backgroundColor isEqual:fill])face.backgroundColor=fill;
    }
}

%group ChatInput
%hook _TtC17TikTokIMImplSwift23ChatInputViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (CLDChatLookOn()) CLDChatLookPass((UIViewController *)self);
    UTRefreshSendButton(((UIViewController *)self).view);
}
%end
%end

%group UTTextCells
%hook AWEIMTextMessageCellView
- (void)layoutSubviews {
    %orig;
    UTStyleTextMessage((UIView *)self);
}
%end
%end

%group UTReuseTextCells
%hook AWEIMTextMessageCellView
- (void)prepareForReuse {
    UTRestoreTextPlate((UIView *)self);
    %orig;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class text=NSClassFromString(@"AWEIMTextMessageCellView");
    if([text isSubclassOfClass:UIView.class]){
        %init(UTTextCells);
        if([text instancesRespondToSelector:@selector(prepareForReuse)]){ %init(UTReuseTextCells); }
    }
    if (objc_getClass("AWEIMMessageListViewController")) %init;
    if (objc_getClass("_TtC17TikTokIMImplSwift23ChatInputViewController")) %init(ChatInput);
}
