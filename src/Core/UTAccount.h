// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
#import <Foundation/Foundation.h>
@interface UTAccount : NSObject
+ (instancetype)shared;
- (NSString *)currentUID;
- (NSString *)currentUsername;
- (id)currentUserModel;
- (NSString *)uidFromUser:(id)user;
@end
