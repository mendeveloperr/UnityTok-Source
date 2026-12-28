// UnityTok — modified version. Original code © 2025-2026 its original authors.
//
// Material Expressive inbox, native rows and composition action.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDLogger.h"
#import "CLDLoc.h"

static BOOL CLDInboxM3On(void) {
    if(CLDTheme.shared.design==CLDDesignNothing)return YES;
    id v = [CLDSettings.shared objectForKey:@"inbox.m3"];
    return !v || [v boolValue];
}
static const void *kSigKey = &kSigKey;

static BOOL CLDLooksLikeTime(NSString *t) {
    if (t.length == 0 || t.length > 12) return NO;
    static NSRegularExpression *re;
    if (!re) re = [NSRegularExpression regularExpressionWithPattern:@"^(\\d{1,2}[:.]\\d{2}|\\d{1,2}[./-]\\d{1,2}([./-]\\d{2,4})?|\\d+\\s?(мин|ч|д|дн|нед|н|м|г|s|m|h|d|w|y)\\.?|вчера|yesterday|сейчас|now|пн|вт|ср|чт|пт|сб|вс|mon|tue|wed|thu|fri|sat|sun)$"
                                                    options:NSRegularExpressionCaseInsensitive error:nil];
    return [re firstMatchInString:t options:0 range:NSMakeRange(0, t.length)] != nil;
}
static NSString *CLDTextOfLabel(UIView *v) {
    if ([v isKindOfClass:UILabel.class]) return ((UILabel *)v).text ?: ((UILabel *)v).attributedText.string;
    if ([v respondsToSelector:@selector(attributedText)]) { id a = [v valueForKey:@"attributedText"]; if ([a isKindOfClass:NSAttributedString.class]) return [a string]; }
    if ([v respondsToSelector:@selector(text)]) { id t = [v valueForKey:@"text"]; if ([t isKindOfClass:NSString.class]) return t; }
    return nil;
}

static void CLDStyleChatRow(UIView *cell) {
    if (!CLDInboxM3On() || !cell.window || cell.bounds.size.height < 40) return;
    NSMutableArray<UILabel *> *labels = [NSMutableArray array];
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:cell];
    for (int n = 0; q.count && n < 160; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:UILabel.class]) { if (CLDTextOfLabel(v).length) [labels addObject:(UILabel *)v]; continue; }
        [q addObjectsFromArray:v.subviews];
    }
    if (labels.count < 2) return;
    NSMutableString *sig = [NSMutableString string];
    for (UILabel *l in labels) [sig appendFormat:@"%@|%.0f|", CLDTextOfLabel(l), l.font.pointSize];
    [sig appendFormat:@"%.0f|%@", cell.bounds.size.width, CLDTheme.shared.textPrimary];
    if ([objc_getAssociatedObject(cell, kSigKey) isEqualToString:sig]) return;
    UILabel *name = nil, *time = nil;
    CGFloat best = -1;
    for (UILabel *l in labels) {
        CGRect f = [l convertRect:l.bounds toView:cell];
        if (CGRectGetMinX(f) > cell.bounds.size.width * 0.6 && CLDLooksLikeTime(CLDTextOfLabel(l))) { time = l; continue; }
        CGFloat w = 0;
        id traits = [l.font.fontDescriptor objectForKey:UIFontDescriptorTraitsAttribute];
        if ([traits isKindOfClass:NSDictionary.class]) w = [traits[UIFontWeightTrait] doubleValue];
        CGFloat score = l.font.pointSize * 10 + w * 20 - CGRectGetMinY(f) * 0.05;
        if (score > best) { best = score; name = l; }
    }
    if (!name) return;
    CLDTheme *t = CLDTheme.shared;
    UIColor *muted = [t.textPrimary colorWithAlphaComponent:0.62];
    for (UILabel *l in labels) {
        if (l == name) {
            if (fabs(l.font.pointSize - 16.5) > 0.1) l.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
        } else if (l == time) {
            if (fabs(l.font.pointSize - 12) > 0.1) l.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
            l.textColor = muted;
        } else if (l.font.pointSize <= 16) {
            if (fabs(l.font.pointSize - 14) > 0.1) l.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
            if (![l.textColor isEqual:t.accentBright]) l.textColor = muted;   // an unread line keeps TikTok's own colour
        }
    }
    objc_setAssociatedObject(cell, kSigKey, [sig copy], OBJC_ASSOCIATION_COPY_NONATOMIC);
}


