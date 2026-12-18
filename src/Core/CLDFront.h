// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// 2.1.54 (owner: «мод в рандом момент зависает», «при заходе на профиль через поиск»): moving a view to the top marks
// its parent for layout again. A layout hook that moved its views up on every pass (several of them in turn) never let
// the layout settle, and the screen froze. These move only when the order is not already right.
#pragma once
#import <UIKit/UIKit.h>

static inline void CLDFront(UIView *parent, UIView *v) {
    if (v && v.superview == parent && parent.subviews.lastObject != v) [parent bringSubviewToFront:v];
}
// The views end up on top in this order (the last one topmost); nothing moves when they already are.
static inline void CLDFrontAll(UIView *parent, NSArray<UIView *> *views) {
    NSMutableArray *mine = [NSMutableArray array];
    for (UIView *v in views) if (v.superview == parent) [mine addObject:v];
    NSArray *subs = parent.subviews;
    if (mine.count > subs.count) return;
    if ([[subs subarrayWithRange:NSMakeRange(subs.count - mine.count, mine.count)] isEqualToArray:mine]) return;
    for (UIView *v in mine) [parent bringSubviewToFront:v];
}
