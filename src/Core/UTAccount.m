// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import "UTAccount.h"
#import "CLDSafeKV.h"
#import <objc/message.h>

@implementation UTAccount
+ (instancetype)shared {
    static UTAccount *s; static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [UTAccount new]; });
    return s;
}

+ (NSString *)normalizeUsername:(NSString *)raw {
    if (![raw isKindOfClass:NSString.class]) return nil;
    NSString *u = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    while ([u hasPrefix:@"@"]) u = [u substringFromIndex:1];
    u = u.lowercaseString;
    return u.length ? u : nil;
}

+ (NSString *)normalizeUID:(NSString *)raw {
    if ([raw isKindOfClass:NSNumber.class]) raw = [(NSNumber *)raw stringValue];
    if (![raw isKindOfClass:NSString.class]) return nil;
    NSString *d = [[raw componentsSeparatedByCharactersInSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet]
                   componentsJoinedByString:@""];
    return d.length ? d : nil;
}

static id CLDKVC(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

- (NSString *)usernameFromUser:(id)user {
    // 47.5.0 keeps the @handle in AWEUserModel.customID (there is no uniqueId ivar);
    // the others cover IM/contact models.
    for (NSString *k in @[@"customID", @"uniqueIDForShow", @"uniqueId", @"uniqueID", @"unique_id"]) {
        NSString *u = [UTAccount normalizeUsername:CLDKVC(user, k)];
        if (u) return u;
    }
    return nil;
}

- (NSString *)uidFromUser:(id)user {
    for (NSString *k in @[@"userID", @"uid", @"userId"]) {
        NSString *u = [UTAccount normalizeUID:CLDKVC(user, k)];
        if (u) return u;
    }
    return nil;
}

- (id)currentUserModel {
    id cur = nil;
    @try {
        Class cls = objc_getClass("AWEUser");
        SEL sel = sel_registerName("currentUser");
        if (cls && [cls respondsToSelector:sel]) cur = ((id (*)(Class, SEL))objc_msgSend)(cls, sel);
        if (!cur) {
            // Fallback: -[[AWEUserService sharedService] currentLoginUser]
            Class svc = objc_getClass("AWEUserService");
            SEL shared = sel_registerName("sharedService"), login = sel_registerName("currentLoginUser");
            id s = (svc && [svc respondsToSelector:shared]) ? ((id (*)(Class, SEL))objc_msgSend)(svc, shared) : nil;
            if ([s respondsToSelector:login]) cur = ((id (*)(id, SEL))objc_msgSend)(s, login);
        }
    } @catch (__unused NSException *e) { cur = nil; }
    return cur;
}

- (NSString *)currentUsername { return [self usernameFromUser:[self currentUserModel]]; }
- (NSString *)currentUID      { return [self uidFromUser:[self currentUserModel]]; }
@end