#pragma mark - «Новый чат»

static BOOL UTComposeEnabled(void){
    return CLDInboxM3On() && ![CLDSettings.shared boolForKey:@"inbox.hideCompose"];
}
static char utScrollContext;
@interface CLDComposeFAB : UIButton
@property(nonatomic,weak) UIControl *target;
@property(nonatomic,weak) UIScrollView *list;
@property(nonatomic,strong) NSTimer *idle;
@property(nonatomic) BOOL faded;
- (void)bindList:(UIScrollView *)list;
@end
@implementation CLDComposeFAB
- (void)bindList:(UIScrollView *)list {
    if(_list==list)return;
    [_idle invalidate];_idle=nil;
    [_list removeObserver:self forKeyPath:@"contentOffset" context:&utScrollContext];
    [_list.panGestureRecognizer removeTarget:self action:@selector(pan:)];
    _list=list;
    [_list addObserver:self forKeyPath:@"contentOffset" options:0 context:&utScrollContext];
    [_list.panGestureRecognizer addTarget:self action:@selector(pan:)];
    _faded=NO;self.userInteractionEnabled=YES;self.alpha=1;self.transform=CGAffineTransformIdentity;
    if(list.dragging || list.decelerating)[self scrolling];
}
- (void)dealloc {
    [_idle invalidate];
    [_list removeObserver:self forKeyPath:@"contentOffset" context:&utScrollContext];
    [_list.panGestureRecognizer removeTarget:self action:@selector(pan:)];
}
- (void)pan:(UIPanGestureRecognizer *)gesture {
    if(gesture.state!=UIGestureRecognizerStatePossible)[self scrolling];
}
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if(context!=&utScrollContext){[super observeValueForKeyPath:path ofObject:object change:change context:context];return;}
    if(_list.dragging || _list.decelerating || _list.tracking || _faded)[self scrolling];
}
- (void)fade:(BOOL)out {
    if(_faded==out)return;
    _faded=out;self.userInteractionEnabled=!out;
    BOOL animate=!CLDSettings.shared.perfMode && !UIAccessibilityIsReduceMotionEnabled();
    [UIView animateWithDuration:animate?(out?.18:.34):0 delay:0 usingSpringWithDamping:out?1:.82 initialSpringVelocity:0
        options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{
            self.alpha=out?0:1;
            self.transform=out?CGAffineTransformMake(.88,0,0,.88,0,13):CGAffineTransformIdentity;
        } completion:nil];
}
- (void)scrolling {
    if(self.hidden)return;
    [self fade:YES];
    if(_idle.valid){_idle.fireDate=[NSDate dateWithTimeIntervalSinceNow:3];return;}
    __weak typeof(self) weak=self;
    _idle=[NSTimer timerWithTimeInterval:3 repeats:NO block:^(NSTimer *timer){
        CLDComposeFAB *fab=weak;fab.idle=nil;
        if(!fab || fab.hidden || !UTComposeEnabled())return;
        if(fab.list.tracking || fab.list.dragging || fab.list.decelerating){[fab scrolling];return;}
        [fab fade:NO];
    }];
    [NSRunLoop.mainRunLoop addTimer:_idle forMode:NSRunLoopCommonModes];
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    if(!_faded)[UIView animateWithDuration:CLDSettings.shared.perfMode?0:.14 animations:^{
        self.transform=h?CGAffineTransformMakeScale(.96,.96):CGAffineTransformIdentity;
    }];
}
@end

