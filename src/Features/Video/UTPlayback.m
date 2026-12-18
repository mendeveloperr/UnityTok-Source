#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"

extern id UTVisibleEngine(UIWindow *window);

static BOOL UTHeadphones(AVAudioSessionRouteDescription *route) {
    for (AVAudioSessionPortDescription *port in route.outputs) {
        if ([port.portType isEqual:AVAudioSessionPortHeadphones] ||
            [port.portType isEqual:AVAudioSessionPortBluetoothA2DP] ||
            [port.portType isEqual:AVAudioSessionPortBluetoothHFP] ||
            [port.portType isEqual:AVAudioSessionPortBluetoothLE]) return YES;
    }
    return NO;
}

void UTObserveHeadphones(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:AVAudioSessionRouteChangeNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if (![CLDSettings.shared boolForKey:@"feed.smartPause"] ||
            [note.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue] != AVAudioSessionRouteChangeReasonOldDeviceUnavailable ||
            !UTHeadphones(note.userInfo[AVAudioSessionRouteChangePreviousRouteKey]) ||
            UTHeadphones(AVAudioSession.sharedInstance.currentRoute)) return;
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
            id engine = UTVisibleEngine(((UIWindowScene *)scene).keyWindow);
            if ([CLDSafeKV(engine, @"playbackState") integerValue] == 1 && [engine respondsToSelector:@selector(pause)]) {
                ((void (*)(id, SEL))objc_msgSend)(engine, @selector(pause));
                return;
            }
        }
    }];
}
