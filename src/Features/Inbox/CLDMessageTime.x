// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// «Точное время сообщений» (chat.exactTime, 2.1.17, owner: «добавь функцию, которая в лс отображает точное время сообщений»,
// photo: «23:01:45» under each message). Every message in a chat gets its time to the second under it, on its own side.
// TikTok measures a message's row in -[AWEIMMessageBaseCellView calculateCellHeight]: the row is made one line taller
// there, and the time sits in that line, so nothing overlaps the next message.
// 2.1.20 (owner: «в чатах время сообщений съезжает, скопируй с маргиТ»): placed as the reference does it — in the room
// added under the message itself (20 pt), right under the bubble: an incoming one from the bubble's left edge (not the
// avatar's), your own at the bubble's right edge. 11 pt, 65 %, white on a dark chat and near-black on a light one.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "CLDLogger.h"

static const CGFloat kTimeLine = 20;
static const void *kTimeKey = &kTimeKey;

static BOOL CLDTimeOn(void) { return [CLDSettings.shared boolForKey:@"chat.exactTime"]; }

// The message's time in seconds since 1970 (TikTok keeps it in seconds or in milliseconds), 0 when it has none.
static NSTimeInterval CLDMessageTime(id msg) {
    if (!msg) return 0;
    for (NSString *k in @[@"createTimeInterval", @"createTime", @"serverCreateTime", @"timestamp"]) {
        id v = CLDSafeKV(msg, k);
        double t = [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : 0;
        if (t > 1e15) t /= 1e6;        // microseconds
        else if (t > 1e12) t /= 1e3;   // milliseconds
        if (t > 1e9) return t;
    }
    return 0;
}

static NSString *CLDTimeText(NSTimeInterval t) {
    static NSDateFormatter *f;
    if (!f) { f = [NSDateFormatter new]; f.dateFormat = @"HH:mm:ss"; }
    return [f stringFromDate:[NSDate dateWithTimeIntervalSince1970:t]];
}

// The message's bubble in the row: TikTok's «…Bubble…» view if there is one (the biggest), else the biggest box that is
// neither the row's own width nor an avatar-sized square.
static CGRect CLDBubbleIn(UIView *row, UIView *skip) {
    CGFloat W = row.bounds.size.width;
    CGRect named = CGRectNull, any = CGRectNull;
    CGFloat namedArea = 0, anyArea = 0;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithArray:row.subviews];
    for (int d = 0; d < 5 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (v == skip || v.hidden || v.alpha < 0.05) continue;
            CGSize z = v.bounds.size;
            if (z.width < 24 || z.height < 18) { [next addObjectsFromArray:v.subviews]; continue; }
            CGRect f = [v convertRect:v.bounds toView:row];
            BOOL wide = f.size.width >= W - 2;
            BOOL avatarish = fabs(z.width - z.height) < 2 && z.width <= 56;
            CGFloat area = z.width * z.height;
            if (!wide && [NSStringFromClass(v.class) containsString:@"Bubble"] && area > namedArea) { namedArea = area; named = f; }
            if (!wide && !avatarish && d <= 2 && area > anyArea) { anyArea = area; any = f; }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
    return !CGRectIsNull(named) ? named : any;
}

// 2.1.31 (owner: «время сообщений полностью у маргиТ возьми: они баганно расположены, и у системных уведомлений они не
// должны показываться»). As the reference: only a message someone sent gets its time (its bubble rows), never the
// chat's own notices (dates, «… joined», streak, recall, intro …).
static BOOL CLDIsPersonMessage(id cell) {
    static Class user, reply;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ user = objc_getClass("AWEIMUserMessageCellView"); reply = objc_getClass("AWEIMCommonReplyMessageCellView"); });
    return (user && [cell isKindOfClass:user]) || (reply && [cell isKindOfClass:reply]);
}