static UIControl *CLDFindCompose(UIView *root) {
    NSArray *words = @[@"новое сообщение", @"новый чат", @"написать", @"создать чат", @"new message", @"new chat", @"compose", @"нове повідомлення", @"новае паведамленне"];
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    CGFloat top = root.window ? 160 : 0;
    for (int n = 0; q.count && n < 600; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05 || [v isKindOfClass:CLDComposeFAB.class]) continue;
        if ([v isKindOfClass:UIControl.class]) {
            NSString *a = [(v.accessibilityLabel ?: @"") lowercaseString], *i = [(v.accessibilityIdentifier ?: @"") lowercaseString];
            CGRect f = [v convertRect:v.bounds toView:nil];
            if (CGRectGetMinY(f) < top) for (NSString *w in words) if ([a containsString:w] || [i containsString:w]) return (UIControl *)v;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static const void *kFabKey = &kFabKey;
static void CLDPlaceFAB(UIViewController *vc,UIScrollView *list) {
    UIView *root = vc.view;
    CLDComposeFAB *fab = objc_getAssociatedObject(vc, kFabKey);
    if (!UTComposeEnabled() || !root.window) { fab.hidden=YES;[fab bindList:nil];return; }
    UIControl *native = CLDFindCompose(root);
    if(!native && fab.target.window==root.window)native=fab.target;
    if (!native) { fab.hidden=YES;[fab bindList:nil];return; }
    CLDTheme *t = CLDTheme.shared;
    if (!fab) {
        fab = [CLDComposeFAB buttonWithType:UIButtonTypeCustom];
        fab.layer.cornerRadius = 18;
        fab.layer.cornerCurve = kCACornerCurveContinuous;
        fab.titleLabel.font = [t bodyFontOfSize:15 weight:UIFontWeightSemibold];
        [fab setTitle:CLDL(@"Новый чат") forState:UIControlStateNormal];
        [fab setImage:[UIImage systemImageNamed:@"square.and.pencil" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
        fab.imageEdgeInsets = UIEdgeInsetsMake(0, -6, 0, 6);
        fab.contentEdgeInsets = UIEdgeInsetsMake(0, 26, 0, 20);
        fab.accessibilityLabel = CLDL(@"Новый чат");
        fab.layer.shadowColor = UIColor.blackColor.CGColor;
        fab.layer.shadowOpacity = 0.18;
        fab.layer.shadowRadius = 8;
        fab.layer.shadowOffset = CGSizeMake(0, 3);
        [fab addAction:[UIAction actionWithHandler:^(UIAction *a) {
            CLDComposeFAB *b = (CLDComposeFAB *)a.sender;
            [[UIImpactFeedbackGenerator new] impactOccurred];
            if(b.target.enabled && b.target.window)[b.target sendActionsForControlEvents:(b.target.allControlEvents & UIControlEventTouchUpInside)?UIControlEventTouchUpInside:UIControlEventPrimaryActionTriggered];
        }] forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(vc, kFabKey, fab, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    fab.target = native;
    BOOL modern=t.design==CLDDesignExpressive;
    UIColor *fill=modern?t.accentPillBg:t.surface2;
    UIColor *ink=modern?t.accentPillFg:t.textPrimary;
    BOOL mono=t.design==CLDDesignNothing;
    if(mono){fill=t.textPrimary;ink=t.bg;}
    fab.layer.cornerRadius=modern?24:mono?27:18;
    fab.layer.shadowOpacity=modern?.22:.14;
    fab.titleLabel.font=[t displayFontOfSize:15 weight:UIFontWeightBold];
    [fab setImage:[UIImage systemImageNamed:modern?@"bubble.left.and.bubble.right.fill":@"square.and.pencil"
                      withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightSemibold]]
         forState:UIControlStateNormal];
    fab.backgroundColor = fill;
    [fab setTitleColor:ink forState:UIControlStateNormal];
    fab.tintColor = ink;
    if (fab.superview != root) [root addSubview:fab];
    fab.hidden = NO;[fab bindList:list];
    CGSize s = [fab sizeThatFits:CGSizeMake(260, 56)];
    CGFloat bottom = root.bounds.size.height - root.safeAreaInsets.bottom - 16;
    UITabBar *bar = vc.tabBarController.tabBar;
    if (bar && !bar.hidden && bar.window) bottom = MIN(bottom, [bar convertRect:bar.bounds toView:root].origin.y - 16);
    CGRect f = CGRectMake(root.bounds.size.width - 16 - s.width, bottom - 56, s.width, 56);
    // frame is undefined during a transform animation.
    fab.bounds=(CGRect){CGPointZero,f.size};
    fab.center=CGPointMake(CGRectGetMidX(f),CGRectGetMidY(f));
    if (root.subviews.lastObject != fab) [root bringSubviewToFront:fab];   // one view of ours: no reorder fight
}

// 2.1.65 (owner's photo: the «Общайтесь со знакомыми» card over the row of stories): with a bigger font (font.scalePct) the
// names under the stories need more room than the height TikTok gives the row, and the next card lies over them. A name
// that runs past its story's cell is made smaller, just enough to fit (marked as already scaled, so the font hook leaves it).
static void CLDFitStoryNames(UIView *root) {
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    CGFloat H = root.window.bounds.size.height;
    for (int n = 0; q.count && n < 2500; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden) continue;
        if ([v isKindOfClass:UICollectionView.class]) {
            UICollectionView *cv = (UICollectionView *)v;
            CGRect r = [cv convertRect:cv.bounds toView:nil];
            BOOL row = cv.bounds.size.height >= 60 && cv.bounds.size.height <= 220 && cv.contentSize.width > cv.bounds.size.width + 1 && CGRectGetMinY(r) < H * 0.5;
            if (row) {
                for (UICollectionViewCell *cell in cv.visibleCells) {
                    NSMutableArray<UIView *> *lq = [NSMutableArray arrayWithObject:cell.contentView];
                    for (int m = 0; lq.count && m < 60; m++) {
                        UIView *x = lq.firstObject; [lq removeObjectAtIndex:0];
                        if ([x isKindOfClass:UILabel.class]) {
                            UILabel *l = (UILabel *)x;
                            CGRect lr = [l convertRect:l.bounds toView:cell];
                            CGFloat over = CGRectGetMaxY(lr) - cell.bounds.size.height;
                            if (over > 1 && l.font.pointSize > 9 && l.bounds.size.height > over + 4) {
                                CGFloat k = (l.bounds.size.height - over) / l.bounds.size.height;
                                CGFloat size = MAX(9, floor(l.font.pointSize * k * 100) / 100) + 0.003;
                                l.font = [l.font fontWithSize:size];
                                static int told;
                                if (told++ < 3) CLDLog(@"inbox: a story name ran %.0f pt past its cell, font %.1f", over, size);
                            }
                            continue;
                        }
                        [lq addObjectsFromArray:x.subviews];
                    }
                }
                continue;
            }
        }
        [q addObjectsFromArray:v.subviews];
    }
}
extern void UTShapeInboxIcon(UIView *icon);
static NSHashTable *utInboxCells;
static NSMapTable<UIViewController *,UIScrollView *> *utInboxLists;
static char utBackgroundKey;
static void UTStyleInboxCell(UIView *row,BOOL home){
    UIView *content=[row isKindOfClass:UICollectionViewCell.class]?((UICollectionViewCell *)row).contentView:
                    [row isKindOfClass:UITableViewCell.class]?((UITableViewCell *)row).contentView:nil;
    if(!content)return;
    [utInboxCells addObject:row];
    UIView *bg=objc_getAssociatedObject(row,&utBackgroundKey);
    BOOL mono=CLDTheme.shared.design==CLDDesignNothing;
    BOOL modern=CLDInboxM3On() && (mono || CLDTheme.shared.design==CLDDesignExpressive);
    if(modern && content.bounds.size.width>180 && content.bounds.size.height>=40 &&
       ![NSStringFromClass(row.class) containsString:@"Empty"]){
        if(!bg){
            bg=[UIView new];bg.userInteractionEnabled=NO;
            bg.layer.cornerCurve=kCACornerCurveContinuous;
            objc_setAssociatedObject(row,&utBackgroundKey,bg,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if(bg.superview!=content)[content insertSubview:bg atIndex:0];
        bg.hidden=NO;bg.frame=CGRectInset(content.bounds,8,2);
        bg.layer.cornerRadius=MIN(mono?15:22,CGRectGetHeight(bg.bounds)*.4);
        bg.backgroundColor=mono?CLDTheme.shared.surface:[CLDTheme.shared.accentBright colorWithAlphaComponent:.115];
    }else bg.hidden=YES;
    // Keep trailing thumbnails, badges, message actions and switches out of the avatar mask.
    if(![row isKindOfClass:NSClassFromString(@"AWEIMInboxChatCollectionViewCell")] ||
       [row isKindOfClass:NSClassFromString(@"AWEIMInboxStrangerEntranceCollectionViewCell")]){
        NSMutableOrderedSet<UIView *> *icons=[NSMutableOrderedSet orderedSet];
        for(NSString *key in @[@"iconImageView",@"avatarImageView",@"avatarView",@"iconViews",@"storyAvatarView"]){
            if(![row respondsToSelector:NSSelectorFromString(key)])continue;
            id value=[row valueForKey:key];
            for(id v in [value isKindOfClass:NSArray.class]?value:(value?@[value]:@[]))
                if([v isKindOfClass:UIView.class] && [v isDescendantOfView:content])[icons addObject:v];
        }
        NSMutableArray<UIView *> *queue=[content.subviews mutableCopy];
        for(NSUInteger j=0;j<queue.count && j<90;j++){
            UIView *v=queue[j];if(v==bg || v.hidden)continue;
            CGSize size=v.bounds.size;
            CGRect frame=[v convertRect:v.bounds toView:content];
            if(CGRectGetMinX(frame)>104 || CGRectGetMinY(frame)>90)continue;
            BOOL leading=CGRectGetMidX(frame)<MIN(97,content.bounds.size.width*.32);
            NSString *name=NSStringFromClass(v.class);
            if(leading && size.width>=30 && size.width<=82 && fabs(size.width-size.height)<3 &&
               ([v isKindOfClass:UIImageView.class] || [name containsString:@"Avatar"] ||
                [name containsString:@"IconView"] || (v.layer.cornerRadius>=size.width*.4 && v.backgroundColor))){
                [icons addObject:v];
            }
            if(![v isKindOfClass:UISwitch.class])[queue addObjectsFromArray:v.subviews];
        }
        for(UIView *icon in icons)UTShapeInboxIcon(icon);
    }
    if(!home || !row.window)return;
    UIScrollView *list=nil;UIViewController *vc=nil;
    for(UIResponder *r=row.nextResponder;r;r=r.nextResponder){
        if(!list && [r isKindOfClass:UIScrollView.class])list=(UIScrollView *)r;
        if([r isKindOfClass:UIViewController.class]){vc=(UIViewController *)r;break;}
    }
    while(vc.parentViewController && ![vc.parentViewController isKindOfClass:UINavigationController.class] &&
          ![vc.parentViewController isKindOfClass:UITabBarController.class])vc=vc.parentViewController;
    if(!vc || !list)return;
    [utInboxLists setObject:list forKey:vc];
    static char lastKey;
    CFTimeInterval now=CACurrentMediaTime();
    if(now-[objc_getAssociatedObject(vc,&lastKey) doubleValue]<.55)return;
    objc_setAssociatedObject(vc,&lastKey,@(now),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDPlaceFAB(vc,list);
}
%group UTInboxHome
%hook TTKInboxListBaseCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,YES); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxActivity
%hook TTKNoticeBaseCollectionViewCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,NO); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxSystem
%hook TTKInboxSysMsgBaseCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,NO); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxTable
%hook AWEMTNotificationBaseTableViewCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,NO); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxTemplate
%hook TTKNoticeTemplateCollectionViewCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,NO); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxSkylight
%hook TTKInboxSysMsgBoxSkylightCell
- (void)layoutSubviews {
    %orig;
    @try { UTStyleInboxCell((UIView *)self,NO); } @catch(__unused NSException *e){}
}
%end
%end
%group UTInboxChat
%hook AWEIMInboxChatCollectionViewCell
- (void)layoutSubviews {
    %orig;
    @try {
        CLDStyleChatRow((UIView *)self);
        if(!NSClassFromString(@"TTKInboxListBaseCell"))UTStyleInboxCell((UIView *)self,YES);
        static CFTimeInterval last;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - last > 1.0) {
            last = now;
            UIResponder *r = (UIView *)self;
            while (r && ![r isKindOfClass:UIViewController.class]) r = r.nextResponder;
            UIViewController *vc = (UIViewController *)r;
            while (vc.parentViewController && ![vc.parentViewController isKindOfClass:UINavigationController.class] && ![vc.parentViewController isKindOfClass:UITabBarController.class]) vc = vc.parentViewController;

            if (vc.view.window) {
                CLDFitStoryNames(vc.view);
                NSMutableArray *queue=[vc.view.subviews mutableCopy];
                for(NSUInteger i=0;i<queue.count && i<320;i++){
                    UIView *node=queue[i];
                    if(node.hidden || [node isKindOfClass:UICollectionViewCell.class])continue;
                    NSString *name=NSStringFromClass(node.class);
                    if([node isKindOfClass:UILabel.class]){
                        UILabel *label=(UILabel *)node;
                        static char original,last;
                        NSString *previous=objc_getAssociatedObject(label,&last);
                        if(previous && [label.text isEqual:previous])label.text=objc_getAssociatedObject(label,&original);
                        if([label.text isEqual:@"Входящие"] || [label.text isEqual:@"Inbox"]){
                            objc_setAssociatedObject(label,&original,label.text,OBJC_ASSOCIATION_COPY_NONATOMIC);
                            NSString *custom=[CLDSettings.shared objectForKey:@"ut.inboxName"];
                            if(custom.length){label.text=custom;label.adjustsFontSizeToFitWidth=YES;}
                            objc_setAssociatedObject(label,&last,label.text,OBJC_ASSOCIATION_COPY_NONATOMIC);
                        }
                    }
                    if(CLDInboxM3On() && CLDTheme.shared.design==CLDDesignExpressive && ([name containsString:@"SearchBar"] || [name containsString:@"SearchInput"]) && node.bounds.size.height<=64){
                        node.layer.cornerRadius=node.bounds.size.height*.5;
                        node.backgroundColor=[CLDTheme.shared.accentBright colorWithAlphaComponent:.14];
                    }
                    if(queue.count<320)[queue addObjectsFromArray:node.subviews];
                }
            }
        }
    } @catch (__unused NSException *e) {}
}
%end

%end
BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    utInboxCells=[NSHashTable weakObjectsHashTable];
    utInboxLists=[NSMapTable weakToWeakObjectsMapTable];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        for(UIView *cell in utInboxCells.allObjects)if(cell.window)[cell setNeedsLayout];
        for(UIViewController *page in utInboxLists.keyEnumerator.allObjects){
            UIScrollView *list=[utInboxLists objectForKey:page];
            if(list.window && list.window==page.viewIfLoaded.window)CLDPlaceFAB(page,list);
            else {CLDComposeFAB *fab=objc_getAssociatedObject(page,kFabKey);fab.hidden=YES;[fab bindList:nil];[list setNeedsLayout];}
        }
    }];
    if(NSClassFromString(@"TTKInboxListBaseCell")){ %init(UTInboxHome); }
    if(NSClassFromString(@"TTKNoticeBaseCollectionViewCell")){ %init(UTInboxActivity); }
    if(NSClassFromString(@"TTKInboxSysMsgBaseCell")){ %init(UTInboxSystem); }
    if(NSClassFromString(@"AWEMTNotificationBaseTableViewCell")){ %init(UTInboxTable); }
    if(NSClassFromString(@"TTKNoticeTemplateCollectionViewCell")){ %init(UTInboxTemplate); }
    if(NSClassFromString(@"TTKInboxSysMsgBoxSkylightCell")){ %init(UTInboxSkylight); }
    if(objc_getClass("AWEIMInboxChatCollectionViewCell")){ %init(UTInboxChat); }
}
