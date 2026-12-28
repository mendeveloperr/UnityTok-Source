#import "UTAudience.h"

static NSString *const UTEndpoint = @"https://unitytok-active-117-8dcb08c.nity-ok.workers.dev/v1/active";
static NSString *const UTLastPing = @"ut.audience.success";
static NSString *const UTDevice = @"ut.audience.random";
static NSURLSessionDataTask *request;
// Automatic installation count. Do not write a consent state or use a TikTok account ID.
static void UTRefresh(void) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if(request)return;
    NSTimeInterval age = NSDate.date.timeIntervalSince1970 - [d doubleForKey:UTLastPing];
    if(age>=0 && age<43200)return;
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:UTEndpoint]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12];
    NSString *token=[d stringForKey:UTDevice];
    if(!token.length || age>=30*86400){
        token=NSUUID.UUID.UUIDString;
        [d setObject:token forKey:UTDevice];
    }
    r.HTTPMethod=@"POST";
    r.HTTPBody=[token dataUsingEncoding:NSUTF8StringEncoding];
    [r setValue:@"text/plain" forHTTPHeaderField:@"Content-Type"];
    static NSURLSession *session;
    if (!session) {
        NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.HTTPCookieStorage = nil;
        cfg.URLCredentialStorage = nil;
        cfg.URLCache = nil;
        session = [NSURLSession sessionWithConfiguration:cfg];
    }
    request = [session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *err) {
        BOOL ok=!err && [(NSHTTPURLResponse *)response statusCode]==200;
        dispatch_async(dispatch_get_main_queue(), ^{
            request=nil;
            if(ok)[d setDouble:NSDate.date.timeIntervalSince1970 forKey:UTLastPing];
        });
    }];
    [request resume];
}
void UTAudienceStart(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
        UTRefresh();
    }];
    dispatch_async(dispatch_get_main_queue(), ^{ if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)UTRefresh(); });
}
