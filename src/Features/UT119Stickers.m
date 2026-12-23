#import <PhotosUI/PhotosUI.h>
#import <CommonCrypto/CommonDigest.h>
#import <ImageIO/ImageIO.h>
#import "CLDTheme.h"
#import "CLDShapes.h"
#import "CLDSettings.h"
extern BOOL CLDModDisabled(void);
@interface UT119Stickers:NSObject<PHPickerViewControllerDelegate>
@property(nonatomic,weak) UITextView *input;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,weak) UIViewController *host;
@end
@implementation UT119Stickers
- (void)begin:(NSNotification *)note {
    [self.button removeFromSuperview];
    UITextView *v=note.object;
    if(![CLDSettings.shared boolForKey:@"ut.stickers"])return;
    BOOL eligible=NO;
    UIResponder *r=v;
    while(r && ![r isKindOfClass:UIViewController.class]){
        NSString *name=NSStringFromClass(r.class);
        if([name containsString:@"CommentInput"]||[name containsString:@"ChatInput"]||[name containsString:@"CoreAreaTextView"])eligible=YES;
        r=r.nextResponder;
    }
    if(!eligible||!r)return;
    self.input=v;self.host=(UIViewController *)r;
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setImage:[UIImage systemImageNamed:@"face.smiling"] forState:UIControlStateNormal];
    b.accessibilityLabel=@"Свои стикеры";b.tintColor=CLDTheme.shared.textPrimary;
    b.backgroundColor=CLDTheme.shared.surface;b.layer.cornerRadius=20;
    [b addTarget:self action:@selector(show) forControlEvents:UIControlEventTouchUpInside];
    self.button=b;UIWindow *w=v.window;
    [w addSubview:b];b.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[b.widthAnchor constraintEqualToConstant:40],[b.heightAnchor constraintEqualToConstant:40],[b.trailingAnchor constraintEqualToAnchor:w.trailingAnchor constant:-12],[b.bottomAnchor constraintEqualToAnchor:w.keyboardLayoutGuide.topAnchor constant:-72]]];
}
- (void)end:(NSNotification *)n {if(n.object==self.input)[self.button removeFromSuperview];}
- (NSURL *)folder {
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *dir=[[[fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask] firstObject] URLByAppendingPathComponent:@"UnityTokStickers" isDirectory:YES];
    [fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
- (void)library {
    UIViewController *sheet=[UIViewController new];sheet.title=@"Мои стикеры";
    sheet.view.backgroundColor=CLDTheme.shared.bg;
    UIScrollView *scroll=[[UIScrollView alloc]initWithFrame:sheet.view.bounds];
    scroll.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [sheet.view addSubview:scroll];
    UIStackView *stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=10;
    stack.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-16],[stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],[stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32]]];
    NSArray *urls=[NSFileManager.defaultManager contentsOfDirectoryAtURL:self.folder includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    UILabel *hint=[UILabel new];hint.numberOfLines=0;hint.textColor=CLDTheme.shared.textPrimary;
    hint.text=urls.count?@"Нажми для вставки. Удерживай, чтобы удалить.":@"После импорта фото, фигуры и GIF появятся здесь.";
    [stack addArrangedSubview:hint];
    __weak UIViewController *weak=sheet;
    UIStackView *line=nil;NSInteger n=0;
    for(NSURL *url in urls){
        if(![@[@"png",@"gif"] containsObject:url.pathExtension])continue;
        if(n++%3==0){
            line=[UIStackView new];line.distribution=UIStackViewDistributionFillEqually;line.spacing=8;
            [line.heightAnchor constraintEqualToConstant:108].active=YES;[stack addArrangedSubview:line];
        }
        UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.layer.cornerRadius=22;b.clipsToBounds=YES;
        b.backgroundColor=CLDTheme.shared.surface;b.imageView.contentMode=UIViewContentModeScaleAspectFit;
        b.accessibilityLabel=[NSString stringWithFormat:@"Стикер %ld",(long)n];[line addArrangedSubview:b];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
            CGImageSourceRef source=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
            if(!source)return;
            CGImageRef thumb=CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@240});
            CFRelease(source);
            if(!thumb)return;
            UIImage *img=[UIImage imageWithCGImage:thumb];CGImageRelease(thumb);
            dispatch_async(dispatch_get_main_queue(),^{[b setImage:img forState:UIControlStateNormal];});
        });
        __weak UIButton *wb=b;
        b.menu=[UIMenu menuWithChildren:@[[UIAction actionWithTitle:@"Удалить" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(UIAction *a){
            if([NSFileManager.defaultManager removeItemAtURL:url error:nil]){wb.enabled=NO;wb.alpha=.15;}
        }]]];
        [b addAction:[UIAction actionWithHandler:^(UIAction *a){
            [weak dismissViewControllerAnimated:YES completion:^{
                [self put:[NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil] gif:[url.pathExtension isEqual:@"gif"]];
            }];
        }] forControlEvents:UIControlEventTouchUpInside];
    }
    while(line && n++%3)[line addArrangedSubview:[UIView new]];
    sheet.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone primaryAction:[UIAction actionWithHandler:^(UIAction *a){[weak dismissViewControllerAnimated:YES completion:nil];}]];
    [self.host presentViewController:[[UINavigationController alloc]initWithRootViewController:sheet] animated:YES completion:nil];
}
- (void)put:(NSData *)data gif:(BOOL)gif {
    if(!data.length || data.length>12000000 || ![UIImage imageWithData:data]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Не удалось открыть стикер" message:@"Проверь ссылку и размер файла до 12 МБ." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"ОК" style:UIAlertActionStyleCancel handler:nil]];
        [self.host presentViewController:a animated:YES completion:nil];return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);
        NSMutableString *name=[NSMutableString string];
        for(int i=0;i<32;i++)[name appendFormat:@"%02x",digest[i]];
        NSURL *url=[self.folder URLByAppendingPathComponent:[name stringByAppendingPathExtension:gif?@"gif":@"png"]];
        if(![NSFileManager.defaultManager fileExistsAtPath:url.path])[data writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:nil];
    });
    [UIPasteboard.generalPasteboard setData:data forPasteboardType:gif?@"com.compuserve.gif":@"public.png"];
    UITextView *v=self.input;
    if(v.window && [v becomeFirstResponder] && [v canPerformAction:@selector(paste:) withSender:nil])[v paste:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSItemProvider *provider=results.firstObject.itemProvider;
    [picker dismissViewControllerAnimated:YES completion:^{
        if([provider hasItemConformingToTypeIdentifier:@"com.compuserve.gif"]){
            [provider loadDataRepresentationForTypeIdentifier:@"com.compuserve.gif" completionHandler:^(NSData *data,NSError *error){
                dispatch_async(dispatch_get_main_queue(),^{[self put:data gif:YES];});
            }];
            return;
        }
        [provider loadObjectOfClass:UIImage.class completionHandler:^(id obj,NSError *err){
            NSData *d=[obj isKindOfClass:UIImage.class]?UIImagePNGRepresentation(obj):nil;
            dispatch_async(dispatch_get_main_queue(),^{[self put:d gif:NO];});
        }];
    }];
}
- (void)show {
    UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"Свои стикеры" message:@"Изображение копируется и вставляется, если TikTok разрешает вставку." preferredStyle:UIAlertControllerStyleActionSheet];
    menu.popoverPresentationController.sourceView=self.host.view;menu.popoverPresentationController.sourceRect=[self.button convertRect:self.button.bounds toView:self.host.view];
    [menu addAction:[UIAlertAction actionWithTitle:@"Мои стикеры" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[self library];}]];
    NSArray *names=@[@"Фото",@"GIF по ссылке GIPHY",@"Цветок",@"Звезда",@"Печенье"];
    for(NSInteger i=0;i<5;i++)[menu addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        if(!i){
            PHPickerConfiguration *c=[PHPickerConfiguration new];c.filter=PHPickerFilter.imagesFilter;
            PHPickerViewController *p=[[PHPickerViewController alloc]initWithConfiguration:c];p.delegate=self;
            [self.host presentViewController:p animated:YES completion:nil];
        }else if(i==1){
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Ссылка GIPHY" message:@"Вставь ссылку на GIF или страницу стикера" preferredStyle:UIAlertControllerStyleAlert];
            [a addTextFieldWithConfigurationHandler:nil];__weak UIAlertController *weak=a;
            [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
            [a addAction:[UIAlertAction actionWithTitle:@"Загрузить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *ok){
                NSURL *url=[NSURL URLWithString:weak.textFields.firstObject.text];
                NSString *key=[url.lastPathComponent.stringByDeletingPathExtension componentsSeparatedByString:@"-"].lastObject;
                if([key isEqual:@"giphy"])key=url.URLByDeletingLastPathComponent.lastPathComponent;
                if(!([url.host isEqual:@"giphy.com"]||[url.host hasSuffix:@".giphy.com"])||!key.length||[key rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].location!=NSNotFound){[self put:nil gif:YES];return;}
                NSURL *gif=[NSURL URLWithString:[NSString stringWithFormat:@"https://media.giphy.com/media/%@/giphy.gif",key]];
                [[NSURLSession.sharedSession dataTaskWithURL:gif completionHandler:^(NSData *d,NSURLResponse *res,NSError *e){
                    dispatch_async(dispatch_get_main_queue(),^{[self put:[res.MIMEType isEqual:@"image/gif"]?d:nil gif:YES];});
                }] resume];
            }]];
            [self.host presentViewController:a animated:YES completion:nil];
        }else{
            UIGraphicsImageRenderer *rend=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(150,150)];
            [self put:[rend PNGDataWithActions:^(UIGraphicsImageRendererContext *ctx){
                [CLDTheme.shared.accentBright setFill];
                [[CLDShapes sparkPathInRect:CGRectMake(6,6,138,138) lobes:i==2?7:i==3?5:12 amplitude:i==3?.29:.12] fill];
            }] gif:NO];
        }
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self.host presentViewController:menu animated:YES completion:nil];
}
@end
__attribute__((constructor)) static void UT119Start(void){
    dispatch_async(dispatch_get_main_queue(),^{
        if(CLDModDisabled())return;
        static UT119Stickers *stickers;stickers=[UT119Stickers new];
        [NSNotificationCenter.defaultCenter addObserver:stickers selector:@selector(begin:) name:UITextViewTextDidBeginEditingNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:stickers selector:@selector(end:) name:UITextViewTextDidEndEditingNotification object:nil];
    });
}


