// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import <Foundation/Foundation.h>
@interface UTAccount : NSObject
+ (instancetype)shared;
- (NSString *)currentUID;
- (NSString *)currentUsername;
- (id)currentUserModel;
- (NSString *)uidFromUser:(id)user;
@end
