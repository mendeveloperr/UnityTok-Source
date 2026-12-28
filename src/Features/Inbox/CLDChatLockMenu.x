// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "UTAccount.h"
#import "CLDLoc.h"

BOOL CLDModDisabled(void);
static NSString *gMenuOwner, *gMenuPeer, *gMenuHandle;

static NSString *UTLockPeer(id model,NSString *owner) {
    id p = CLDSafeKV(model, @"peerID");
    if ([p isKindOfClass:NSNumber.class]) p = [p stringValue];
    if ([p isEqual:@"0"]) p = nil;
    if (![p isKindOfClass:NSString.class] || ![p length]) {
        id u = CLDSafeKV(model, @"peerUser");
        p = [UTAccount.shared uidFromUser:u];
    }
    if ([p isKindOfClass:NSString.class] && [p longLongValue]>0) return p;
    for(id source in @[CLDSafeKV(model,@"conversation") ?: NSNull.null, model ?: NSNull.null]){
        if(source==NSNull.null)continue;
        id cid=CLDSafeKV(source,@"conversationID") ?: CLDSafeKV(source,@"conversationId");
        if(![cid isKindOfClass:NSString.class] || ![cid hasPrefix:@"0:1:"])continue;
        NSArray *parts=[cid componentsSeparatedByString:@":"];
        if(parts.count!=4)continue;
        if([parts[2] isEqual:owner] && [parts[3] longLongValue]>0)return parts[3];
        if([parts[3] isEqual:owner] && [parts[2] longLongValue]>0)return parts[2];
    }
    return nil;
}
static CFTimeInterval gMenuAt;
BOOL CLDChatIsLocked(NSString *handle, NSString *peer);      // CLDPrivacy.x (2.1.45)
void CLDToggleChatLock(NSString *handle, NSString *peer);
static const void *kTUXLockKey = &kTUXLockKey;
static void CLDAddLockToTUX(UIViewController *menu, BOOL reload) {
    NSString *owner=gMenuOwner, *peer=gMenuPeer, *handle=gMenuHandle;
    if(!owner.length || ![owner isEqual:UTAccount.shared.currentUID] ||
       CACurrentMediaTime()-gMenuAt>2.5 || objc_getAssociatedObject(menu,kTUXLockKey))return;
    Class ac = NSClassFromString(@"_TtC8TUXSwift13TUXMenuAction");
    SEL add = NSSelectorFromString(@"addAction:"), setTitle = NSSelectorFromString(@"setTitle:");
    SEL setHandler = NSSelectorFromString(@"setHandler:"), setLeft = NSSelectorFromString(@"setLeftImage:");
    if (!ac || ![menu respondsToSelector:add] || ![ac instancesRespondToSelector:setTitle] || ![ac instancesRespondToSelector:setHandler]) return;
    gMenuOwner=nil; gMenuPeer=nil; gMenuHandle=nil;
    if (handle.length || peer.length) {
        BOOL locked = CLDChatIsLocked(handle,peer);
        id lk = [ac new];
        ((void (*)(id, SEL, id))objc_msgSend)(lk, setTitle, locked ? CLDL(@"Убрать пароль с чата") : CLDL(@"Пароль на чат"));
        if ([lk respondsToSelector:setLeft])
            ((void (*)(id, SEL, id))objc_msgSend)(lk, setLeft, [[UIImage systemImageNamed:locked ? @"lock.open" : @"lock"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]);
        void (^lockTap)(id) = ^(__unused id x) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if ([owner isEqual:UTAccount.shared.currentUID]) CLDToggleChatLock(handle,peer); });
        };
        ((void (*)(id, SEL, id))objc_msgSend)(lk, setHandler, [lockTap copy]);
        ((void (*)(id, SEL, id))objc_msgSend)(menu, add, lk);
    }
    objc_setAssociatedObject(menu, kTUXLockKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    SEL rel = NSSelectorFromString(@"reload");
    if (reload && [menu respondsToSelector:rel]) ((void (*)(id, SEL))objc_msgSend)(menu, rel);
}

%group LockMenu
%hook AWEIMInboxDMSectionController
- (id)menuActionsFor:(id)chat {
    gMenuOwner=nil;
    id orig=%orig;
    @try {
        NSString *owner=UTAccount.shared.currentUID;
        if(owner.longLongValue<=0 || ![orig isKindOfClass:NSArray.class] || ![orig count])return orig;
        id u=CLDSafeKV(chat,@"peerUser");
        NSString *handle = nil;
        for (NSString *k in @[@"uniqueID", @"customID", @"uniqueId"]) {
            id h = CLDSafeKV(u, k);
            if ([h isKindOfClass:NSString.class] && [h length]) { handle = [(NSString *)h lowercaseString]; break; }
        }
        gMenuPeer=UTLockPeer(chat,owner);
        gMenuHandle=handle;
        if(handle.length || gMenuPeer.length){gMenuOwner=[owner copy];gMenuAt=CACurrentMediaTime();}
    } @catch (__unused NSException *e) {}
    return orig;
}
%end
%end

%group LockTUX
%hook TUXMenu
- (void)viewDidLoad {
    @try { CLDAddLockToTUX((UIViewController *)self, NO); } @catch (__unused NSException *e) {}
    %orig;
}
- (void)viewWillAppear:(BOOL)animated {
    @try { CLDAddLockToTUX((UIViewController *)self, YES); } @catch (__unused NSException *e) {}
    %orig;
}
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    Class dm = NSClassFromString(@"AWEIMInboxDMSectionController");
    if(!dm)return;
    Method mm = class_getInstanceMethod(dm, NSSelectorFromString(@"menuActionsFor:"));
    char mrt[4] = {0};
    if (mm) method_getReturnType(mm, mrt, sizeof mrt);
    if (mm && mrt[0] == '@' && method_getNumberOfArguments(mm) == 3) {
        %init(LockMenu);
        Class tux = NSClassFromString(@"_TtC8TUXSwift7TUXMenu");
        if (tux && [tux isSubclassOfClass:UIViewController.class]) %init(LockTUX, TUXMenu = tux);
    }
}