#import <objc/runtime.h>
void UT119MountLibrary(UIView *panel){
    static char key;
    UIButton *button=objc_getAssociatedObject(panel,&key);
    if(![CLDSettings.shared boolForKey:@"ut.stickers"]){button.hidden=YES;return;}
    if(panel.bounds.size.width<150 || panel.bounds.size.height<80)return;
    if(!button){
        button=[UIButton buttonWithType:UIButtonTypeSystem];
        button.accessibilityLabel=@"Мои стикеры";
        [button setImage:[UIImage systemImageNamed:@"square.stack.3d.up.fill"] forState:UIControlStateNormal];
        button.layer.cornerRadius=21;
        objc_setAssociatedObject(panel,&key,button,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        __weak UIButton *weak=button;
        [button addAction:[UIAction actionWithHandler:^(UIAction *action){
            UIButton *anchor=weak;
            UIResponder *owner=anchor;
            while(owner && ![owner isKindOfClass:UIViewController.class])owner=owner.nextResponder;
            UIViewController *vc=(UIViewController *)owner;
            if(!vc||vc.presentedViewController)return;
            UT119Stickers *picker=[UT119Stickers new];
            picker.host=vc;
            static char pickerKey;
            objc_setAssociatedObject(vc,&pickerKey,picker,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSMutableArray *q=[(vc.parentViewController.viewIfLoaded?:vc.view).subviews mutableCopy];
            for(NSUInteger i=0;i<q.count && i<700;i++){
                UIView *v=q[i];if(v.hidden || !v.window)continue;
                NSString *cls=NSStringFromClass(v.class);
                if([v isKindOfClass:UITextView.class] && ([cls containsString:@"CommentInputTextView"]||[cls containsString:@"ChatInputTextView"]||[cls containsString:@"CoreAreaTextView"])){
                    picker.input=(UITextView *)v;break;
                }
                if(q.count<700)[q addObjectsFromArray:v.subviews];
            }
            picker.button=anchor;
            [picker show];
        }] forControlEvents:UIControlEventTouchUpInside];
        [panel addSubview:button];
    }
    button.hidden=NO;button.tintColor=CLDTheme.shared.accentBright;
    button.backgroundColor=CLDTheme.shared.surface;
    button.frame=CGRectMake(panel.bounds.size.width-52,panel.bounds.size.height-panel.safeAreaInsets.bottom-50,42,42);
}