// The reference's «content left»: from the row, down to four levels, always into the biggest visible child; where that
// chain lands is the message itself (not the avatar beside it). Its left and right edges in the row.
static CGRect CLDContentIn(UIView *row, UIView *skip) {
    UIView *node = row;
    CGRect out = CGRectNull;
    for (int d = 0; d < 4; d++) {
        UIView *best = nil;
        CGFloat area = 0;
        for (UIView *c in node.subviews) {
            if (c == skip || c.hidden || c.alpha < 0.05) continue;
            CGFloat a = c.bounds.size.width * c.bounds.size.height;
            if (a > area) { area = a; best = c; }
        }
        if (!best) break;
        CGRect f = [best convertRect:best.bounds toView:row];
        if (f.size.width < row.bounds.size.width - 2) out = f;   // a child narrower than the row: the message's box
        node = best;
    }
    return out;
}

static BOOL gTaller;   // the row height hook is in: there is a line for the time under the message
// 2.1.48 (owner: «время всё так же налезает на сообщение, посмотри, как в маргиТе всё рассчитывается»): the reference adds
// its 20 dp to the row itself. Here the room was added in the base class only, but the text, user and reply rows measure
// themselves (their own -calculateCellHeight), so those rows never got it and the time sat on the bubble. Every one of
// them adds it now, once per measurement (the outermost call; an override that calls super does not add it twice).
static int gHeightDepth;
static CGFloat CLDWithTimeRoom(id cell, CGFloat h) {
    if (gHeightDepth > 0 || !CLDTimeOn() || h <= 0 || !CLDIsPersonMessage(cell)) return h;
    id msg = CLDSafeKV(cell, @"message");
    return CLDMessageTime(msg) > 0 ? h + kTimeLine : h;
}
%group TimeHeight
%hook AWEIMMessageBaseCellView
- (CGFloat)calculateCellHeight { gHeightDepth++; CGFloat h = %orig; gHeightDepth--; return CLDWithTimeRoom(self, h); }
%end
%end
%group TimeHeightUser
%hook AWEIMUserMessageCellView
- (CGFloat)calculateCellHeight { gHeightDepth++; CGFloat h = %orig; gHeightDepth--; return CLDWithTimeRoom(self, h); }
%end
%end
%group TimeHeightText
%hook AWEIMTextMessageCellView
- (CGFloat)calculateCellHeight { gHeightDepth++; CGFloat h = %orig; gHeightDepth--; return CLDWithTimeRoom(self, h); }
%end
%end
%group TimeHeightReply
%hook AWEIMCommonReplyMessageCellView
- (CGFloat)calculateCellHeight { gHeightDepth++; CGFloat h = %orig; gHeightDepth--; return CLDWithTimeRoom(self, h); }
%end
%end

// 2.1.40 (owner: «время на сообщениях всё так же баганное, я же попросил скопировать из маргиТ»). The reference, exactly:
//  • the side is who sent it (the message's own sender), never where its bubble happens to lie;
//  • the time sits right under the message: in the 20 pt added to the row, at its top, under the bubble and what TikTok
//    hangs under it (reactions, «seen»), not at the row's foot (there it read as the next message's time);
//  • an incoming message's time starts at its bubble's left edge (not the avatar's), your own ends at its right edge;
//  • 11 pt, 65 %, white on a dark chat and #161823 on a light one, to the second.
static UIView *CLDMainBubble(UIView *cell) {
    id b = CLDSafeKV(cell, @"mainBubbleView");
    return [b isKindOfClass:UIView.class] && !((UIView *)b).hidden && [(UIView *)b isDescendantOfView:cell] ? b : nil;
}
static BOOL CLDSentByMe(id msg, UIView *cell, CGRect bubble) {
    id v = CLDSafeKV(msg, @"sendFromMe");
    if ([v respondsToSelector:@selector(boolValue)]) return [v boolValue];
    return !CGRectIsNull(bubble) && CGRectGetMidX(bubble) > cell.bounds.size.width / 2;
}

