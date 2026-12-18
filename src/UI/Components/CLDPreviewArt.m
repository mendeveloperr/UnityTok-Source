// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
//
// 2.1.30 (owner: «остальные превью меню эталона: телефон с ambient, кот, рамки»). The reference draws its settings as
// small live pictures; these are UnityTok's own, of UnityTok's switches. A picture eases to the new state of a switch in
// about 0.3 s (a time constant of 90 ms), at once with Reduce Motion.
#import "CLDPreviewArt.h"
#import "UTAccount.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"
#import "CLDSettings.h"
#import "CLDShapes.h"
#import "CLDLoc.h"

UIImage *CLDAvatarFramePreview(NSInteger kind);
UIImage *CLDFramePreviewImage(NSString *fid, NSInteger shape, BOOL spin, BOOL dark, CGFloat *span);   // CLDAvatarHook.x

#pragma mark - the avatar

@implementation CLDAvatarArt {
    CALayer *_pic, *_glow;
    NSURLSessionDataTask *_request;
    NSUInteger _generation;
    CAShapeLayer *_mask;
}

+ (instancetype)art {
    CLDAvatarArt *a = [[self alloc] initWithFrame:CGRectMake(0, 0, 300, 150)];
    return a;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = CLDL(@"Как выглядит аватарка");
        _glow = [CALayer layer];
        _glow.contentsGravity = kCAGravityResizeAspect;
        _pic = [CALayer layer];
        _pic.contentsGravity = kCAGravityResizeAspectFill;
        _pic.masksToBounds = YES;
        _mask = [CAShapeLayer layer];
        _pic.mask = _mask;
        [self.layer addSublayer:_glow];
        [self.layer addSublayer:_pic];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:) name:CLDSettingsDidChangeNotification object:nil];
    }
    return self;
}
- (void)dealloc {
    [_request cancel];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_request cancel];
    _request = nil;
    _generation++;
    if (!self.window) return;
    self.picture = [UIImage systemImageNamed:@"person.crop.circle.fill"];
    id user = UTAccount.shared.currentUserModel;
    NSString *uid = [UTAccount.shared uidFromUser:user];
    NSMutableOrderedSet *urls = [NSMutableOrderedSet orderedSet];
    for (NSString *key in @[@"avatarMedium",@"avatar300x300",@"avatarLarger",@"avatarThumb",@"avatar168x168"]) {
        id avatar = CLDSafeKV(user,key);
        for (NSString *field in @[@"URLList",@"urlList",@"originURLList"]) {
            id list = CLDSafeKV(avatar,field);
            if (![list isKindOfClass:NSArray.class]) continue;
            for (id item in list) {
                NSURL *url = [item isKindOfClass:NSURL.class] ? item :
                    ([item isKindOfClass:NSString.class] ? [NSURL URLWithString:item] : nil);
                if ([url.scheme.lowercaseString isEqual:@"https"] && url.host.length) [urls addObject:url];
            }
        }
    }
    if (urls.count) [self loadAvatar:urls.array at:0 uid:uid];
}
- (void)loadAvatar:(NSArray<NSURL *> *)urls at:(NSUInteger)index uid:(NSString *)uid {
    if (index >= urls.count || index >= 6) return;
    static NSCache *cache;
    if (!cache) { cache = [NSCache new]; cache.countLimit = 4; }
    NSString *key = [NSString stringWithFormat:@"%@/%@",uid,urls[index].absoluteString];
    UIImage *cached = [cache objectForKey:key];
    if (cached) { self.picture = cached; return; }
    NSUInteger generation = _generation;
    __weak typeof(self) weak = self;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:urls[index]];
    req.timeoutInterval = 6;
    req.HTTPShouldHandleCookies = NO;
    _request = [NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error.code == NSURLErrorCancelled) return;
        UIImage *image = !error && data.length ? [UIImage imageWithData:data] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) art = weak;
            if (!art || !art.window || generation != art->_generation) return;
            art->_request = nil;
            if (uid.length && ![uid isEqual:UTAccount.shared.currentUID]) return;
            if (!image) { [art loadAvatar:urls at:index+1 uid:uid]; return; }
            [cache setObject:image forKey:key];
            art.picture = image;
        });
    }];
    [_request resume];
}
- (void)changed:(__unused NSNotification *)n { dispatch_async(dispatch_get_main_queue(), ^{ [self setNeedsLayout]; }); }
- (void)setPicture:(UIImage *)picture { _picture = picture; [self setNeedsLayout]; }
- (void)setFramed:(BOOL)framed { _framed = framed; [self setNeedsLayout]; }
- (void)setFrameID:(NSString *)frameID { _frameID = [frameID copy]; [self setNeedsLayout]; }

- (void)layoutSubviews {
    [super layoutSubviews];
    CLDSettings *s = CLDSettings.shared;
    NSInteger shape = [s boolForKey:@"feature.avatarShape"] ? [s integerForKey:@"avatar.shape"] : 0;
    BOOL spin = shape != 0 && [s boolForKey:@"feature.avatarShape"] && [s boolForKey:@"avatar.spin"];
    double secs = [[s objectForKey:@"avatar.spinSpeed"] doubleValue];
    if (!(secs >= 1 && secs <= 30)) secs = 8;
    CGFloat d = MIN(96, self.bounds.size.height - 24);
    CGRect a = CGRectMake((self.bounds.size.width - d) / 2, (self.bounds.size.height - d) / 2, d, d);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _pic.frame = a;
    _pic.contents = (__bridge id)(self.picture.CGImage);
    _pic.backgroundColor = self.picture ? nil : [CLDTheme.shared.accentBright colorWithAlphaComponent:0.5].CGColor;
    _mask.frame = _pic.bounds;
    CGRect in = _pic.bounds;
    _mask.path = (spin ? [CLDShapes spinPathForShape:shape inRect:in] : [CLDShapes avatarPathForShape:shape inRect:in]).CGPath;
    // the frame worn, in the avatar's shape; its picture's side in avatar diameters comes with it
    NSString *fid = self.frameID ?: (self.framed ? @"rays" : nil);
    CGFloat span = 2;
    UIImage *fimg = fid ? CLDFramePreviewImage(fid, shape, spin, self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark, &span) : nil;
    _glow.frame = CGRectInset(a, -d * (span - 1) / 2, -d * (span - 1) / 2);
    _glow.contents = (__bridge id)fimg.CGImage;
    _glow.contentsGravity = kCAGravityResizeAspect;
    _glow.zPosition = [fid isEqualToString:@"rays"] ? 0 : 5;   // the glow under the picture, the others over it
    [CATransaction commit];
    [CLDShapes spinLayer:_glow seconds:secs on:spin && ([fid isEqualToString:@"rays"] || [fid isEqualToString:@"lace"])];
    [CLDShapes spinLayer:_mask seconds:secs on:spin && !NO /* 2.1.31: Reduce Motion does not change the mod (owner) */ base:_pic];
}
@end