%hook AWEIMMessageBaseCellView
- (void)layoutSubviews {
    %orig;
    @try {
        UIView *me = (UIView *)self;
        UILabel *l = objc_getAssociatedObject(me, kTimeKey);
        id msg = CLDTimeOn() && gTaller && CLDIsPersonMessage(self) ? CLDSafeKV(self, @"message") : nil;
        NSTimeInterval t = msg ? CLDMessageTime(msg) : 0;
        if (t <= 0) { l.hidden = YES; return; }
        if (!l) {
            l = [UILabel new];
            l.userInteractionEnabled = NO;
            l.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightRegular];
            objc_setAssociatedObject(me, kTimeKey, l, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (l.superview != me) [me addSubview:l];
        l.hidden = NO;
        NSString *text = CLDTimeText(t);
        if (![l.text isEqualToString:text]) l.text = text;
        BOOL dark = me.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        l.textColor = dark ? UIColor.whiteColor : [UIColor colorWithRed:0x16 / 255.0 green:0x18 / 255.0 blue:0x23 / 255.0 alpha:1];
        l.alpha = 0.65;
        CGFloat W = me.bounds.size.width, H = me.bounds.size.height;
        UIView *bv = CLDMainBubble(me);
        CGRect bubble = bv ? [bv convertRect:bv.bounds toView:me] : CLDBubbleIn(me, l);
        if (CGRectIsNull(bubble)) bubble = CLDContentIn(me, l);
        // the foot of the message: its bubble and everything TikTok hangs under it.
        // 2.1.47 (owner: «надпись прочитано её перекрывает, возьми прям всё из маргиТ, положение»): «Прочитано» is
        // TikTok's under-cell view (laid out below the bubble's own under-views), which was not looked at, so the time
        // went over it. The reference puts the time in the room it adds BELOW all of the row's content: here the lowest
        // visible thing under the bubble (the named under-views, then any other piece of the row) is the foot.
        CGFloat foot = CGRectIsNull(bubble) ? H - kTimeLine : CGRectGetMaxY(bubble);
        for (NSString *k in @[@"underBubbleView", @"emojiReplyView", @"bigAImojiReactionView", @"underCellView"]) {
            UIView *u = CLDSafeKV(me, k);
            if (![u isKindOfClass:UIView.class] || u.hidden || u.alpha < 0.05 || ![u isDescendantOfView:me] || u.bounds.size.height < 1) continue;
            CGRect f = [u convertRect:u.bounds toView:me];
            if (CGRectGetMinY(f) >= foot - 4) foot = MAX(foot, CGRectGetMaxY(f));
        }
        // 2.1.52 (owner: «если ставишь реакцию, она перекрывает время под сообщением»): a reaction hangs over the bubble's
        // lower edge, so the test above (starting below the bubble) skipped it. Any reaction view of the row now pushes the
        // time below itself.
        {
            NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:me.subviews];
            for (int n = 0; q.count && n < 120; n++) {
                UIView *v = q.firstObject; [q removeObjectAtIndex:0];
                if (v == l || v.hidden || v.alpha < 0.05) continue;
                if ([NSStringFromClass(v.class) containsString:@"Reaction"] && v.bounds.size.height >= 6) {
                    CGRect f = [v convertRect:v.bounds toView:me];
                    if (CGRectGetMaxY(f) <= H - 1) foot = MAX(foot, CGRectGetMaxY(f));
                    continue;
                }
                [q addObjectsFromArray:v.subviews];
            }
        }
        if (!CGRectIsNull(bubble)) {
            NSMutableArray<UIView *> *level = [NSMutableArray arrayWithArray:me.subviews];
            for (int d = 0; d < 3 && level.count; d++) {
                NSMutableArray *next = [NSMutableArray array];
                for (UIView *v in level) {
                    if (v == l || v.hidden || v.alpha < 0.05) continue;
                    CGRect f = [v convertRect:v.bounds toView:me];
                    if (f.size.height >= H - kTimeLine - 1) { [next addObjectsFromArray:v.subviews]; continue; }   // a row-tall box
                    if (f.size.height < 6 || f.size.width < 6) continue;
                    if (CGRectGetMinY(f) >= CGRectGetMaxY(bubble) - 2 && CGRectGetMaxY(f) <= H - 1) foot = MAX(foot, CGRectGetMaxY(f));
                }
                level = next;
            }
        }
        // 2.1.62 (owner: «время в чатах иногда некорректно, налазит»): a row TikTok measured without the added line (a kind
        // of message whose own measurement is not hooked: a sticker, a photo, a voice note) has no room under its content,
        // and the time lay over it. There it is not shown.
        if (foot > H - kTimeLine + 2) {
            static int told;
            if (told++ < 3) CLDLog(@"message time: no room under the content (%.0f of %.0f), not shown", foot, H);
            l.hidden = YES;
            return;
        }
        CGSize ts = [l sizeThatFits:CGSizeMake(200, kTimeLine)];
        BOOL mine = CLDSentByMe(msg, me, bubble);
        CGFloat x = CGRectIsNull(bubble) ? (mine ? W - 16 - ts.width : 16) : mine ? CGRectGetMaxX(bubble) - ts.width : CGRectGetMinX(bubble);
        // under all of it (the reference: the label's bottom where the added room ends); never past the row
        CGFloat y = MIN(foot + kTimeLine - ts.height - 2, H - ts.height - 1);
        CGRect f = CGRectMake(MAX(4, MIN(W - ts.width - 4, x)), round(y), ts.width, ts.height);
        if (!CGRectEqualToRect(l.frame, f)) l.frame = f;
        if (l.layer.zPosition != 50) l.layer.zPosition = 50;   // 2.1.62: on top without moving subviews on every layout
        // 2.1.55 (owner: «при зажатии на своё сообщение на четверть секунды «прочитано» налезает на время»): while the row's
        // parts are animating (the long-press lift, «Прочитано» appearing) the time steps aside and comes back after it.
        BOOL moving = NO;
        NSMutableArray<UIView *> *lv = [NSMutableArray arrayWithArray:me.subviews];
        for (int d = 0; d < 3 && lv.count && !moving; d++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in lv) {
                if (v == l) continue;
                // 2.1.62 (owner: «в чатах время иногда пропадает»): a looping animation in the row (an animated sticker, a
                // flowing nickname, a typing dot) counted as «moving» for ever. Only a short one-off animation does.
                for (NSString *k in v.layer.animationKeys) {
                    CAAnimation *a = [v.layer animationForKey:k];
                    if (a && a.repeatCount < 2 && a.repeatDuration <= 0 && a.duration > 0 && a.duration <= 1.5) { moving = YES; break; }
                }
                if (moving) break;
                [next addObjectsFromArray:v.subviews];
            }
            lv = next;
        }
        static const void *kWaitKey = &kWaitKey;
        NSInteger waited = [objc_getAssociatedObject(me, kWaitKey) integerValue];
        if (moving && waited < 4) {
            objc_setAssociatedObject(me, kWaitKey, @(waited + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            l.alpha = 0;
            __weak UIView *wm = me;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [wm setNeedsLayout]; });
        } else if (!moving && waited) objc_setAssociatedObject(me, kWaitKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class c = objc_getClass("AWEIMMessageBaseCellView");
    if (!c) return;
    %init;
    // only when TikTok measures the row with a double, as written against (else no room, and no time)
    Method m = class_getInstanceMethod(c, @selector(calculateCellHeight));
    char rt[4] = {0};
    if (m) method_getReturnType(m, rt, sizeof rt);
    if (m && rt[0] == 'd' && method_getNumberOfArguments(m) == 2) { %init(TimeHeight); gTaller = YES; }
    if (!gTaller) return;
    // the rows that measure themselves: hooked only where the class has a measurement of its own, with the same shape
    BOOL (^own)(NSString *) = ^BOOL(NSString *name) {
        Class k = objc_getClass(name.UTF8String);
        if (!k) return NO;
        Method km = class_getInstanceMethod(k, @selector(calculateCellHeight)), sm = class_getInstanceMethod(class_getSuperclass(k), @selector(calculateCellHeight));
        char t[4] = {0};
        if (km) method_getReturnType(km, t, sizeof t);
        return km && km != sm && t[0] == 'd';
    };
    if (own(@"AWEIMUserMessageCellView")) %init(TimeHeightUser);
    if (own(@"AWEIMTextMessageCellView")) %init(TimeHeightText);
    if (own(@"AWEIMCommonReplyMessageCellView")) %init(TimeHeightReply);
}
