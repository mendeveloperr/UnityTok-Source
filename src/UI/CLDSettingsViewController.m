#import "UTSwitchArt.h"
// UnityTok — modified version. Original code © 2025-2026 its original authors.
#import "UTMotion.h"
#import "UnityTokPreferences.h"
#import "CLDFiles.h"
#import "CLDSettingsViewController.h"
#import "CLDColorPicker.h"
#import "UnityTokPalette.h"
#import "CLDLoc.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
#import "UTNothingGlyph.h"
#import "CLDSurfaceView.h"
#import "CLDRowView.h"
#import "CLDSealToggle.h"
#import "CLDSheet.h"
#import "CLDInfoCard.h"
#import "CLDTileGrid.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <unistd.h>
#import "UTAccount.h"
#import "CLDVersion.h"
#import "CLDMorphLoader.h"
#import "CLDRegionHook.h"
#import "CLDStreak.h"
#import "CLDRuntimeScanner.h"
#import "CLDShapes.h"
#import "CLDDownloader.h"
#import "CLDDownloadHUD.h"
#import "CLDKonata.h"
#import "UTScrollEffect.h"
#import "CLDPickerHost.h"
#import "CLDSparkChip.h"
#import "CLDSectionArt.h"
BOOL CLDLockBioAvailable(void);
NSURL *CLDParticleOwnURL(void);
NSString *CLDLockBioName(void);
#import "CLDCatAsset.h"
#import "CLDPreviewArt.h"
extern void UTShowHoliday(UIViewController *,BOOL,BOOL);
extern UIView *UTGarlandPanel(void);
extern void UTDecorateTree(CALayer *,NSArray *,BOOL);
#import "CLDPreviewAvatar.h"
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <objc/runtime.h>
UIImage *CLDAvatarFramePreview(NSInteger kind);
NSString *CLDCrashReportText(NSUInteger maxFiles);
BOOL CLDStreakClosed(void);
NSData *CLDEmojiFixSpacing(NSData *font);
UIImage *CLDLiftSubject(UIImage *img);
void UTShareMarkedScreenshot(UIViewController *host);
void CLDPickPhoto(UIViewController *host, void (^done)(UIImage *img));
void CLDSendBugReport(NSString *text, UIImage *photo, void (^done)(BOOL ok, NSString *msg));   // CLDAutoReport.m (2.1.62)
NSURL *CLDEmojiDir(void);
NSURL *CLDEmojiFileFor(NSString *name);
BOOL CLDEmojiFileUsable(NSURL *url);
UIImage *CLDEmojiPreview(NSURL *url);
NSArray<NSString *> *CLDTopTabsKnown(void);
UIView *CLDTopTabsPreview(void);
UIView *CLDTakoPreview(void);
NSString *CLDCommentBGSet(NSURL *src);               // CLDCommentBackground.x (2.1.4)
NSArray<NSString *> *CLDSponsorIDs(void);             // CLDSponsorSkip.x (2.1.4)
BOOL CLDSponsorSpeechPossible(NSArray<NSString *> *phrases);   // CLDSponsorSpeech.m (2.1.7)
NSString *CLDSponsorName(NSString *sid);
void CLDShowFlagsEditor(UIViewController *from);      // CLDFlagsEditor.m (2.1.4)
BOOL CLDLockIsSet(void);                              // CLDPrivacy.x (2.1.4)
void CLDLockSet(NSString *password, NSString *codeWord);
void CLDLockPrompt(void (^unlocked)(void));
NSString *CLDMoodName(NSInteger v);                 // CLDFeedButtons.x (0.98)
void CLDMoodPick(UIViewController *from);
void CLDMoodSearch(UIViewController *from);
UIView *CLDMotionFXPreview(NSInteger kind);
void CLDScreamerShowNow(void);
BOOL CLDScreamerHasImage(void);
BOOL CLDScreamerHasSound(void);
void CLDScreamerSaveImage(UIImage *img);
void CLDParticleSaveImage(UIImage *img);
BOOL CLDParticleHasOwn(void);
void CLDScreamerReset(void);
void CLDScreamerPickSound(UIViewController *host, void (^done)(NSString *));
UIImage *CLDScreamerPreviewImage(void);
UIImage *CLDEmojiSystemPreview(void);
BOOL CLDFontIsCBDT(NSData *font);
NSData *CLDConvertCBDTToSbix(NSData *font);
void CLDOfflineApply(long long n);
void CLDDeleteAllReposts(UIViewController *host);
#import <CoreText/CoreText.h>
#import <objc/message.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// Feature-flag keys (shared with hooks as those features land)
static NSString * const kFlagDownloads  = @"feature.downloads";
static NSString * const kFlagHideAds    = @"feature.hideAds";
static NSString * const kFlagOLED       = @"feature.oledShift";
static NSString * const kFlagGlobalFont = @"feature.globalFont";
static NSString * const kFlagAvatarShape = @"feature.avatarShape";

// Round gradient swatch for a badge's nickname gradient.
static UIImage *CLDGradSwatch(uint32_t a, uint32_t b) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(26, 26)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGContextAddEllipseInRect(c, CGRectMake(1, 1, 24, 24));
        CGContextClip(c);
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        NSArray *cols = @[ (id)[CLDTheme colorFromHex:a].CGColor, (id)[CLDTheme colorFromHex:b].CGColor ];
        CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)cols, NULL);
        CGContextDrawLinearGradient(c, g, CGPointMake(0, 0), CGPointMake(26, 26), 0);
        CGGradientRelease(g); CGColorSpaceRelease(sp);
    }];
}

static const NSInteger kGrantedPage = 25;

BOOL CLDDeviceHas120Hz(void);
static char utQuickKey,utChildrenKey,utDirectPicker;
static NSString *const UTQuickOrder=@"ut.quick.order";
static NSArray<NSString *> *UTQuickDefaults(void){
    return @[@"feature.ghost",@"feature.streak",@"feature.keepDeleted",@"feature.konata"];
}
static NSArray<NSString *> *UTOrderedKeys(NSDictionary *catalog){
    id stored=[CLDSettings.shared objectForKey:UTQuickOrder];
    NSMutableOrderedSet *result=[NSMutableOrderedSet orderedSet];
    for(id key in [stored isKindOfClass:NSArray.class]?stored:UTQuickDefaults())
        if([key isKindOfClass:NSString.class] && catalog[key])[result addObject:key];
    return result.array;
}
// A theme can hide entries. Reorder only visible slots, keeping the others
// at their original indices whenever the new list is long enough.
static void UTStoreVisibleOrder(NSArray<NSString *> *keys,NSDictionary *catalog){
    NSMutableArray *order=[keys mutableCopy];
    id old=[CLDSettings.shared objectForKey:UTQuickOrder];
    if([old isKindOfClass:NSArray.class]){
        NSUInteger index=0;
        for(id key in old){
            if([key isKindOfClass:NSString.class] && !catalog[key] && ![order containsObject:key])
                [order insertObject:key atIndex:MIN(index,order.count)];
            index++;
        }
    }
    [CLDSettings.shared setObject:order.copy forKey:UTQuickOrder];
}
@interface UTQuickEditor : UITableViewController
@property(nonatomic,copy) NSDictionary<NSString *,CLDRowView *> *catalog;
@property(nonatomic,strong) NSMutableArray<NSString *> *selected;
@property(nonatomic,strong) NSMutableArray<NSString *> *available;
@property(nonatomic,copy) void (^saved)(void);
@end
@implementation UTQuickEditor
- (void)sortAvailable {
    _available=[_catalog.allKeys mutableCopy];
    [_available removeObjectsInArray:_selected];
    [_available sortUsingComparator:^NSComparisonResult(NSString *a,NSString *b){
        return [self.catalog[a].titleText localizedCaseInsensitiveCompare:self.catalog[b].titleText];
    }];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Быстрые функции";
    _selected=[UTOrderedKeys(_catalog) mutableCopy];
    [self sortAvailable];
    self.view.backgroundColor=CLDTheme.shared.bg;
    self.navigationController.navigationBar.tintColor=CLDTheme.shared.controlOn;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(save)];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Сбросить" style:UIBarButtonItemStylePlain target:self action:@selector(resetOrder)];
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=56;
    self.tableView.allowsSelectionDuringEditing=YES;
    [self setEditing:YES animated:NO];
}
- (void)resetOrder {
    [_selected removeAllObjects];
    for(NSString *key in UTQuickDefaults())if(_catalog[key])[_selected addObject:key];
    [self sortAvailable];[self.tableView reloadData];
}
- (void)save {
    UTStoreVisibleOrder(_selected,_catalog);
    [self dismissViewControllerAnimated:YES completion:self.saved];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section?_available.count:_selected.count; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return section?@"Доступные":@"На главной"; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section?nil:@"Потяни за полоски справа, чтобы поменять порядок. Нажми на строку, чтобы добавить или убрать функцию. Нажми «Готово», чтобы сохранить.";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"quick"];
    if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"quick"];
    CLDRowView *row=_catalog[(index.section?_available:_selected)[index.row]];
    UIListContentConfiguration *content=[cell defaultContentConfiguration];
    content.text=row.titleText;content.textProperties.numberOfLines=0;
    content.textProperties.color=CLDTheme.shared.textPrimary;
    content.textProperties.font=[CLDTheme.shared bodyFontOfSize:16 weight:UIFontWeightSemibold];
    content.image=[UIImage systemImageNamed:row.symbolName?:@"circle"];
    content.imageProperties.tintColor=CLDTheme.shared.accentBright;
    cell.contentConfiguration=content;cell.backgroundColor=CLDTheme.shared.surface;
    cell.showsReorderControl=index.section==0;
    return cell;
}
- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)path {return path.section==0;}
- (NSIndexPath *)tableView:(UITableView *)tableView targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source toProposedIndexPath:(NSIndexPath *)dest {
    return dest.section?[NSIndexPath indexPathForRow:_selected.count-1 inSection:0]:dest;
}
- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)source toIndexPath:(NSIndexPath *)dest {
    NSString *key=_selected[source.row];[_selected removeObjectAtIndex:source.row];[_selected insertObject:key atIndex:dest.row];
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)index {
    return index.section?UITableViewCellEditingStyleInsert:UITableViewCellEditingStyleDelete;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
    if(index.section)[_selected addObject:_available[index.row]];
    else [_selected removeObjectAtIndex:index.row];
    [self sortAvailable];[tableView reloadData];
}
- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)index {
    [self tableView:tableView didSelectRowAtIndexPath:index];
}
@end

// One moving period, drawn once. The compositor translates it without a per-frame timer.
// A live 5×7 dot clock. Redraw only on minute changes while the widget is mounted.
@interface UTNothingClock : UIView
@end
@implementation UTNothingClock
- (void)didMoveToWindow {
    [super didMoveToWindow];
    NSNotificationCenter *nc=NSNotificationCenter.defaultCenter;
    [nc removeObserver:self name:NSSystemClockDidChangeNotification object:nil];
    [nc removeObserver:self name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tick) object:nil];
    if(!self.window)return;
    for(NSString *name in @[NSSystemClockDidChangeNotification,UIApplicationDidBecomeActiveNotification])
        [nc addObserver:self selector:@selector(clockChanged:) name:name object:nil];
    [self tick];
}
- (void)clockChanged:(NSNotification *)note { [self tick]; }
- (void)tick {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tick) object:nil];
    if(!self.window)return;
    [self setNeedsDisplay];
    [self performSelector:@selector(tick) withObject:nil afterDelay:60.05-fmod(NSDate.date.timeIntervalSince1970,60.)];
}
- (void)drawRect:(CGRect)dirty {
    static const unsigned char glyph[10][7]={
        {14,17,17,17,17,17,14},{4,12,4,4,4,4,14},{14,17,1,2,4,8,31},{30,1,1,14,1,1,30},
        {2,6,10,18,31,2,2},{31,16,16,30,1,1,30},{14,16,16,30,17,17,14},{31,1,2,4,8,8,8},
        {14,17,17,14,17,17,14},{14,17,17,15,1,1,14}};
    NSDateComponents *time=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];
    NSInteger digits[]={time.hour/10,time.hour%10,time.minute/10,time.minute%10};
    CLDTheme *theme=CLDTheme.shared;
    CGFloat size=MIN(self.bounds.size.width,self.bounds.size.height),step=size/21.;
    [theme.textPrimary setFill];
    [[UIBezierPath bezierPathWithOvalInRect:self.bounds] fill];
    [theme.surface setFill];
    UIBezierPath *dots=[UIBezierPath bezierPath];
    for(int n=0;n<4;n++)for(int y=0;y<7;y++)for(int x=0;x<5;x++)
        if(glyph[digits[n]][y] & (16>>x)){
            CGFloat px=(x+5+6*(n%2))*step,py=(y+3+8*(n/2))*step;
            [dots appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(px,py,step*.76,step*.76)]];
        }
    [dots fill];[theme.nothingRed setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(size*.5-step*.58,step,step*1.16,step*1.16)] fill];
}
@end

@interface UTPanelWave : UIView
@end
@implementation UTPanelWave
+ (Class)layerClass {return CAShapeLayer.class;}
- (void)layoutSubviews {
    [super layoutSubviews];
    CAShapeLayer *line=(CAShapeLayer *)self.layer;
    CGFloat period=38;
    UIBezierPath *path=[UIBezierPath bezierPath];
    for(int i=0;i<=(int)ceil(self.bounds.size.width+period);i++){
        CGPoint p=CGPointMake(i,5+2.25*sin(2*M_PI*i/period));
        if(i)[path addLineToPoint:p];else [path moveToPoint:p];
    }
    line.path=path.CGPath;line.fillColor=nil;line.strokeColor=self.tintColor.CGColor;line.lineWidth=1.65;
    if(self.window && !CLDSettings.shared.perfMode && !UIAccessibilityIsReduceMotionEnabled() && ![line animationForKey:@"ut.wave"]){
        CABasicAnimation *motion=[CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
        motion.fromValue=@0;motion.toValue=@(-period);motion.duration=2.35;motion.repeatCount=HUGE_VALF;
        motion.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
        [line addAnimation:motion forKey:@"ut.wave"];
    }
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if(self.window)[self setNeedsLayout];else [self.layer removeAnimationForKey:@"ut.wave"];
}
@end
static UTPanelWave *UTAddWave(UIView *panel, UIColor *color){
    panel.clipsToBounds=YES;
    UTPanelWave *wave=[UTPanelWave new];wave.userInteractionEnabled=NO;
    wave.translatesAutoresizingMaskIntoConstraints=NO;wave.tintColor=color;
    [panel insertSubview:wave atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [wave.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor],
        [wave.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor],
        [wave.heightAnchor constraintEqualToConstant:10],
        [wave.bottomAnchor constraintEqualToAnchor:panel.bottomAnchor constant:-1]]];
    return wave;
}

static UIColor *UTPanelTone(CGFloat amount) {
    UIColor *accent=CLDTheme.shared.accentBright, *base=CLDTheme.shared.surface;
    CGFloat r=0,g=0,bl=0,x=0,y=0,z=0;
    [base getRed:&r green:&g blue:&bl alpha:NULL];
    [accent getRed:&x green:&y blue:&z alpha:NULL];
    return [UIColor colorWithRed:r+(x-r)*amount green:g+(y-g)*amount blue:bl+(z-bl)*amount alpha:1];
}
static UIColor *UTPanelInk(UIColor *tone) {
    CGFloat r=0,g=0,b=0;
    [tone getRed:&r green:&g blue:&b alpha:NULL];
    return r*.213+g*.715+b*.072>.53 ? [UIColor colorWithRed:r*.13 green:g*.13 blue:b*.13 alpha:1] : UIColor.whiteColor;
}
@interface CLDSettingsViewController () <UIDocumentPickerDelegate, UIColorPickerViewControllerDelegate, PHPickerViewControllerDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *pickingColorKey;   // settings key the open colour picker writes
@property (nonatomic, strong) UIColor *pickedColor;       // 2.1.6: the last colour the picker settled on
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) CAGradientLayer *glow;
@property (nonatomic, strong) CALayer *designBackdrop;
@property (nonatomic, strong) NSMutableArray<CLDRowView *> *utGroups;
@property (nonatomic, copy) NSArray *utStreaks;
@property (nonatomic, strong) UISearchTextField *search;   // «Поиск функций», above the list (survives rebuilds)
// 0.38 menu: nil = the home screen (header, section tiles); a section's title = that section's page.
@property (nonatomic, copy) NSString *page;
@property (nonatomic, copy) NSString *utFunction;
@property (nonatomic, weak) CLDSettingsViewController *utSheetOwner;
@property (nonatomic, copy) NSString *utFunctionKey;
@property (nonatomic, copy) NSString *subpage;   // 2.1.31: a group of the page, shown as a page of its own
@property (nonatomic) NSInteger pageIndex, pageCount;
@end

static const NSInteger kSectionTag = 0x5EC7;   // a section title in the stack
static NSString *CLDFold(NSString *s);

// A section tile on the home screen: a scalloped chip, the name, what is inside.
@interface CLDMenuTile : UIControl
@property (nonatomic, copy) NSString *section;
@property (nonatomic, strong) UIView *card;
@end

@implementation CLDMenuTile
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:h ? 0.12 : 0.35 delay:0 usingSpringWithDamping:UTDrag(0.7) initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ self.transform = h ? CGAffineTransformMakeScale(0.96, 0.96) : CGAffineTransformIdentity; }
                     completion:nil];
}
@end

// 0.69: «Огонёк» is closed for repair — two planks nailed across its tile and a «На ремонте» sign.
static UIView *CLDPlank(CGFloat angle) {
    UIView *p = [UIView new];
    p.userInteractionEnabled = NO;
    p.translatesAutoresizingMaskIntoConstraints = NO;
    CAGradientLayer *g = [CAGradientLayer layer];
    g.colors = @[(id)[CLDTheme colorFromHex:0xB07A45].CGColor, (id)[CLDTheme colorFromHex:0x8A5A2E].CGColor];
    g.startPoint = CGPointMake(0, 0); g.endPoint = CGPointMake(0, 1);
    g.cornerRadius = 5;
    g.borderWidth = 1;
    g.borderColor = [CLDTheme colorFromHex:0x5E3B1C].CGColor;
    g.name = @"wood";
    [p.layer addSublayer:g];
    for (int i = 0; i < 2; i++) {   // grain
        CALayer *line = [CALayer layer];
        line.backgroundColor = [CLDTheme colorFromHex:0x6E4724 alpha:0.45].CGColor;
        line.name = i ? @"grain1" : @"grain0";
        [p.layer addSublayer:line];
    }
    for (int i = 0; i < 2; i++) {   // nails
        CALayer *n = [CALayer layer];
        n.backgroundColor = [CLDTheme colorFromHex:0xD8D8DC].CGColor;
        n.borderColor = [CLDTheme colorFromHex:0x6B6B70].CGColor;
        n.borderWidth = 1;
        n.cornerRadius = 3;
        n.name = i ? @"nail1" : @"nail0";
        [p.layer addSublayer:n];
    }
    p.transform = CGAffineTransformMakeRotation(angle);
    p.layer.shadowColor = UIColor.blackColor.CGColor;
    p.layer.shadowOpacity = 0.35;
    p.layer.shadowRadius = 3;
    p.layer.shadowOffset = CGSizeMake(0, 2);
    return p;
}

@interface CLDPlankHost : UIView
@end
@implementation CLDPlankHost
- (void)layoutSubviews {
    [super layoutSubviews];
    for (UIView *p in self.subviews) {
        CGRect b = p.bounds;
        for (CALayer *l in p.layer.sublayers) {
            if ([l.name isEqualToString:@"wood"]) l.frame = b;
            else if ([l.name isEqualToString:@"grain0"]) l.frame = CGRectMake(10, b.size.height * 0.35, b.size.width - 20, 1);
            else if ([l.name isEqualToString:@"grain1"]) l.frame = CGRectMake(18, b.size.height * 0.68, b.size.width - 40, 1);
            else if ([l.name isEqualToString:@"nail0"]) l.frame = CGRectMake(8, b.size.height / 2 - 3, 6, 6);
            else if ([l.name isEqualToString:@"nail1"]) l.frame = CGRectMake(b.size.width - 14, b.size.height / 2 - 3, 6, 6);
        }
    }
}
@end



// 2.1.1: the streak time as an iOS wheel (UIDatePicker, wheels) in a half-height sheet, «Любое время» above it.
@interface CLDTimeWheel : UIViewController
@property (nonatomic, copy) void (^done)(void);
@property (nonatomic, strong) UIDatePicker *picker;
@property (nonatomic, strong) CLDSealToggle *any;
+ (void)showFrom:(UIViewController *)from done:(void (^)(void))done;
@end

@implementation CLDTimeWheel
+ (void)showFrom:(UIViewController *)from done:(void (^)(void))done {
    CLDTimeWheel *w = [CLDTimeWheel new];
    w.done = done;
    w.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sp = w.sheetPresentationController;
        sp.detents = @[UISheetPresentationControllerDetent.mediumDetent];
        sp.prefersGrabberVisible = YES;
        sp.preferredCornerRadius = 28;
    }
    [from presentViewController:w animated:YES completion:nil];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *t = CLDTheme.shared;
    CLDStreak *st = CLDStreak.shared;
    self.view.backgroundColor = t.surface ?: UIColor.systemBackgroundColor;
    UILabel *title = [UILabel new];
    title.text = CLDL(@"Время продления");
    title.font = [t displayFontOfSize:22 weight:UIFontWeightBold];
    title.textColor = t.textPrimary;
    UILabel *anyL = [UILabel new];
    anyL.text = CLDL(@"Любое время — сразу, как серия ждёт сообщения");
    anyL.numberOfLines = 2;
    anyL.font = [t bodyFontOfSize:15 weight:UIFontWeightMedium];
    anyL.textColor = t.textPrimary;
    self.any = [CLDSealToggle new];
    [self.any.widthAnchor constraintEqualToConstant:54].active=YES;
    [self.any.heightAnchor constraintEqualToConstant:34].active=YES;
    self.any.on = st.anyTime;
    [self.any addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    self.picker = [UIDatePicker new];
    self.picker.datePickerMode = UIDatePickerModeTime;
    self.picker.preferredDatePickerStyle = UIDatePickerStyleWheels;
    self.picker.locale = [NSLocale localeWithLocaleIdentifier:@"ru_RU"];   // 24 h
    self.picker.minuteInterval = 5;
    NSDateComponents *c = [NSDateComponents new];
    c.hour = st.scheduledHour; c.minute = st.scheduledMinute;
    self.picker.date = [[NSCalendar currentCalendar] dateFromComponents:c] ?: NSDate.date;
    self.picker.tintColor = t.accentBright;
    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem];
    [ok setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    ok.titleLabel.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
    [ok setTitleColor:t.controlOnFg ?: UIColor.whiteColor forState:UIControlStateNormal];
    ok.backgroundColor = t.controlOn ?: t.accentBright;
    ok.layer.cornerRadius = 24;
    ok.layer.cornerCurve = kCACornerCurveContinuous;
    [ok addTarget:self action:@selector(okTapped) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[title, anyL, self.any, self.picker, ok]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; }
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:g.topAnchor constant:22],
        [title.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [anyL.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:14],
        [anyL.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [anyL.trailingAnchor constraintEqualToAnchor:self.any.leadingAnchor constant:-12],
        [self.any.centerYAnchor constraintEqualToAnchor:anyL.centerYAnchor],
        [self.any.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22],
        [self.picker.topAnchor constraintEqualToAnchor:anyL.bottomAnchor constant:6],
        [self.picker.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [ok.topAnchor constraintGreaterThanOrEqualToAnchor:self.picker.bottomAnchor constant:6],
        [ok.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-14],
        [ok.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [ok.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22],
        [ok.heightAnchor constraintEqualToConstant:50],
    ]];
    [self anyChanged];
}
- (void)anyChanged {
    [UIView animateWithDuration:UTTime(0.25) animations:^{ self.picker.alpha = self.any.on ? 0.3 : 1; }];
    self.picker.userInteractionEnabled = !self.any.on;
    [[UISelectionFeedbackGenerator new] selectionChanged];
}
- (void)okTapped {
    CLDStreak *st = CLDStreak.shared;
    NSDateComponents *c = [[NSCalendar currentCalendar] components:NSCalendarUnitHour | NSCalendarUnitMinute fromDate:self.picker.date];
    if (!self.any.on) [st setScheduledHour:c.hour minute:c.minute];
    st.anyTime = self.any.on;
    void (^d)(void) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{ if (d) d(); }];
}
@end

// The screen's own corner radius: 0 on a Home-button iPhone (SE, 8), ~39–55 pt on Face ID ones.
static CGFloat CLDScreenCornerRadius(void) {
    CGFloat r = -1;
    @try { id v = [UIScreen.mainScreen valueForKey:@"_displayCornerRadius"]; if ([v respondsToSelector:@selector(doubleValue)]) r = [v doubleValue]; }
    @catch (__unused NSException *e) {}
    if (r >= 0) return r;
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    return w.safeAreaInsets.bottom > 0 ? 39 : 0;
}


// 2.1.48 (owner: «сделай, как на 10 фото, изменения порядка / включения-выключения бейджей»): one centred dialog — each badge
// with its picture, name, ▲ ▼ to move it and a switch to show or hide it. Changes apply as they are made; the order goes
// to the server when the dialog closes.


// 2.1.52 (owner: «не всё в одной куче, а всё разворачивается (настройки для функции)», the reference's disclosure): a function's
// own settings opened under its row, as one more stretch of the same list.
static const NSInteger kGroupTag = 7707;
@interface CLDFnBody : UIView
- (instancetype)initWithRows:(NSArray<CLDRowView *> *)rows;
@end
@implementation CLDFnBody {
    NSArray<CLDRowView *> *_rows;
}
- (instancetype)initWithRows:(NSArray<CLDRowView *> *)rows {
    if ((self = [super initWithFrame:CGRectZero])) {
        BOOL grouped=rows.firstObject.tag==kGroupTag;
        _rows = rows;
        CGFloat h = 0;
        for (NSUInteger i = 0; i < rows.count; i++) {
            CLDRowView *row = rows[i];
            [self addSubview:row];
            if (![row isKindOfClass:CLDRowView.class]) { h += row.bounds.size.height + 16 + (i ? 2 : 0); continue; }   // 2.1.54: an editor
            // 2.1.62 (owner: «вкладки, которые разворачиваются: не делай, чтобы потом доп подложки появлялись»): what opens is
            // more of the same card — no plate of its own under each inner row
            if(grouped){
                BOOL heading=row.tag==kGroupTag;
                BOOL last=i+1==rows.count || rows[i+1].tag==kGroupTag;
                CGFloat radius=CLDTheme.shared.design==CLDDesignExpressive?28:18;
                row.tileTop=heading?radius:3;
                row.tileBottom=last?radius:3;
                row.tileFill=heading?[CLDTheme.shared.accentBright colorWithAlphaComponent:.16]:CLDTheme.shared.surface2;
                if(heading && i)h+=10;
            }else{
                row.tileTop = i == 0 ? 6 : 0;
                row.tileBottom = i + 1 == rows.count ? 6 : 0;
                row.tileFill = UIColor.clearColor;
            }
            h += [row preferredHeight] + (i ? 2 : 0);
        }
        self.bounds = CGRectMake(0, 0, 320, h);
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat y = 0, W = self.bounds.size.width;
    for (CLDRowView *row in _rows) {
        if(y>0 && row.tag==kGroupTag)y+=10;
        if (![row isKindOfClass:CLDRowView.class]) {
            CGFloat h = row.bounds.size.height;
            row.frame = CGRectMake(8, y + 8, W - 16, h);
            y += h + 18;
            continue;
        }
        CGFloat h = [row preferredHeight];
        row.frame = CGRectMake(0, y, W, h);
        y += h + 2;
    }
}
@end
// 2.1.67 (owner's photos of the reference: «Мои значки» opens in place into the badges, each with ^ v and a switch): the
// order and what is shown, edited right under the row; every change is kept at once and sent a moment later.

// 2.1.54 (owner: «настройка плотности, скорости частиц»): settings under a row — a choice and sliders, each with its value.
@interface CLDTuneBox : UIView
- (instancetype)initWithChoice:(CLDSegments *)seg sliders:(NSArray<NSArray *> *)sliders;   // {title, key, min, max, format}
@end
@implementation CLDTuneBox {
    CLDSegments *_seg;
    NSMutableArray<UILabel *> *_titles;
    NSMutableArray<UISlider *> *_sliders;
    NSArray<NSArray *> *_specs;
}
- (instancetype)initWithChoice:(CLDSegments *)seg sliders:(NSArray<NSArray *> *)sliders {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    CLDTheme *t = CLDTheme.shared;
    _seg = seg;
    if (seg) [self addSubview:seg];
    _specs = sliders;
    _titles = [NSMutableArray array];
    _sliders = [NSMutableArray array];
    for (NSArray *sp in sliders) {
        UILabel *l = [UILabel new];
        l.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
        l.textColor = t.textMuted;
        [self addSubview:l];
        [_titles addObject:l];
        UISlider *sl = UTSettingsSlider();
        sl.minimumValue = [sp[2] floatValue];
        sl.maximumValue = [sp[3] floatValue];
        id v = [CLDSettings.shared objectForKey:sp[1]];
        sl.value = [v respondsToSelector:@selector(floatValue)] ? [v floatValue] : (sp.count>5?[sp[5] floatValue]:1);
        sl.accessibilityLabel=sp[0];
        if(t.design!=CLDDesignExpressive && t.design!=CLDDesignNothing)sl.minimumTrackTintColor=t.accentBright;
        [sl addTarget:self action:@selector(moved:) forControlEvents:UIControlEventValueChanged];
        [sl addTarget:self action:@selector(done:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        [self addSubview:sl];
        [_sliders addObject:sl];
    }
    [self label];
    self.bounds = CGRectMake(0, 0, 320, (seg ? 48 : 0) + sliders.count * 72);
    return self;
}
- (void)label {
    for (NSUInteger i = 0; i < _sliders.count; i++)
        _titles[i].text = [NSString stringWithFormat:@"%@: %@", _specs[i][0], [NSString stringWithFormat:_specs[i][4], _sliders[i].value]];
}
- (void)moved:(UISlider *)sl {

    [self label];
}
- (void)done:(UISlider *)sl {
    NSUInteger i = [_sliders indexOfObject:sl];
    if (i == NSNotFound) return;
    [CLDSettings.shared setObject:@(round(sl.value * 100) / 100) forKey:_specs[i][1]];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, y = 0;
    if (_seg) { _seg.frame = CGRectMake(0, 0, W, 38); y = 48; }
    for (NSUInteger i = 0; i < _sliders.count; i++) {
        _titles[i].frame = CGRectMake(2, y, W - 4, 18);
        _sliders[i].frame = CGRectMake(0, y + 20, W, 48);
        y += 72;
    }
}
@end

static NSMutableSet<NSString *> *gFnOpen;   // functions whose settings are open under their row (kept across rebuilds)

@implementation CLDSettingsViewController {
    BOOL _didAnimateEntrance;   // entrance stagger runs once per presentation
    CFTimeInterval _entranceAt;  // 2.1.34: when the stagger started
    BOOL _rebuildPending;       // 2.1.34: a rebuild waits for the stagger to finish
    NSMutableArray<NSString *> *_tiles;   // home: the sections met during a build, in order
    NSMutableDictionary<NSString *, CLDRowView *> *_pinRows;      // 2.1.4: every row of this build by title
    NSMutableDictionary<NSString *, NSString *> *_pinSections;    // … and the section it is in
    NSMutableDictionary<NSString *,CLDRowView *> *_utQuickCatalog;
    BOOL _wasSearching;
    BOOL _animateRebuilds;      // crossfade value-change rebuilds, not the first build
    BOOL _pickingSettings;      // the open document picker is for «Импорт настроек», not a font
    BOOL _pickingEmoji;         // … or for «Шрифт эмодзи» → «Свой файл»
    CLDTileGrid *_grid;         // 0.70: the section tiles (drag to reorder, resize)
    UIButton *_utBell,*_utClose;
    BOOL _utEditing;
    NSHashTable<UIView *> *_utPanels;
    UIView *_utLift;
    __weak UIView *_utDrop;
    NSDictionary *_utSectionIDs;
    UIButton *_utDone;
    UILabel *_utHomeTitle;
    BOOL _menuPressAdded;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (!self.page) [CLDTileGrid resetEditing];
    self.title = self.page ? @"" : @"UnityTok";   // a page has its own big title
    self.navigationController.view.backgroundColor = CLDTheme.shared.bg;   // no white strip under the list
    // 0.84: the user's own server entry changed (nick colour, frame…): the rows that show it redraw.

    UISwipeGestureRecognizer *backSwipe=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(utSwipeBack:)];
    backSwipe.direction=UISwipeGestureRecognizerDirectionRight;
    backSwipe.delegate=self;
    [self.view addGestureRecognizer:backSwipe];
    self.glow = [CAGradientLayer layer];
    self.glow.startPoint = CGPointMake(0.5, 0);
    self.glow.endPoint = CGPointMake(0.5, 0.55);
    [self.view.layer addSublayer:self.glow];
    self.designBackdrop = [CALayer layer];
    self.designBackdrop.masksToBounds = YES;
    [self.view.layer addSublayer:self.designBackdrop];

    self.search = [UISearchTextField new];
    self.search.placeholder = CLDL(@"Поиск по настройкам");
    self.search.translatesAutoresizingMaskIntoConstraints = NO;
    self.search.returnKeyType = UIReturnKeySearch;
    self.search.autocorrectionType = UITextAutocorrectionTypeNo;
    self.search.clearButtonMode = UITextFieldViewModeWhileEditing;
    [self.search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged];
    [self.search addTarget:self action:@selector(searchDone) forControlEvents:UIControlEventEditingDidEndOnExit];

    self.search.hidden = self.page != nil;   // the search lives on the home screen only

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scroll];

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = self.page ? 12 : 16;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.stack];

    UILayoutGuide *cg = self.scroll.contentLayoutGuide, *fg = self.scroll.frameLayoutGuide;
    self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    NSLayoutYAxisAnchor *contentTop=cg.topAnchor;
    if(!self.page){
        UIView *header=[UIView new];
        header.translatesAutoresizingMaskIntoConstraints=NO;
        [self.scroll addSubview:header];
        [self.scroll addSubview:self.search];
        UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];_utClose=close;
        [close setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
        close.accessibilityLabel=CLDL(@"Закрыть");
        [close addTarget:self action:@selector(cldClose) forControlEvents:UIControlEventTouchUpInside];
        close.tintColor=CLDTheme.shared.textPrimary;
        close.backgroundColor=CLDTheme.shared.surface;
        close.layer.cornerRadius=22;
        _utHomeTitle=[UILabel new];_utHomeTitle.text=@"UnityTok";
        _utHomeTitle.textColor=CLDTheme.shared.textPrimary;
        _utHomeTitle.font=[CLDTheme.shared displayFontOfSize:20 weight:UIFontWeightBold];
        _utHomeTitle.adjustsFontSizeToFitWidth=YES;_utHomeTitle.minimumScaleFactor=.7;
        UIView *picker=[self utQuickButton];
        _utDone=[UIButton buttonWithType:UIButtonTypeSystem];_utDone.hidden=YES;
        [_utDone setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
        [_utDone addTarget:self action:@selector(endGridEditing) forControlEvents:UIControlEventTouchUpInside];
        _utBell=[UIButton buttonWithType:UIButtonTypeSystem];
        [_utBell setImage:[UIImage systemImageNamed:@"bell.fill"] forState:UIControlStateNormal];
        _utBell.layer.cornerRadius=22;_utBell.clipsToBounds=YES;
        [_utBell addTarget:self action:@selector(utInbox) forControlEvents:UIControlEventTouchUpInside];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(utMailChanged:) name:@"UTMailChanged" object:nil];
        _utBell.accessibilityLabel=@"Уведомления";
        for(UIView *v in @[close,_utHomeTitle,picker,_utDone,_utBell]){
            v.translatesAutoresizingMaskIntoConstraints=NO;[header addSubview:v];
            [v.centerYAnchor constraintEqualToAnchor:header.centerYAnchor].active=YES;
        }
        [NSLayoutConstraint activateConstraints:@[
            [header.topAnchor constraintEqualToAnchor:cg.topAnchor constant:5],
            [header.leadingAnchor constraintEqualToAnchor:cg.leadingAnchor constant:16],
            [header.widthAnchor constraintEqualToAnchor:fg.widthAnchor constant:-32],
            [header.heightAnchor constraintEqualToConstant:48],
            [close.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],
            [close.heightAnchor constraintEqualToConstant:44],[close.widthAnchor constraintEqualToConstant:44],
            [_utHomeTitle.leadingAnchor constraintEqualToAnchor:close.trailingAnchor constant:12],
            [_utHomeTitle.trailingAnchor constraintLessThanOrEqualToAnchor:_utBell.leadingAnchor constant:-4],
            [_utBell.widthAnchor constraintEqualToConstant:44],[_utBell.heightAnchor constraintEqualToConstant:44],
            [_utBell.trailingAnchor constraintEqualToAnchor:picker.leadingAnchor constant:-9],
            [picker.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
            [_utDone.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
            [self.search.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:8],
            [self.search.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],
            [self.search.widthAnchor constraintEqualToAnchor:header.widthAnchor],
            [self.search.heightAnchor constraintEqualToConstant:46]
        ]];
        contentTop=self.search.bottomAnchor;
    }
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

        [self.stack.topAnchor constraintEqualToAnchor:contentTop constant:10],
        [self.stack.bottomAnchor constraintEqualToAnchor:cg.bottomAnchor constant:-40],
        [self.stack.leadingAnchor constraintEqualToAnchor:fg.leadingAnchor constant:16],
        [self.stack.trailingAnchor constraintEqualToAnchor:fg.trailingAnchor constant:-16],
    ]];

    [self rebuild];
    [self applyChrome];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.glow.frame = self.view.bounds;
    [self updateDesignBackdrop];
    self.scroll.contentInset=UIEdgeInsetsMake(0,0,self.view.safeAreaInsets.bottom,0);
}

- (void)rebuildAfterEntrance {
    CFTimeInterval left = _didAnimateEntrance ? 0.9 - (CACurrentMediaTime() - _entranceAt) : 0.9;
    if (left <= 0) { [self rebuild]; return; }
    if (_rebuildPending) return;
    _rebuildPending = YES;
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(left * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) me = ws;
        if (!me) return;
        me->_rebuildPending = NO;
        if (me.view.window) [me rebuild];
    });
}

// Entrance: cards fade + rise in a short stagger, once per presentation.
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:NO];
    // Back from a section page: the tiles / values may have changed there.
    if (_didAnimateEntrance) { if (self.isMovingToParentViewController == NO) [self rebuild]; return; }
    BOOL pushedPage = self.navigationController.viewControllers.firstObject != self;
    for (UIView *v in self.stack.arrangedSubviews) {
        v.alpha = 0;
        v.transform = pushedPage ? CGAffineTransformScale(CGAffineTransformMakeTranslation(0, 14), 0.97, 0.97)
                                 : CGAffineTransformScale(CGAffineTransformMakeTranslation(0, 26), 0.94, 0.94);
    }
    if (pushedPage) {   // with the push, not after it
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [ws runEntrance]; });
    }
    // Opening the menu (0.42, owner: «красивее»): the whole sheet grows out of the screen's
    // middle with rounded corners and settles with a spring (the hook presents without UIKit's slide).
    UIView *nv = self.navigationController.view;
    if (!self.page && self.navigationController.viewControllers.firstObject == self && self.navigationController.isBeingPresented) {
        nv.alpha = 0;
        nv.transform = CGAffineTransformMakeScale(0.86, 0.86);
        // 2.1.4 (owner: «на SE 2020 края какое-то время скруглены»): the corners went from 44 pt to 0 only when the
        // spring finished — on a square-cornered screen they stayed visibly round for a moment at full size. They
        // now shrink with the growth to the SCREEN's own corner radius (0 on a Home-button iPhone).
        CGFloat screenR = CLDScreenCornerRadius();
        nv.layer.cornerRadius = screenR;
        nv.layer.cornerCurve = kCACornerCurveContinuous;
        nv.layer.masksToBounds = YES;
        CABasicAnimation *corner = [CABasicAnimation animationWithKeyPath:@"cornerRadius"];
        corner.fromValue = @(MAX(screenR, 34));
        corner.toValue = @(screenR);
        corner.duration = 0.32;
        corner.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [nv.layer addAnimation:corner forKey:@"cld.corner"];
        [UIView animateWithDuration:UTTime(0.55) delay:0 usingSpringWithDamping:UTDrag(0.78) initialSpringVelocity:0.5 options:0 animations:^{
            nv.alpha = 1;
            nv.transform = CGAffineTransformIdentity;
        } completion:^(__unused BOOL f) { nv.layer.cornerRadius = 0; nv.layer.masksToBounds = NO; }];
    }
}

// 2.1.19 (owner: «когда зажимаешь в меню мода для изменения порядка разделов, и потом выходишь из меню, этот режим
// остается включенным»): leaving the menu ends the tiles' editing; a menu opened anew starts without it.
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (_grid.editing) [_grid setEditing:NO animated:NO];
    else if (!self.page && [CLDTileGrid editingNow]) [CLDTileGrid resetEditing];
}

// 2.1.64 (owner: «меню мода остаётся в разделе «Входящие», если открыть его там, а потом выйти в другую вкладку»): the
// floating tab bar stays above the menu; a tab chosen meanwhile hid the menu with the tab, and it waited there. A menu
// page that leaves the screen while it is still the top of its own stack, with nothing of its own over it and its stack
// not on its way out, was taken away by something else: the whole menu closes.
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    self.designBackdrop.sublayers = nil;
    UINavigationController *nav = self.navigationController;
    if (!nav || nav.topViewController != self || nav.isBeingDismissed || nav.isMovingFromParentViewController || self.isMovingFromParentViewController) return;
    if (self.presentedViewController || nav.presentedViewController || !nav.presentingViewController) return;
    __weak UINavigationController *wn = nav;
    dispatch_async(dispatch_get_main_queue(), ^{
        UINavigationController *n = wn;
        if (!n || n.view.window || n.presentedViewController || !n.presentingViewController) return;
        CLDLog(@"settings: the menu was hidden by a tab switch, closing it");
        [n.presentingViewController dismissViewControllerAnimated:NO completion:nil];
    });
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self updateDesignBackdrop];
    [self runEntrance];
    if (CLDTheme.shared.winter && !self.subpage && [CLDSettings.shared boolForKey:@"winter.garland"]) {
        __weak typeof(self) weak = self;
        [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(NSArray *entries, BOOL success) {
            dispatch_async(dispatch_get_main_queue(), ^{
                weak.utStreaks = success ? entries : CLDStreak.shared.currentEntries;
                [weak updateDesignBackdrop];
            });
        }];
    }
}

// 2.1.48 (owner: «анимации перехода на другой раздел сделай плавнее и чуть быстрее»): a section's cards came in only after
// the push had finished (the page slid in empty), each half a second with a long stagger. They now rise together with the
// push itself, shorter, closer together and with less travel.
- (void)runEntrance {
    if (_didAnimateEntrance) return;
    _didAnimateEntrance = YES;
    _entranceAt = CACurrentMediaTime();
    BOOL pushed = self.navigationController.viewControllers.firstObject != self;
    [self.stack.arrangedSubviews enumerateObjectsUsingBlock:^(UIView *v, NSUInteger i, __unused BOOL *stop) {
        [UIView animateWithDuration:pushed ? 0.42 : 0.5 delay:MIN(i * (pushed ? 0.022 : 0.04), pushed ? 0.18 : 0.5)
             usingSpringWithDamping:pushed ? 0.92 : 0.86 initialSpringVelocity:0.2
                            options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{
            v.alpha = 1;
            v.transform = CGAffineTransformIdentity;
        } completion:nil];
    }];
    _animateRebuilds = YES;   // from here, value changes crossfade instead of snapping
}

// 2.1.19: the download quality choices (CLDDownloader reads the same keys).
static NSArray<NSString *> *CLDDownloadChoices(NSString *key) {
    if ([key isEqualToString:@"download.res"]) return @[CLDL(@"Максимальное"), @"1080p", @"720p", @"540p"];
    if ([key isEqualToString:@"download.fps"]) return @[CLDL(@"Как в видео"), CLDL(@"60 кадров, если есть"), CLDL(@"30 кадров")];
    return @[CLDL(@"Максимальный"), CLDL(@"Средний"), CLDL(@"Экономный")];
}
__attribute__((unused)) static NSString *CLDDownloadChoiceName(NSString *key, NSInteger i) {
    NSArray *c = CLDDownloadChoices(key);
    return c[(NSUInteger)MAX(0, MIN((NSInteger)c.count - 1, i))];
}

#pragma mark - Naming

// 2.1.4: «Графит» sits before «Свой цвет…» in the list; the list index → accent goes through this table.
static const CLDAccent kAccentOrder[] = { CLDAccentGreen, CLDAccentPurple, CLDAccentBlue, CLDAccentAmber, CLDAccentCloud, CLDAccentGraphite, CLDAccentCustom };
static NSInteger CLDAccentRow(CLDAccent a) {
    for (NSInteger i = 0; i < (NSInteger)(sizeof kAccentOrder / sizeof kAccentOrder[0]); i++) if (kAccentOrder[i] == a) return i;
    return -1;
}
- (NSArray<NSString *> *)accentNames {
    return @[CLDL(@"Зелёный"), CLDL(@"Фиолетовый"), CLDL(@"Синий"), CLDL(@"Янтарный"), CLDL(@"Облако"), CLDL(@"Графит"), CLDL(@"Свой цвет…")];
}
- (NSArray<UIColor *> *)accentSwatches {
    UIColor *custom = [self colorForKey:@"accent.custom"] ?: [CLDTheme colorFromHex:0xFFFFFF];
    return @[[CLDTheme colorFromHex:0xA7E8B0], [CLDTheme colorFromHex:0xD9C2F0], [CLDTheme colorFromHex:0xA9D7F0],
             [CLDTheme colorFromHex:0xE8CE9A], [CLDTheme colorFromHex:0x6F9FF4], [CLDTheme colorFromHex:0x5E6168], custom];
}
- (UIColor *)colorForKey:(NSString *)key {
    id v = [CLDSettings.shared objectForKey:key];
    unsigned hex = 0;
    if (![v isKindOfClass:NSString.class] || [(NSString *)v length] != 6 || ![[NSScanner scannerWithString:v] scanHexInt:&hex]) return nil;
    return [CLDTheme colorFromHex:hex];
}
- (NSArray<NSString *> *)borderColorNames { return @[CLDL(@"Чёрный"), CLDL(@"Белый"), CLDL(@"Акцент"), CLDL(@"Свой цвет…")]; }
- (NSString *)borderColorName {
    NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
    if (![h isKindOfClass:NSString.class] || [h isEqualToString:@"000000"]) return @"Чёрный";
    if ([h isEqualToString:@"FFFFFF"]) return @"Белый";
    return CLDL(@"Свой");
}

// System colour wheel/grid/sliders; the pick is saved when the picker closes, so
// dragging through colours doesn't flood every module with change notifications.
- (void)pickColorForKey:(NSString *)key title:(NSString *)title {
    // 2.1.26 (owner: «сделай красивее кастомные пикеры цветов везде»): the mod's own colour window (CLDColorPicker); the
    // pick is saved by the same code the system picker's «Готово» ran.
    self.pickingColorKey = key;
    self.pickedColor = nil;
    __weak typeof(self) ws = self;
    [CLDColorPicker showWithTitle:title initial:[self colorForKey:key] ?: CLDTheme.shared.accentBright onPick:^(UIColor *c) {
        typeof(self) me = ws;
        if (!me) return;
        me.pickedColor = nil;
        [me savePickedColor:c];
    } onCancel:^{ ws.pickingColorKey = nil; }];
}
- (void)systemPickColorForKey:(NSString *)key title:(NSString *)title {
    UIColorPickerViewController *p = [UIColorPickerViewController new];
    p.delegate = self;
    p.title = title;
    p.supportsAlpha = NO;
    p.selectedColor = [self colorForKey:key] ?: CLDTheme.shared.accentBright;
    self.pickingColorKey = key;
    self.pickedColor = nil;
    [self presentWhenFree:p tries:0];
    // A swipe down closes the picker without «Готово» on some iOS versions: that is a finish too.
    p.presentationController.delegate = (id<UIAdaptivePresentationControllerDelegate>)self;
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)pc {
    if([pc.presentedViewController isKindOfClass:UINavigationController.class])[self utRefreshUnderSheet];
    if ([pc.presentedViewController isKindOfClass:UIColorPickerViewController.class])
        [self colorPickerViewControllerDidFinish:(UIColorPickerViewController *)pc.presentedViewController];
}
- (void)colorPickerViewController:(UIColorPickerViewController *)vc didSelectColor:(UIColor *)color continuously:(BOOL)continuously API_AVAILABLE(ios(15.0)) {
    if (!continuously) self.pickedColor = color;
}
// The picker hands colours in Display P3 / extended sRGB; the hex is taken in plain sRGB, so the saved colour is the one
// that was seen (a P3 colour read as sRGB components could come out clamped into another one).
static NSString *CLDHexOfColor(UIColor *c) {
    if (!c) return nil;
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef m = srgb ? CGColorCreateCopyByMatchingToColorSpace(srgb, kCGRenderingIntentDefault, c.CGColor, NULL) : NULL;
    if (srgb) CGColorSpaceRelease(srgb);
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (m) {
        const CGFloat *p = CGColorGetComponents(m);
        size_t n = CGColorGetNumberOfComponents(m);
        r = p[0]; g = n >= 3 ? p[1] : p[0]; b = n >= 3 ? p[2] : p[0];
        CGColorRelease(m);
    } else if (![c getRed:&r green:&g blue:&b alpha:&a]) return nil;
    return [NSString stringWithFormat:@"%02lX%02lX%02lX", lround(MIN(MAX(r, 0), 1) * 255), lround(MIN(MAX(g, 0), 1) * 255), lround(MIN(MAX(b, 0), 1) * 255)];
}

// Our sheets close with their own animation after the pick callback; present once the
// previous one is really gone (bounded: ~2 s).
- (void)presentWhenFree:(UIViewController *)vc tries:(int)n {
    [CLDPickerHost present:vc from:self];
}
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)vc {
    [self savePickedColor:self.pickedColor ?: vc.selectedColor];
}
// What a colour window gave is saved under the key it was opened for (the mod's own window and the system one).
- (void)savePickedColor:(UIColor *)picked {
    NSString *key = self.pickingColorKey;
    self.pickingColorKey = nil;
    NSString *hex = key ? CLDHexOfColor(picked) : nil;
    self.pickedColor = nil;
    if (!hex) return;
    BOOL changedAccent = [key isEqualToString:@"accent.custom"] &&
        (CLDSettings.shared.accent != CLDAccentCustom || ![hex isEqual:[CLDSettings.shared objectForKey:key]] || [CLDSettings.shared boolForKey:@"feature.mood"]);
    if (changedAccent && [CLDSettings.shared boolForKey:@"feature.mood"]) {
        [CLDSettings.shared setBool:NO forKey:@"feature.mood"];
        CLDThemeSetLiveAccent(nil);
    }
    [CLDSettings.shared setObject:hex forKey:key];
    if([key hasPrefix:@"profile.stop"])[CLDSettings.shared setInteger:12 forKey:@"profile.gradientTone"];
    if ([key isEqualToString:@"accent.custom"]) CLDSettings.shared.accent = CLDAccentCustom;
    [CLDSettings.shared flush];
    CLDLog(@"colour %@ = %@", key, hex);
    if (changedAccent) [self utSuggestRestart];
    [self rebuild];
    [self applyChrome];
}
- (NSArray<NSString *> *)fontFamilyNames {
    NSMutableArray *a = [@[CLDL(@"Системный"), CLDL(@"Скруглённый"), CLDL(@"С засечками"), CLDL(@"Моноширинный")] mutableCopy];
    NSString *custom = [self customFontName];
    if (custom && ![custom isEqualToString:@"Minecraft.ttf"]) {   // 2.1.48: the bundled one has its own tile
        NSString *n = [CLDL(@"Свой: ") stringByAppendingString:custom.stringByDeletingPathExtension];
        id cyr = [CLDSettings.shared objectForKey:@"font.customCyrillic"];
        if (cyr && ![cyr boolValue]) n = [n stringByAppendingString:CLDL(@" · без кириллицы")];
        [a addObject:n];
    }
    return a;
}
- (NSArray<NSString *> *)avatarShapeNames { return @[CLDL(@"Круг"), CLDL(@"Сквиркл"), CLDL(@"Печенье"), CLDL(@"Соты"), CLDL(@"Скруглённый квадрат"), CLDL(@"Цветок"), CLDL(@"Сердце"), CLDL(@"Звезда"), CLDL(@"Клевер"), CLDL(@"Ромб")]; }

- (NSString *)accentName { return [self nameIn:[self accentNames] at:CLDAccentRow(CLDSettings.shared.accent)]; }
- (NSString *)nameIn:(NSArray<NSString *> *)names at:(NSInteger)i {
    return (i >= 0 && i < (NSInteger)names.count) ? names[i] : names.firstObject;
}
- (NSInteger)fontScalePct {
    NSInteger pct = [CLDSettings.shared integerForKey:@"font.scalePct"];
    return (pct < 50 || pct > 200) ? 100 : pct;
}
- (NSInteger)oledLevel {   // 1..4 pt
    NSInteger i = [CLDSettings.shared integerForKey:@"oled.intensity"];
    return (i < 1 || i > 4) ? 2 : i;
}
void CLDShowScrollAnimPicker(UIViewController *host, NSInteger mode, void (^onPick)(NSInteger));
- (NSArray<NSString *> *)avatarSideNames { return @[CLDL(@"Как в TikTok"), CLDL(@"Слева"), CLDL(@"Справа")]; }
- (NSInteger)avatarSide {
    NSInteger i = [CLDSettings.shared integerForKey:@"profile.avatarSide"];
    return i >= 0 && i <= 2 ? i : 0;
}
- (NSArray<NSString *> *)typingDeleteNames { return @[CLDL(@"Как появление, наоборот"), CLDL(@"Рассыпается в пыль")]; }
- (NSInteger)typingDeleteMode {
    id v = [CLDSettings.shared objectForKey:@"typing.delete"];
    return v ? ([v boolValue] ? 1 : 0) : 1;
}
- (NSArray<NSString *> *)typingNames { return @[CLDL(@"Выкл"), CLDL(@"Подъём снизу"), CLDL(@"Размытие"), CLDL(@"Пружина"), CLDL(@"Падение"), CLDL(@"Вращение"), CLDL(@"Печатная машинка")]; }
- (float)typingSpeed {
    float v = [[CLDSettings.shared objectForKey:@"typing.speed"] floatValue];
    return v >= 0.5 ? v : 1.0f;
}

- (NSArray<NSString *> *)oledNames { return @[@"1 pt", @"2 pt", @"3 pt", @"4 pt"]; }
- (NSString *)customFontName {
    id n = [CLDSettings.shared objectForKey:@"font.custom"];
    return ([n isKindOfClass:NSString.class] && [(NSString *)n length]) ? n : nil;
}
- (NSString *)regionName {
    return CLDRegionNameAt((int)[CLDSettings.shared integerForKey:@"region.index"]);
}

#pragma mark - Build

- (UIView *)sectionLabel:(NSString *)text {
    CLDTheme *t = CLDTheme.shared;
    UIView *wrap = [UIView new];
    wrap.tag = kSectionTag;
    wrap.accessibilityLabel = text;
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [t bodyFontOfSize:13.5 weight:UIFontWeightSemibold];
    l.textColor = t.textMuted;
    if (t.design == CLDDesignNothing) {
        l.text = text.uppercaseString;
        l.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightMedium];
        l.attributedText = [[NSAttributedString alloc] initWithString:text.uppercaseString attributes:@{
            NSKernAttributeName: @1.4, NSFontAttributeName: l.font, NSForegroundColorAttributeName: t.textMuted }];
    }
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:l];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:6],
        [l.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
    ]];
    return wrap;
}

// «Вышла версия»: SkyStore 1.0.4+ answers the patcher URL scheme; without it (or an older one)
// the patcher's post in the mod's Telegram channel is offered.

static UIImage *UTCoverMark(UIColor *ink) {
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(280,280)] imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        CGContextTranslateCTM(ctx.CGContext,44.5,32.5);
    const CGPoint points[][10] = {
        {{0,51},{87,0},{87,37},{51,63},{95,93},{140,63},{104,37},{104,0},{191,51},{95,106}},
        {{0,51},{95,106},{95,215},{10,166},{35,151},{78,176},{78,115},{34,90},{34,137},{0,156}},
        {{95,106},{191,51},{191,156},{158,137},{158,90},{113,115},{113,176},{157,151},{181,166},{95,215}},
    };
        for(int face=0;face<3;face++){
            UIBezierPath *path=[UIBezierPath bezierPath];
            [path moveToPoint:points[face][0]];
            for(int j=1;j<10;j++)[path addLineToPoint:points[face][j]];
            [path closePath];
            [[ink colorWithAlphaComponent:face==0?1:face==1?.59:.84] setFill];
            [path fill];
        }
    }];
}

// Easter egg: «UnityTok» in the header shows the owner's cat.
// The cat opens on the fifth quick tap (owner 0.42: a single tap was too easy to hit).
- (void)catTap {
    static CFAbsoluteTime first;
    static int taps;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - first > 2.0) { first = now; taps = 0; }
    if (++taps < 5) { [[[UISelectionFeedbackGenerator alloc] init] selectionChanged]; return; }
    taps = 0;
    first = 0;
    [self showCat];
}

// A different cat each time: a shuffled bag so the order varies, every cat shows once before
// any repeat, and the same one never comes up twice in a row across a reshuffle.
__attribute__((unused)) static NSData *CLDNextCatData(void) {
    static NSMutableArray<NSNumber *> *bag;
    static NSInteger last = -1;
    if (!bag.count) {
        NSMutableArray *a = [NSMutableArray array];
        for (int i = 0; i < CLD_CAT_COUNT; i++) [a addObject:@(i)];
        for (NSInteger i = (NSInteger)a.count - 1; i > 0; i--)   // Fisher-Yates
            [a exchangeObjectAtIndex:i withObjectAtIndex:arc4random_uniform((uint32_t)(i + 1))];
        if (CLD_CAT_COUNT > 1 && [a.lastObject integerValue] == last)
            [a exchangeObjectAtIndex:0 withObjectAtIndex:a.count - 1];
        bag = a;
    }
    last = [bag.lastObject integerValue];
    [bag removeLastObject];
    return [NSData dataWithBytesNoCopy:(void *)cld_cats[last].data length:cld_cats[last].len freeWhenDone:NO];
}

// 2.1.4 (owner ТЗ 6.12: «окошко с фотографиями котов, их можно листать, внизу «Коты и кошки подписчиков ✅»; при
// открытии случайный короткий звук мяуканья»). Every cat on a page, the first one random. The meow is synthesised here
// (no sound files ship with the mod): a pitch that rises and falls like «мя-у», with harmonics, vibrato and a soft
// envelope — a little different each time.
static NSData *CLDMeowWAV(void) {
    const int rate = 22050;
    double dur = 0.45 + arc4random_uniform(30) / 100.0;           // 0.45–0.75 s
    double f0 = 520 + arc4random_uniform(220), peak = f0 * (1.35 + arc4random_uniform(30) / 100.0), end = f0 * 0.8;
    int n = (int)(dur * rate);
    NSMutableData *pcm = [NSMutableData dataWithLength:(NSUInteger)n * 2];
    int16_t *o = pcm.mutableBytes;
    double phase = 0;
    for (int i = 0; i < n; i++) {
        double t = (double)i / n;
        double f = t < 0.35 ? f0 + (peak - f0) * sin(t / 0.35 * M_PI_2) : peak + (end - peak) * ((t - 0.35) / 0.65);
        f *= 1 + 0.012 * sin(2 * M_PI * 6.5 * i / rate);           // vibrato
        phase += 2 * M_PI * f / rate;
        double vow = 0.5 + 0.5 * sin(M_PI * MIN(1.0, t * 1.4));      // «м» → «я» → «у»: brighter in the middle
        double v = sin(phase) + 0.55 * vow * sin(2 * phase) + 0.3 * vow * sin(3 * phase) + 0.12 * sin(4 * phase);
        double env = MIN(1.0, t / 0.08) * MIN(1.0, (1 - t) / 0.25);
        o[i] = (int16_t)(MAX(-1.0, MIN(1.0, v * env * 0.28)) * 32767);
    }
    NSMutableData *wav = [NSMutableData data];
    uint32_t dataLen = (uint32_t)pcm.length, riff = 36 + dataLen, sr = rate, br = rate * 2, fmtLen = 16;
    uint16_t fmt = 1, ch = 1, align = 2, bits = 16;
    [wav appendBytes:"RIFF" length:4]; [wav appendBytes:&riff length:4]; [wav appendBytes:"WAVEfmt " length:8];
    [wav appendBytes:&fmtLen length:4]; [wav appendBytes:&fmt length:2]; [wav appendBytes:&ch length:2];
    [wav appendBytes:&sr length:4]; [wav appendBytes:&br length:4]; [wav appendBytes:&align length:2]; [wav appendBytes:&bits length:2];
    [wav appendBytes:"data" length:4]; [wav appendBytes:&dataLen length:4]; [wav appendData:pcm];
    return wav;
}
static AVAudioPlayer *gMeow;

- (void)showCat {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.blackColor;
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    vc.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    UIScrollView *pager = [UIScrollView new];
    pager.pagingEnabled = YES;
    pager.showsHorizontalScrollIndicator = NO;
    pager.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:pager];
    UIStackView *row = [UIStackView new];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [pager addSubview:row];
    NSInteger first = arc4random_uniform(CLD_CAT_COUNT);
    for (int k = 0; k < CLD_CAT_COUNT; k++) {
        int i = (int)((first + k) % CLD_CAT_COUNT);
        UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)cld_cats[i].data length:cld_cats[i].len freeWhenDone:NO]]];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.translatesAutoresizingMaskIntoConstraints = NO;
        [row addArrangedSubview:iv];
        [iv.widthAnchor constraintEqualToAnchor:pager.frameLayoutGuide.widthAnchor].active = YES;
        [iv.heightAnchor constraintEqualToAnchor:pager.frameLayoutGuide.heightAnchor].active = YES;
    }
    UILabel *cap = [UILabel new];
    cap.text = CLDL(@"Коты и кошки подписчиков ✅");
    cap.textColor = UIColor.whiteColor;
    cap.font = [CLDTheme.shared displayFontOfSize:17 weight:UIFontWeightBold];
    cap.textAlignment = NSTextAlignmentCenter;
    cap.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:cap];
    UILabel *hint = [UILabel new];
    hint.text = [NSString stringWithFormat:CLDL(@"листай · %d"), CLD_CAT_COUNT];
    hint.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    hint.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    hint.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:hint];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:
                     [UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    close.tintColor = [UIColor colorWithWhite:1 alpha:0.85];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:close];
    UILayoutGuide *g = vc.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [pager.topAnchor constraintEqualToAnchor:g.topAnchor constant:56],
        [pager.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor],
        [pager.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor],
        [pager.bottomAnchor constraintEqualToAnchor:cap.topAnchor constant:-14],
        [row.topAnchor constraintEqualToAnchor:pager.contentLayoutGuide.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:pager.contentLayoutGuide.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:pager.contentLayoutGuide.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:pager.contentLayoutGuide.trailingAnchor],
        [cap.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],
        [cap.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],
        [cap.bottomAnchor constraintEqualToAnchor:hint.topAnchor constant:-4],
        [hint.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [hint.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-16],
        [close.topAnchor constraintEqualToAnchor:g.topAnchor constant:8],
        [close.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-16],
        [close.widthAnchor constraintEqualToConstant:44],
        [close.heightAnchor constraintEqualToConstant:44],
    ]];
    __weak UIViewController *wvc = vc;
    [close addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { [wvc dismissViewControllerAnimated:YES completion:nil]; }]
    forControlEvents:UIControlEventTouchUpInside];
    UISwipeGestureRecognizer *down = [UISwipeGestureRecognizer new];
    down.direction = UISwipeGestureRecognizerDirectionDown;
    [down addTarget:self action:@selector(dismissCat:)];
    [vc.view addGestureRecognizer:down];
    [self presentWhenFree:vc tries:0];
    @try {
        gMeow = [[AVAudioPlayer alloc] initWithData:CLDMeowWAV() error:nil];
        gMeow.volume = 0.9;
        [gMeow play];
    } @catch (__unused NSException *e) {}
}

- (void)dismissCat:(UIGestureRecognizer *)g {
    [self.presentedViewController dismissViewControllerAnimated:YES completion:nil];
}

- (UIView *)quickToggle:(NSString *)symbol title:(NSString *)title key:(NSString *)key info:(NSString *)info {
    CLDTheme *t = CLDTheme.shared;
    BOOL on = [CLDSettings.shared storedBoolForKey:key];
    UIColor *acc = t.accentBright;
    // 2.1.54 (owner: «без резких переходов, переизбытка цветов»): a switched-on tile is tonal (the accent's pale container),
    // an off one the plain surface; a tap changes it in place, the page is not rebuilt.
    UIColor *onInk = t.accentPillFg;
    UIButton *tile = [UIButton buttonWithType:UIButtonTypeCustom];
    tile.backgroundColor = on ? t.accentPillBg : t.surface;
    tile.layer.cornerRadius = 18;
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    tile.accessibilityLabel = title;
    tile.accessibilityValue = on ? CLDL(@"включено") : CLDL(@"выключено");
    [tile.heightAnchor constraintEqualToConstant:52].active = YES;
    UIImageView *ic = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:
                        [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]];
    ic.tintColor = on ? onInk : acc;
    ic.contentMode = UIViewContentModeCenter;
    UILabel *l = [UILabel new];
    l.text = title;
    l.font = [t bodyFontOfSize:14 weight:UIFontWeightSemibold];
    l.textColor = on ? onInk : t.textPrimary;
    l.adjustsFontSizeToFitWidth = YES;
    l.minimumScaleFactor = 0.75;
    UIButton *i = [UIButton buttonWithType:UIButtonTypeSystem];
    i.tintColor = on ? [onInk colorWithAlphaComponent:0.7] : t.textMuted;
    [i setImage:UTInfoGlyph(18) forState:UIControlStateNormal];
    i.accessibilityLabel = [NSString stringWithFormat:@"%@: %@", title, CLDL(@"Что это")];
    [i addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { [CLDInfoCard showWithIcon:nil tint:nil title:title body:info details:@[]]; }]
       forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[ic, l, i]) { v.translatesAutoresizingMaskIntoConstraints = NO; v.userInteractionEnabled = v == i; [tile addSubview:v]; }
    [NSLayoutConstraint activateConstraints:@[
        [ic.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:12], [ic.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [ic.widthAnchor constraintEqualToConstant:22],
        [l.leadingAnchor constraintEqualToAnchor:ic.trailingAnchor constant:8], [l.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [i.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-6], [i.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [i.widthAnchor constraintEqualToConstant:36], [i.heightAnchor constraintEqualToConstant:44],
        [l.trailingAnchor constraintLessThanOrEqualToAnchor:i.leadingAnchor constant:-2],
    ]];
    __weak typeof(self) weakPerf=self;
    __weak UIButton *wt = tile;
    __weak UIImageView *wic = ic;
    __weak UILabel *wl = l;
    __weak UIButton *wi = i;
    [tile addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        [[UIImpactFeedbackGenerator new] impactOccurred];
        BOOL now = ![CLDSettings.shared storedBoolForKey:key];
        [CLDSettings.shared setBool:now forKey:key];
        if(now && [key isEqual:@"perf.mode"])[weakPerf unityTokPerformancePrompt];
        [UIView animateWithDuration:UTTime(0.25) delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:^{
            wt.backgroundColor = now ? t.accentPillBg : t.surface;
            wic.tintColor = now ? onInk : acc;
            wl.textColor = now ? onInk : t.textPrimary;
            wi.tintColor = now ? [onInk colorWithAlphaComponent:0.7] : t.textMuted;
        } completion:nil];
        wt.accessibilityValue = now ? CLDL(@"включено") : CLDL(@"выключено");
    }] forControlEvents:UIControlEventTouchUpInside];
    return tile;
}
// 2.1.52 (the reference's «Оформление» card, photo 19): the look at a glance — «Aa» in the menu's font with the accent
// colours under it, a gear into the section, and the design system right on the card.
- (UIView *)lookCard {
    CLDTheme *t = CLDTheme.shared;
    UIView *card = [UIView new];
    card.backgroundColor = t.surface;   // 2.1.54: the same surface as the header and the lists
    card.layer.cornerRadius = UTCornerRadius(24);
    card.layer.cornerCurve = kCACornerCurveContinuous;
    UILabel *title = [UILabel new];
    title.text = CLDL(@"Оформление");
    title.font = [t displayFontOfSize:20 weight:UIFontWeightSemibold];
    title.textColor = t.textPrimary;
    UILabel *aa = [UILabel new];
    aa.text = @"Aa";
    aa.font = [t displayFontOfSize:22 weight:UIFontWeightBold];
    aa.textColor = t.textPrimary;
    UIStackView *dots = [UIStackView new];
    dots.spacing = 3;
    NSArray<UIColor *> *sw = [self accentSwatches];
    for (NSUInteger k = 0; k < MIN((NSUInteger)4, sw.count); k++) {
        UIView *d = [UIView new];
        d.backgroundColor = sw[k];
        d.layer.cornerRadius = 4;
        [d.widthAnchor constraintEqualToConstant:8].active = YES;
        [d.heightAnchor constraintEqualToConstant:8].active = YES;
        [dots addArrangedSubview:d];
    }
    UIStackView *mark = [[UIStackView alloc] initWithArrangedSubviews:@[aa, dots]];
    mark.axis = UILayoutConstraintAxisVertical;
    mark.alignment = UIStackViewAlignmentCenter;
    mark.spacing = 2;
    UIButton *gear = [UIButton buttonWithType:UIButtonTypeSystem];
    [gear setImage:[UIImage systemImageNamed:@"gearshape.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    gear.tintColor = t.textPrimary;
    gear.backgroundColor = [t.textPrimary colorWithAlphaComponent:0.1];
    gear.layer.cornerRadius = 22;
    gear.accessibilityLabel = CLDL(@"Оформление");
    [gear.widthAnchor constraintEqualToConstant:44].active = YES;
    [gear.heightAnchor constraintEqualToConstant:44].active = YES;
    __weak typeof(self) ws = self;
    [gear addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { [ws openSection:CLDL(@"Оформление") from:nil]; }] forControlEvents:UIControlEventTouchUpInside];
    UIView *spacer = [UIView new];
    [spacer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[title, spacer, mark, gear]];
    top.alignment = UIStackViewAlignmentCenter;
    top.spacing = 12;
    CLDSegments *seg = [[CLDSegments alloc] initWithLabels:[self designNames] chosen:(CLDTheme.shared.winter ? 2 : CLDTheme.shared.design == CLDDesignNothing ? 1 : 0)];
    seg.onPick = ^(NSInteger i) { dispatch_async(dispatch_get_main_queue(), ^{ [ws applyDesign:i]; }); };
    [seg.heightAnchor constraintEqualToConstant:44].active = YES;
    UIStackView *all = [[UIStackView alloc] initWithArrangedSubviews:@[top, seg]];
    all.axis = UILayoutConstraintAxisVertical;
    all.spacing = 14;
    all.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:all];
    [NSLayoutConstraint activateConstraints:@[
        [all.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [all.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [all.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [all.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
    ]];
    return card;
}
- (UIView *)quickToggles {
    UIView *(^pair)(UIView *, UIView *) = ^UIView *(UIView *a, UIView *b) {
        UIStackView *r = [[UIStackView alloc] initWithArrangedSubviews:@[a, b]];
        r.distribution = UIStackViewDistributionFillEqually;
        r.spacing = 8;
        return r;
    };
    UIStackView *all = [[UIStackView alloc] initWithArrangedSubviews:@[
        pair([self quickToggle:@"eye.slash" title:CLDL(@"Призрак") key:@"feature.ghost"
                         info:@"Выбери, что скрывать. После «Прочитать всё» отметки о прочтении разрешены на 8 секунд. Скрытие просмотров видео отключает их добавление в историю."],
             [self quickToggle:@"speedometer" title:CLDL(@"Быстрый режим") key:@"perf.mode"
                         info:CLDL(@"Отключает эффекты UnityTok, анимации интерфейса и переходы между страницами. Видео продолжает воспроизводиться. После выключения настройки эффектов восстановятся.")]),
        pair([self quickToggle:@"forward.end.fill" title:CLDL(@"Пропуск спонсоров") key:@"sponsor.skip"
                         info:CLDL(@"рекламные вставки в видео пропускаются сами, по звуку")],
             [self quickToggle:@"car.fill" title:CLDL(@"Укачивание") key:@"fun.motionCues"
                         info:CLDL(@"точки по краям двигаются вместе с машиной, как на iPhone")]),
    ]];
    all.axis = UILayoutConstraintAxisVertical;
    all.spacing = 8;
    return all;
}
// 2.1.54 (owner: «дизайн меню более минималистичным, без резких переходов, переизбытка цветов; штуку сверху более
// минималистичной, только с тгк и сурсами, кнопки более под цвет акцента»): a quiet surface instead of the accent fill —
// the logo and the name in one line with the version under it, and two tonal accent buttons, the channel and the sources.
- (CLDSurfaceView *)cardWithRows:(NSArray<CLDRowView *> *)rows {
    CLDTheme *t = CLDTheme.shared;
    // 2.1.24 (owner: «меню как у эталона 1:1»): Material 3 lists as the reference draws them — no card under them; every
    // row is a tile of its own, 2 pt apart, the list's ends with corners of 16 and the inner ones of 4.
    BOOL m3 = (t.design == CLDDesignWinter || t.design == CLDDesignExpressive);
    CLDSurfaceView *card = [[CLDSurfaceView alloc] initWithRadius:m3 ? 16 : t.groupRadius];
    card.elevated = !m3;
    card.light = YES;   // 2.1.9: the menu's sections — Liquid Glass without a backdrop (see CLDSurfaceView)
    card.bare = m3 || t.design==CLDDesignNothing;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *rowStack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    rowStack.axis = UILayoutConstraintAxisVertical;
    rowStack.spacing = t.design==CLDDesignNothing?7:t.design==CLDDesignExpressive?3:m3 ? 7 : 1;
    rowStack.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:rowStack];
    [NSLayoutConstraint activateConstraints:@[
        [rowStack.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [rowStack.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [rowStack.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [rowStack.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
    ]];
    [rows enumerateObjectsUsingBlock:^(CLDRowView *row, NSUInteger i, BOOL *stop) {
        CGFloat h = [row respondsToSelector:@selector(preferredHeight)] ? [row preferredHeight] : t.rowHeight;
        [row.heightAnchor constraintEqualToConstant:h].active = YES;
        row.showSeparator = (i > 0) && !m3 && t.design!=CLDDesignNothing;
        if(t.design==CLDDesignNothing && [row respondsToSelector:@selector(setTileFill:)]) {
            row.tileFill=t.surface;
            row.tileTop=row.tileBottom=(row.below || row.preview)?18:MIN(28,h*.5);
        }
        if (m3 && [row respondsToSelector:@selector(setTileFill:)]) {
            row.tileFill = t.design==CLDDesignExpressive?UTPanelTone(row.isOn?.23:.105):i%2 ? t.surface2 : t.surface;
            if(t.design!=CLDDesignExpressive && !row.below && !row.preview) {
                row.layer.borderWidth=.65;
                row.layer.borderColor=[t.accentBright colorWithAlphaComponent:.15].CGColor;
                row.layer.cornerRadius=UTCornerRadius(20);
                row.layer.cornerCurve=kCACornerCurveContinuous;
                [self utFloat:row index:i];
            }
            row.tileTop = t.design==CLDDesignExpressive?(i==0?26:5):20;
            row.tileBottom = t.design==CLDDesignExpressive?(i+1==rows.count?26:5):20;
        }
        [row addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(rowLongPressed:)]];
    }];
    return card;
}

// Long press on a row: its full name and what it does (owner, 0.20).
// 2.1.4 (owner ТЗ §10: «зажми любую функцию — она с красивой анимацией закрепляется в самом верху меню»): a long press
// pins / unpins the row (at most 4); «Что это» shows its description as before.
- (NSArray<NSString *> *)pinnedTitles {
    id v = [CLDSettings.shared objectForKey:@"menu.pinned"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (void)rowLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan || ![g.view isKindOfClass:CLDRowView.class]) return;
    CLDRowView *row = (CLDRowView *)g.view;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    NSString *t = row.titleText;
    if (!t.length) return;
    BOOL pinned = [[self pinnedTitles] containsObject:t];
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:t subtitle:nil
                      actions:@[pinned ? CLDL(@"Открепить") : CLDL(@"Закрепить наверху"), CLDL(@"Что это")]
                      symbols:@[pinned ? @"pin.slash" : @"pin.fill", @"info.circle"] destructive:-1 onPick:^(NSInteger i) {
        if (i == 1) { [ws showDetailOf:row]; return; }
        NSMutableArray *p = [[ws pinnedTitles] mutableCopy];
        if (pinned) [p removeObject:t];
        else {
            if (p.count >= 4) [p removeObjectAtIndex:0];   // at most 4: the oldest gives way
            [p addObject:t];
        }
        [CLDSettings.shared setObject:p forKey:@"menu.pinned"];
        [ws rebuild];
        // the pinned tile flies in at the top
        UIView *pins = ws.stack.arrangedSubviews.firstObject;
        if (!pinned && pins) {
            pins.transform = CGAffineTransformMakeScale(0.9, 0.9); pins.alpha = 0;
            [UIView animateWithDuration:UTTime(0.45) delay:0.05 usingSpringWithDamping:UTDrag(0.7) initialSpringVelocity:0.5 options:0
                             animations:^{ pins.transform = CGAffineTransformIdentity; pins.alpha = 1; } completion:nil];
            [ws.scroll setContentOffset:CGPointMake(0, -ws.scroll.adjustedContentInset.top) animated:YES];
        }
    }];
}

// One pinned tile: the row's icon, name and state; a tap does what the row does (a switch flips), the pencil opens the
// section with the function's settings.
- (UIView *)pinTileFor:(CLDRowView *)row section:(NSString *)section big:(BOOL)big {
    CLDTheme *t = CLDTheme.shared;
    UIControl *tile = [UIControl new];
    tile.translatesAutoresizingMaskIntoConstraints = NO;
    BOOL toggle = row.trailingKind == CLDTrailingToggle;
    tile.backgroundColor = toggle && row.isOn ? [t.accentBright colorWithAlphaComponent:0.28] : (t.surface2 ?: t.surface);
    tile.layer.cornerRadius = UTCornerRadius(24);
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    CLDSparkChip *chip = [[CLDSparkChip alloc] initWithSymbol:row.symbolName ?: @"star" soft:!(toggle && row.isOn)];
    chip.userInteractionEnabled = NO;
    chip.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *name = [UILabel new];
    name.text = row.titleText;
    name.font = [t displayFontOfSize:big ? 17 : 15 weight:UIFontWeightBold];
    name.textColor = t.textPrimary;
    name.numberOfLines = 2;
    name.adjustsFontSizeToFitWidth = YES;
    name.minimumScaleFactor = 0.75;
    name.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *state = [UILabel new];
    state.text = toggle ? (row.isOn ? CLDL(@"включено") : CLDL(@"выключено")) : (row.value.length ? row.value : @"");
    state.font = [t bodyFontOfSize:12 weight:UIFontWeightSemibold];
    state.textColor = toggle && row.isOn ? t.accentBright : t.textMuted;
    state.translatesAutoresizingMaskIntoConstraints = NO;
    for (UIView *v in @[chip, name, state]) [tile addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [tile.heightAnchor constraintEqualToConstant:big ? 84 : 118],
        [chip.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:14],
        [chip.topAnchor constraintEqualToAnchor:tile.topAnchor constant:14],
        [chip.widthAnchor constraintEqualToConstant:36], [chip.heightAnchor constraintEqualToConstant:36],
        [name.leadingAnchor constraintEqualToAnchor:big ? chip.trailingAnchor : tile.leadingAnchor constant:big ? 12 : 14],
        [name.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-40],
        big ? [name.topAnchor constraintEqualToAnchor:tile.topAnchor constant:18] : [name.topAnchor constraintEqualToAnchor:chip.bottomAnchor constant:10],
        [state.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
        [state.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:2],
    ]];
    __weak typeof(self) ws = self;
    __weak CLDRowView *wr = row;
    [tile addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        [[UISelectionFeedbackGenerator new] selectionChanged];
        CLDRowView *r = wr;
        if (!r) return;
        if (r.trailingKind == CLDTrailingToggle) { if (r.onToggle) r.onToggle(!r.isOn); [ws rebuild]; }
        else if (r.onTap) r.onTap();
    }] forControlEvents:UIControlEventTouchUpInside];
    if (section.length) {   // the pencil: the function's section
        UIButton *pen = [UIButton buttonWithType:UIButtonTypeSystem];
        [pen setImage:[UIImage systemImageNamed:@"pencil.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
        pen.tintColor = t.accentBright;
        pen.translatesAutoresizingMaskIntoConstraints = NO;
        [tile addSubview:pen];
        [NSLayoutConstraint activateConstraints:@[
            [pen.topAnchor constraintEqualToAnchor:tile.topAnchor constant:8],
            [pen.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-8],
            [pen.widthAnchor constraintEqualToConstant:32], [pen.heightAnchor constraintEqualToConstant:32],
        ]];
        [pen addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
            CLDSettingsViewController *pg = [CLDSettingsViewController new];
            pg.page = section;
            pg.uiSnapshot = ws.uiSnapshot;
            pg.contextAweme = ws.contextAweme;
            [ws.navigationController pushViewController:pg animated:UTFeel()!=2];
        }] forControlEvents:UIControlEventTouchUpInside];
    }
    return tile;
}
- (UIView *)pinnedArea {
    NSMutableArray<UIView *> *tiles = [NSMutableArray array];
    NSArray *titles = [self pinnedTitles];
    NSMutableArray *live = [NSMutableArray array];
    for (NSString *t in titles) if (_pinRows[t]) [live addObject:t];
    if (!live.count) return nil;
    BOOL big = live.count == 1;
    for (NSString *t in live) [tiles addObject:[self pinTileFor:_pinRows[t] section:_pinSections[t] big:big]];
    UIStackView *v = [UIStackView new];
    v.axis = UILayoutConstraintAxisVertical;
    v.spacing = 10;
    for (NSUInteger i = 0; i < tiles.count; i += 2) {
        UIStackView *h = [UIStackView new];
        h.axis = UILayoutConstraintAxisHorizontal;
        h.spacing = 10;
        h.distribution = UIStackViewDistributionFillEqually;
        [h addArrangedSubview:tiles[i]];
        if (i + 1 < tiles.count) [h addArrangedSubview:tiles[i + 1]];
        else if (!big) [h addArrangedSubview:[UIView new]];   // an odd one stays square
        [v addArrangedSubview:h];
    }
    return v;
}

- (void)showDetailOf:(CLDRowView *)row {
    if (!row) return;
    NSString *text = row.detail.length ? row.detail : row.subtitleText.length ? row.subtitleText : CLDL(@"Нажми, чтобы открыть или переключить.");
    // 2.1.48 (owner: «когда нажимаешь i для просмотра функции полностью … посередине экрана, как при нажатии на бейдж»)
    [CLDInfoCard showWithIcon:nil tint:nil title:row.titleText ?: @"" body:text details:@[]];
}

// Longer descriptions for the long press, by setting key.
+ (NSDictionary<NSString *, NSString *> *)rowDetails {
    return @{
        @"feature.accentTint": CLDL(@"Перекрашивает элементы TikTok в цвет акцента мода: лайк, кнопку подписки, полосу перемотки (волной) и т. п."),
        @"feature.m3TabBar": CLDL(@"Нижняя панель в стиле выбранной темы, активная вкладка раскрывается с подписью. Применяется после перезапуска TikTok."),
        @"feature.m3Profile": CLDL(@"Счётчики и описание профиля на плашках в тонах акцента, кнопки «Изменить» и «Поделиться» капсулами, аватарку можно поставить слева или справа. Применяется сразу."),
        @"feature.downloads": CLDL(@"«Поделиться» → «Скачать» открывает меню мода: видео или фото без водяного знака, аудио или скачивание как в TikTok. В историях появляется своя кнопка «Скачать»."),
        @"feature.hideAds": CLDL(@"Видео с пометкой «Реклама» не попадают в ленты."),
        @"feature.hideLive": CLDL(@"Прямые эфиры не попадают в ленту рекомендаций."),
        @"feature.hideAI": CLDL(@"Убирает из ленты видео, которые TikTok пометил как созданные ИИ."),
        @"comments.copyNoAt": CLDL(@"При копировании комментария берётся только его текст, без «@автор:» в начале."),
        @"mood.feed": CLDL(@"Пока выбрано настроение (не «Обычный»), мод смотрит хэштеги и описание видео в ленте «Для вас» и пролистывает ролики, где нет слов этого настроения — в любых формах и на русском, украинском и английском (например, для «Грустного»: #грусть, #грустное, #sad, #тоска, #одиночество…). Если подходящих долго нет, мод предложит открыть страницу хэштега. Профили, поиск и страницы хэштегов не трогаются."),
        @"comments.repost": CLDL(@"TikTok включает репост комментариев не всем. Мод отвечает экспериментам TikTok «включено», и в меню долгого нажатия на комментарий появляется «Репост». Если окно репостов начнёт вылетать — выключи. Применяется после перезапуска."),
        @"feature.profileBanner": CLDL(@"Включает функцию TikTok «фон профиля»: «Изменить профиль» → фон. Баннер видят все. После перезапуска."),
        @"feature.ghost": @"Выбери, что скрывать. После «Прочитать всё» отметки о прочтении разрешены на 8 секунд. Скрытие просмотров видео отключает их добавление в историю.",
        @"feature.keepDeleted": @"Полученные сообщения остаются полупрозрачными после отмены. В фоне это работает при доставке данных iOS, после запуска — при синхронизации, если текст или вложение ещё доступны.",
        @"feature.regionSpoof": CLDL(@"Выбранная страна применяется к запросам TikTok, данным оператора, локали и часовому поясу после перезапуска. Показ контента зависит от сервера. При выключенной подмене обработчики региона не устанавливаются."),
        @"feature.streak": CLDL(@"Когда огонёк ждёт твоего сообщения, мод сам отправляет текст огонька людям из списка «Кому продлевать» (по умолчанию включены все, выключить можно каждого). Отправка идёт, только пока TikTok открыт: в фоне iOS не даёт ему работать."),
        @"fun.zeroG": CLDL(@"Встряхни телефон — все элементы интерфейса разлетятся и будут плавать, следуя наклону телефона. Встряхни ещё раз — всё плавно вернётся на место."),
        kFlagAvatarShape: CLDL(@"Все аватарки в TikTok — в выбранной форме. Кольца историй тоже: в цвете акцента, если история не просмотрена, серые — если просмотрена."),
        @"avatar.border": CLDL(@"Тонкий контур по форме аватарки."),
        @"avatar.banners": CLDL(@"Фон шапки профиля тоже обрезается по форме аватарки."),
        kFlagOLED: CLDL(@"Кнопки и подпись над видео и нижняя панель раз в 20 секунд сдвигаются на пару точек, а через 4 секунды без касаний становятся тусклее. Список и свайпы не двигаются. Коснись экрана, и яркость вернётся."),
        @"feature.accentSurfaces": CLDL(@"Фоны, серые плашки, кнопки и чипы TikTok (профиль, входящие) — в светлых или тёмных тонах акцента. Фон комментариев и настроек следует теме TikTok. Текст не меняется. Полностью — после перезапуска."),
        @"feature.videoMeta": CLDL(@"Рядом с ником автора на любом видео — сколько ему и флаг страны, откуда оно выложено. На видео из профиля заменяет надпись TikTok «· N назад»."),
        @"feature.roundCovers": CLDL(@"Обложки видео в профилях, поиске и других списках — со скруглёнными углами. Степень скругления — строкой ниже."),
        @"feature.readAll": CLDL(@"Зажми вкладку «Входящие» — мод предложит прочитать все уведомления и чаты на сервере, чтобы счётчик не висел. Работает и с режимом призрака: отправляется только отметка о прочтении."),
        @"comments.translateAll": @"Нажми кнопку перевода в шапке комментариев. TikTok переведёт загруженные комментарии и новые ответы при прокрутке. Нажми ещё раз для возврата оригиналов.",
        @"feed.fastStart": @"При запуске UnityTok раньше начинает штатную предзагрузку рекомендаций. Эффект зависит от сети. В режиме энергосбережения предзагрузка не запускается.",
        @"oled.blackUI": @"Меняет нейтральные фоны интерфейса на чистый чёрный. Видео, фотографии и акцентные цвета сохраняются.",
        @"profile.gradient": @"Окрашивает имя и @username только на этом устройстве. Выбор любого из трёх цветов включает свою палитру. Можно менять скорость и направление или оставить цвета неподвижными.",
        @"video.backdrop": CLDL(@"Выбери цветное свечение Ambient или размытую копию кадра на полях видео."),
        @"feed.smartPause": CLDL(@"Когда проводные или Bluetooth-наушники отключаются, текущий ролик в ленте ставится на паузу. При подключении он не запустится сам. Снятие одного наушника без отключения звука зависит от датчиков гарнитуры."),
        @"settings.screenshotMark": CLDL(@"В портретном режиме UnityTok помещает логотип в область камеры на iPhone с Dynamic Island. Цвет и стиль зависят от темы. Если iOS перекрыла знак, выбери готовый снимок ниже и сохрани копию через «Поделиться». Оригинал останется без изменений."),
        @"particles.enabled": CLDL(@"Выбери эффект, область, плотность и скорость. При отключении выбор сохранится. Новогодний снег настраивается отдельно в оформлении."),
        @"winter.garland": CLDL(@"В разделе «Огонёк» каждая лампочка соответствует одному чату. После подтверждения продления она загорается. Серые огоньки не светятся."),
        @"ut.eye": @"Глаз вверху ленты включает простой экран TikTok. Вкладки, поиск, описание и боковые кнопки скрываются, управление видео остаётся. Листай ролики и фотографии. Номер фото виден по центру над полосой просмотра. Нажми глаз ещё раз или нажми крестик, чтобы вернуть интерфейс.",
        @"feed.nextPart": @"Для роликов с номером части в описании или субтитрах UnityTok проверяет публикации автора. Если совпадения нет, кнопка открывает поиск TikTok по названию.",
        @"settings.spinChips": CLDL(@"Фигура рядом с включённым переключателем делает один оборот за 18 секунд. При выключении вращение останавливается."),
        @"settings.expandCards": CLDL(@"В Material Expressive и NewYear UI подраздел раскрывается из нажатой карточки. Уменьшение движения в iOS отключает эффект."),
        @"settings.touchWave": CLDL(@"При касании строки или переключателя по ней расходится мягкая волна выбранного акцента."),
        @"winter.snow": CLDL(@"Лёгкий снег поверх приложения только в новогодней теме. При уменьшении движения он отключается."),
        @"feed.cleanScreen": CLDL(@"Без касаний выбранные элементы ленты постепенно становятся прозрачнее. Касание или пролистывание сразу возвращает интерфейс. Задержку, видимость и список элементов можно поменять под переключателем."),
        @"loader.unitytok": @"Выбери индикатор загрузки без логотипа. Варианты «Кольцо», «Волна» и «Фигура» показаны в предпросмотре. Выключи функцию, чтобы вернуть индикатор TikTok.",
        @"feature.konata": CLDL(@"Раскрой строку, чтобы выбрать количество, размер, звук и картинку юников. Нажми на юника для звука или перетащи его."),
        @"feed.seekEnabled": @"Оставляет полосу на экране во время просмотра. В режиме «Чистый экран» действует его собственная настройка видимости.",
        @"feed.intensityEnabled": @"Меняет силу выбранной анимации листания. Когда отключено, используется обычная интенсивность. Сначала выбери анимацию листания.",
        @"settings.hapticsEnabled": @"Выбери силу короткой вибрации при переключении функций. При выключении выбор сохранится.",
        @"feed.repostAccent": @"Подсвечивает подпись о репосте в ленте цветом акцента.",
        @"speed.boost": @"Удерживай край видео для временного ускорения. После отпускания плеер возвращает обычную скорость. Для постоянной скорости текущего ролика открой меню видео и выбери скорость в одном из двух рядов.",

        @"perf.mode": CLDL(@"Отключает эффекты UnityTok, анимации интерфейса и переходы между страницами. Видео продолжает воспроизводиться. После выключения настройки эффектов восстановятся."),
        @"fun.motionBlur": CLDL(@"Настоящее размытие в движении: пока лента, комментарии или длинный список (например, «Входящие») прокручиваются, картинка смазывается вдоль движения — чем быстрее, тем длиннее шлейф, как выдержка у камеры. Шапка и нижняя панель остаются чёткими. Не включается в режиме энергосбережения."),
        @"feature.accentText": CLDL(@"Тёмный и серый текст TikTok и значки (иконки вкладок, кнопок) — в тёмных и приглушённых тонах акцента. Белый текст на видео не меняется. Полностью — после перезапуска."),
    };
}

// 0.38 menu: the home screen shows a tile per section (a few short contextual sections stay as
// cards); a section page shows just its own card. While searching, home lists every section.
- (void)addSection:(NSString *)title rows:(NSArray<CLDRowView *> *)rows {
    if(!self.page && ![title hasPrefix:@"fn:"]){
        for(CLDRowView *row in rows){
            NSString *key=objc_getAssociatedObject(row,&utQuickKey);
            if(key.length && row.onToggle && row.titleText.length)_utQuickCatalog[key]=row;
        }
    }
    if (!_pinRows) { _pinRows = [NSMutableDictionary dictionary]; _pinSections = [NSMutableDictionary dictionary]; }
    for (CLDRowView *r in rows) if ([r isKindOfClass:CLDRowView.class] && r.titleText.length && !_pinRows[r.titleText]) {
        _pinRows[r.titleText] = r; _pinSections[r.titleText] = title;
    }
    if (self.page) {
        if ([title isEqualToString:self.page]) {
            if ([title hasPrefix:@"fn:"]) [self addGroupedRows:rows];
            else {
                if (rows.count && rows.firstObject.tag != kGroupTag) {
                    NSDictionary *names = @{CLDL(@"Оформление"):@"Вид", CLDL(@"Чаты"):@"Входящие", CLDL(@"Разделы"):@"Инструменты"};
                    [self.utGroups addObject:[self groupRow:(names[title] ? CLDL(names[title]) : CLDL(@"Основные"))]];
                }
                [self.utGroups addObjectsFromArray:rows];
            }
        }
        return;
    }
    BOOL searching = CLDFold(self.search.text ?: @"").length > 0;
    BOOL fnPage = [title hasPrefix:@"fn:"];   // 2.1.6: a function's own page — never a tile of the menu
    if (searching || [title isEqualToString:CLDL(@"Обновление")] || [title isEqualToString:CLDL(@"Это видео")]) {
        [self.stack addArrangedSubview:[self sectionLabel:fnPage ? [title substringFromIndex:3] : title]];
        [self.stack addArrangedSubview:[self cardWithRows:[self withoutGroups:rows]]];
        return;
    }
    if (fnPage) return;
    if (!_tiles) _tiles = [NSMutableArray array];
    // 2.1.5: several blocks may land in one section (small ones merged into a bigger one): one tile per section.
    if (![_tiles containsObject:title]) [_tiles addObject:title];
}

// Name, symbol and a short line for each section's tile.
- (NSString *)tileNameFor:(NSString *)section {
    if ([section hasPrefix:@"fn:"]) return [section substringFromIndex:3];
    if ([section isEqualToString:CLDL(@"Разделы")]) return CLDL(@"Диагностика");   // 2.1.54 (owner)
    if ([section isEqualToString:CLDL(@"Настройки мода")]) return CLDL(@"Экспорт и импорт");
    return section;
}

- (NSArray<NSString *> *)tileStyleFor:(NSString *)section {
    NSDictionary<NSString *, NSArray *> *m = @{
        CLDL(@"Оформление"):        @[@"paintpalette.fill", CLDL(@"акцент, таббар, шрифт, движение")],
        CLDL(@"Профиль"):           @[@"person.crop.circle.fill", CLDL(@"вид профиля, аватар, репосты")],
        CLDL(@"Лента и видео"):     @[@"play.rectangle.fill", CLDL(@"загрузки, лента, обложки, регион")],
        CLDL(@"Чаты"):              @[@"bubble.left.and.bubble.right.fill", CLDL(@"входящие и комментарии")],
        CLDL(@"Функции"):           @[@"square.grid.2x2.fill", CLDL(@"загрузки, реклама, обложки")],
        CLDL(@"Приватность"):       @[@"eye.slash.fill", CLDL(@"призрак, удалённые сообщения")],
        CLDL(@"Анимация печати"):   @[@"character.cursor.ibeam", CLDL(@"стиль и скорость")],
        CLDL(@"Регион"):            @[@"globe.europe.africa.fill", CLDL(@"страна ленты и поиска")],
        CLDL(@"Огонёк"):            @[@"flame.fill", CLDL(@"продление огоньков")],
        CLDL(@"Аватар"):            @[@"person.crop.circle.fill", CLDL(@"форма, обводка, кольца")],
        CLDL(@"Иконка приложения"): @[@"app.badge.fill", CLDL(@"иконка на экране «Домой»")],
        CLDL(@"Шрифт"):             @[@"textformat", CLDL(@"семейство и размер")],
        CLDL(@"Что нового"): @[@"list.bullet.rectangle.portrait", CLDL(@"история версий")],
        CLDL(@"Развлечения"): @[@"sparkles", CLDL(@"юники, лаги и скримеры")],
        CLDL(@"Скрытие интерфейса"): @[@"eye.slash.circle.fill", CLDL(@"Tako, вкладки сверху")],


        CLDL(@"Мой ник"):           @[@"textformat.abc", CLDL(@"цвет ника — видят все")],
        CLDL(@"Разделы"):           @[@"ellipsis.circle.fill", CLDL(@"логи и отчёт для разработчика")],
        CLDL(@"Настройки мода"):    @[@"arrow.up.arrow.down.circle.fill", CLDL(@"все настройки в файл и обратно")],
    };
    NSArray *s = m[section];
    if (!s && [section hasPrefix:CLDL(@"Админ-панель")]) s = @[@"shield.lefthalf.filled", CLDL(@"значки другим людям")];
    return s ?: @[@"circle.grid.2x2.fill", @""];
}

- (UIView *)utQuickButton {
    UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
    [button setImage:[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
    button.accessibilityLabel=@"Изменить быстрые функции и порядок разделов";
    button.tag=117200;
    button.layer.cornerRadius=22;
    [button.widthAnchor constraintEqualToConstant:44].active=YES;
    [button.heightAnchor constraintEqualToConstant:44].active=YES;
    [button addTarget:self action:@selector(utEditQuick) forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)utEditQuick {
    if(self.presentedViewController || _utEditing)return;
    [self.search resignFirstResponder];self.search.text=@"";
    _utEditing=YES;[self gridEditing:YES];[self rebuild];
}
- (void)utMovePanel:(NSUInteger)from to:(NSInteger)to quick:(BOOL)quick {
    NSMutableArray *keys=quick?[UTOrderedKeys(_utQuickCatalog) mutableCopy]:[_tiles mutableCopy];
    if(to<0 || to>=keys.count || from>=keys.count || from==to)return;
    NSString *key=keys[from];[keys removeObjectAtIndex:from];[keys insertObject:key atIndex:to];
    if(!quick)for(NSUInteger i=0;i<keys.count;i++)keys[i]=_utSectionIDs[keys[i]]?:keys[i];
    if(quick)UTStoreVisibleOrder(keys,_utQuickCatalog);
    else [CLDSettings.shared setObject:keys.copy forKey:@"ut.section.order"];
    [[UISelectionFeedbackGenerator new] selectionChanged];
    CGPoint offset=self.scroll.contentOffset;
    [self rebuild];[self.view layoutIfNeeded];
    self.scroll.contentOffset=offset;
}
- (void)utDragPanel:(UILongPressGestureRecognizer *)drag {
    UIView *tile=drag.view;
    BOOL quick=tile.tag>=30000;
    CGPoint point=[drag locationInView:self.view];
    if(drag.state==UIGestureRecognizerStateBegan){
        _utLift=[tile snapshotViewAfterScreenUpdates:NO];_utLift.userInteractionEnabled=NO;
        _utLift.transform=CGAffineTransformMakeScale(.9,.9);
        [self.view addSubview:_utLift];tile.alpha=.32;
    }
    _utLift.center=point;
    UIView *target=nil;
    for(UIView *candidate in _utPanels.allObjects){
        if((candidate.tag>=30000)!=quick)continue;
        if(CGRectContainsPoint(candidate.bounds,[drag locationInView:candidate])){target=candidate;break;}
    }
    if(_utDrop!=target){
        _utDrop.layer.borderWidth=0;_utDrop=target;
        _utDrop.layer.borderColor=CLDTheme.shared.accentBright.CGColor;_utDrop.layer.borderWidth=3;
    }
    if(drag.state==UIGestureRecognizerStateEnded || drag.state==UIGestureRecognizerStateCancelled || drag.state==UIGestureRecognizerStateFailed){
        [_utLift removeFromSuperview];_utLift=nil;tile.alpha=1;_utDrop.layer.borderWidth=0;_utDrop=nil;
        if(target && drag.state==UIGestureRecognizerStateEnded)[self utMovePanel:tile.tag%10000 to:target.tag%10000 quick:quick];
    }
}
- (void)utEditPanel:(UIControl *)tile index:(NSUInteger)i quick:(BOOL)quick {
    tile.tag=(quick?30000:20000)+i;
    [_utPanels addObject:tile];
    [tile removeTarget:nil action:NULL forControlEvents:UIControlEventAllEvents];
    for(UIView *v in tile.subviews)if([v isKindOfClass:UIControl.class])v.hidden=YES;
    UIView *shield=[UIView new];shield.translatesAutoresizingMaskIntoConstraints=NO;[tile addSubview:shield];
    [NSLayoutConstraint activateConstraints:@[[shield.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],
        [shield.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],[shield.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [shield.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor]]];
    UILongPressGestureRecognizer *lift=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(utDragPanel:)];
    lift.minimumPressDuration=.18;[tile addGestureRecognizer:lift];
    __weak typeof(self) weak=self;
    for(int dir=-1;dir<=1;dir+=2){
        UIButton *btn=[UIButton buttonWithType:UIButtonTypeSystem];
        [btn setImage:[UIImage systemImageNamed:dir<0?@"arrow.up.circle.fill":@"arrow.down.circle.fill"] forState:UIControlStateNormal];
        btn.accessibilityLabel=dir<0?@"Переместить раньше":@"Переместить позже";
        btn.tintColor=UTPanelInk(tile.backgroundColor);
        btn.enabled=dir<0?i>0:i+1<(quick?UTOrderedKeys(_utQuickCatalog).count:_tiles.count);
        btn.translatesAutoresizingMaskIntoConstraints=NO;[shield addSubview:btn];
        [NSLayoutConstraint activateConstraints:@[[btn.topAnchor constraintEqualToAnchor:shield.topAnchor],
            [btn.leadingAnchor constraintEqualToAnchor:shield.leadingAnchor constant:dir<0?4:48],
            [btn.widthAnchor constraintEqualToConstant:44],[btn.heightAnchor constraintEqualToConstant:44]]];
        [btn addAction:[UIAction actionWithHandler:^(UIAction *a){[weak utMovePanel:i to:(NSInteger)i+dir quick:quick];}] forControlEvents:UIControlEventTouchUpInside];
    }
    if(UTFeel()!=2 && !CLDSettings.shared.perfMode && !UIAccessibilityIsReduceMotionEnabled()){
        CAKeyframeAnimation *wiggle=[CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
        wiggle.values=@[@(-.017),@(.017),@(-.017)];wiggle.duration=.26+.018*(i%3);
        wiggle.timeOffset=.11*(i%2);wiggle.repeatCount=HUGE_VALF;
        [tile.layer addAnimation:wiggle forKey:@"ut.edit.wiggle"];
    }
}
- (void)utChooseQuick {
    if(self.presentedViewController)return;
    UTQuickEditor *editor=[[UTQuickEditor alloc]initWithStyle:UITableViewStyleInsetGrouped];
    editor.catalog=[_utQuickCatalog copy];
    __weak typeof(self) weak=self;
    editor.saved=^{[weak rebuild];};
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:editor];
    nav.modalPresentationStyle=UIModalPresentationPageSheet;
    nav.overrideUserInterfaceStyle=CLDTheme.shared.design==CLDDesignNothing?UIUserInterfaceStyleUnspecified:self.traitCollection.userInterfaceStyle;
    nav.sheetPresentationController.prefersGrabberVisible=YES;
    nav.sheetPresentationController.preferredCornerRadius=CLDTheme.shared.design==CLDDesignNothing?20:30;
    [self presentViewController:nav animated:UTFeel()!=2 completion:nil];
}
- (void)utFloat:(UIView *)view index:(NSUInteger)index {
    if(UTFeel()==2 || ![CLDSettings.shared boolForKey:@"settings.floatCards"])return;
    __weak UIView *weak=view;
    dispatch_async(dispatch_get_main_queue(),^{
        UIView *tile=weak;
        if(!tile || !tile.superview)return;
        CGFloat amplitude=[tile isKindOfClass:CLDRowView.class]?1.7:3.3;
        CABasicAnimation *motion=[CABasicAnimation animationWithKeyPath:@"position.y"];
        motion.additive=YES;
        motion.fromValue=@(-amplitude);motion.toValue=@(amplitude);
        motion.duration=UTTime(1.65+.14*(index%4));motion.autoreverses=YES;
        motion.repeatCount=HUGE_VALF;
        motion.beginTime=[tile.layer convertTime:CACurrentMediaTime() fromLayer:nil]-.57*(index%5);
        motion.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [tile.layer addAnimation:motion forKey:@"unity.float"];
    });
}

- (UIView *)utTile:(CLDRowView *)row index:(NSUInteger)i {
    CLDTheme *theme=CLDTheme.shared;
    BOOL mono=theme.design==CLDDesignNothing;
    static uint32_t seed;
    static dispatch_once_t once;
    dispatch_once(&once,^{seed=arc4random();});
    NSUInteger variant=(seed ^ self.page.hash ^ self.subpage.hash ^ ((i/2)*2654435761u))%3;
    BOOL light=theme.design==CLDDesignExpressive ? (row.onToggle?row.isOn:(i%4==0)) : NO;
    UIColor *fg=light?theme.accentPillFg:theme.textPrimary;
    UIControl *tile=[UIControl new];
    tile.layer.cornerCurve=kCACornerCurveContinuous;
    tile.layer.cornerRadius=UTCornerRadius(mono?13:24);
    tile.clipsToBounds=YES;
    tile.backgroundColor=light?theme.accentPillBg:theme.surface;
    tile.layer.borderWidth=mono?1:.5;
    tile.layer.borderColor=[theme.accentBright colorWithAlphaComponent:.24].CGColor;
    UIView *wash=[UIView new];
    wash.backgroundColor=[theme.accentBright colorWithAlphaComponent:mono?.035:(i%3==0?.18:.06)];
    wash.userInteractionEnabled=NO;
    UIImageView *art=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:row.symbolName?:@"square.grid.2x2"]];
    art.contentMode=UIViewContentModeScaleAspectFit;
    art.tintColor=[fg colorWithAlphaComponent:mono?.23:.32];
    art.transform=CGAffineTransformMakeRotation(mono?0:-.23);
    UILabel *title=[UILabel new], *sub=[UILabel new];
    title.text=row.titleText; sub.text=row.subtitleText;
    if(self.subpage && row.onToggle)sub.text=row.isOn?CLDL(@"Включено"):CLDL(@"Выключено");
    else if(self.subpage && row.value.length)sub.text=row.value;
    title.numberOfLines=0; sub.numberOfLines=0;
    title.lineBreakMode=NSLineBreakByWordWrapping;
    title.font=[theme displayFontOfSize:16 weight:UIFontWeightBold];
    sub.font=[theme bodyFontOfSize:12 weight:UIFontWeightMedium];
    title.textColor=fg; sub.textColor=[fg colorWithAlphaComponent:.8];
    UIStackView *labels=[[UIStackView alloc]initWithArrangedSubviews:@[title,sub]];
    labels.axis=UILayoutConstraintAxisVertical;labels.spacing=3;labels.userInteractionEnabled=NO;
    UIButton *info=[UIButton buttonWithType:UIButtonTypeSystem];
    [info setImage:UTSwitchArt(mono,YES,YES,NO,21) forState:UIControlStateNormal];
    info.tintColor=theme.accentBright;
    if(light){info.backgroundColor=theme.bg;info.layer.cornerRadius=22;}
    info.accessibilityLabel=[@"Подробнее · " stringByAppendingString:row.titleText?:@""];
    for(UIView *v in @[wash,art,labels,info]){v.translatesAutoresizingMaskIntoConstraints=NO;[tile addSubview:v];}
    [NSLayoutConstraint activateConstraints:@[
        [wash.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],[wash.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],
        [wash.topAnchor constraintEqualToAnchor:tile.topAnchor],[wash.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],
        [tile.heightAnchor constraintGreaterThanOrEqualToConstant:112],
        [art.widthAnchor constraintEqualToConstant:i==0?102:68],[art.heightAnchor constraintEqualToAnchor:art.widthAnchor],
        [art.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:7],[art.topAnchor constraintEqualToAnchor:tile.topAnchor constant:-7],
        [info.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],[info.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [info.widthAnchor constraintEqualToConstant:44],[info.heightAnchor constraintEqualToConstant:44],
        [labels.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:13],[labels.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12],
        [labels.topAnchor constraintGreaterThanOrEqualToAnchor:tile.topAnchor constant:44],
        [labels.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-13]]];
    __weak typeof(self) weak=self;
    BOOL quick=!self.page && row.onToggle!=nil;
    BOOL hasSwitch=row.onToggle!=nil && (quick || self.subpage);
    BOOL options=row.disclosure || row.below!=nil || row.onTap!=nil;
    BOOL settings=(hasSwitch && options) || (!hasSwitch && self.subpage);
    tile.accessibilityLabel=row.titleText;
    void (^open)(UIAction *)=^(UIAction *a){
        CLDSettingsViewController *owner=weak;if(!owner || owner->_utEditing)return;
        if(quick){[weak openFunctionPage:[@"fn:" stringByAppendingString:row.titleText]];return;}
        if(weak.subpage){
            void (^pick)(void)=objc_getAssociatedObject(row,&utDirectPicker);
            if(pick && !row.onToggle && !row.disclosure){pick();return;}
            CLDSettingsViewController *page=[CLDSettingsViewController new];
            page.page=weak.page;page.subpage=weak.subpage;page.utFunction=row.titleText;
            page.contextAweme=weak.contextAweme;page.uiSnapshot=weak.uiSnapshot;
            page.utFunctionKey=objc_getAssociatedObject(row,&utQuickKey);
            [weak utPresentFunction:page];
        } else if(weak.page) [weak openSub:row.titleText source:a.sender]; else if(row.onTap)row.onTap();
    };
    if(!hasSwitch || options)[tile addAction:[UIAction actionWithHandler:open] forControlEvents:UIControlEventTouchUpInside];
    if(settings){
        info.accessibilityLabel=[@"Настройки · " stringByAppendingString:row.titleText?:@""];
        [info setImage:mono?UTNothingGlyph(UTGlyphSettings):[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
        [info addAction:[UIAction actionWithHandler:open] forControlEvents:UIControlEventTouchUpInside];
    }else if(!hasSwitch)[info addAction:[UIAction actionWithHandler:^(UIAction *a){[weak showDetailOf:row];}] forControlEvents:UIControlEventTouchUpInside];
    if(hasSwitch){
        sub.text=row.subtitleText;
        sub.numberOfLines=2;sub.lineBreakMode=NSLineBreakByTruncatingTail;
    }
    if(theme.design==CLDDesignExpressive || hasSwitch || mono){
        tile.layer.cornerRadius=mono?16:23;
        tile.backgroundColor=mono?theme.surface:UTPanelTone(quick?(row.isOn?.65:.19):row.onToggle?(row.isOn?.58:.19):(i%3==0?.54:.34));
        title.textColor=mono?theme.textPrimary:UTPanelInk(tile.backgroundColor);
        sub.textColor=[title.textColor colorWithAlphaComponent:.87];
        info.backgroundColor=UIColor.clearColor;
        info.tintColor=[title.textColor colorWithAlphaComponent:.72];
        if(hasSwitch){
            CLDSealToggle *toggle=[CLDSealToggle new];
            toggle.translatesAutoresizingMaskIntoConstraints=NO;
            toggle.on=row.isOn;
            toggle.isAccessibilityElement=YES;toggle.accessibilityLabel=row.titleText;
            toggle.accessibilityValue=toggle.on?CLDL(@"Включено"):CLDL(@"Выключено");
            [tile addSubview:toggle];
            [NSLayoutConstraint activateConstraints:@[
                [toggle.topAnchor constraintEqualToAnchor:tile.topAnchor constant:9],
                [toggle.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12],
                [toggle.widthAnchor constraintEqualToConstant:52],[toggle.heightAnchor constraintEqualToConstant:36],
                [labels.topAnchor constraintGreaterThanOrEqualToAnchor:toggle.bottomAnchor constant:7]]];
            tile.isAccessibilityElement=NO;
            __weak UIControl *weakTile=tile;
            __weak CLDSealToggle *weakToggle=toggle;
            void (^apply)(UIAction *)=^(UIAction *action){
                CLDSettingsViewController *owner=weak;if(!owner || owner->_utEditing)return;
                BOOL on=action.sender==weakToggle?weakToggle.on:!weakToggle.on;
                row.on=on;
                row.onToggle(on);
                [weakToggle setOn:on animated:UTFeel()!=2];
                UIColor *back=mono?theme.surface:UTPanelTone(on?.65:.19);
                weakToggle.accessibilityValue=on?CLDL(@"Включено"):CLDL(@"Выключено");
                [UIView animateWithDuration:UTTime(.2) animations:^{
                    weakTile.backgroundColor=back;
                    if(mono){
                        art.backgroundColor=on?theme.textPrimary:theme.surface2;
                        art.tintColor=on?theme.surface:theme.textPrimary;
                        return;
                    }
                    title.textColor=UTPanelInk(back);
                    sub.textColor=[title.textColor colorWithAlphaComponent:.87];
                    art.tintColor=[title.textColor colorWithAlphaComponent:.14];
                    info.tintColor=title.textColor;
                    info.backgroundColor=[title.textColor colorWithAlphaComponent:.12];
                }];
            };
            [toggle addAction:[UIAction actionWithHandler:apply] forControlEvents:UIControlEventValueChanged];
            if(!options)[tile addAction:[UIAction actionWithHandler:apply] forControlEvents:UIControlEventTouchUpInside];
        }
        [tile addAction:[UIAction actionWithHandler:^(UIAction *action){
            UIControl *sender=action.sender;
            if(UTFeel()==2)return;
            [UIView animateWithDuration:.12 animations:^{sender.transform=CGAffineTransformMakeScale(.964,.964);}];
        }] forControlEvents:UIControlEventTouchDown];
        [tile addAction:[UIAction actionWithHandler:^(UIAction *action){
            UIControl *sender=action.sender;
            [UIView animateWithDuration:UTTime(.32) delay:0 usingSpringWithDamping:.78 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{sender.transform=CGAffineTransformIdentity;} completion:nil];
        }] forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
        tile.layer.borderWidth=0;
        wash.backgroundColor=UIColor.clearColor;
        title.font=[theme displayFontOfSize:quick?15:17 weight:UIFontWeightBold];
        sub.font=[theme bodyFontOfSize:12 weight:UIFontWeightRegular];
        if(mono){
            tile.layer.cornerRadius=quick?26:19;
            title.font=[UIFont systemFontOfSize:quick?15:16 weight:UIFontWeightSemibold];
            sub.textColor=theme.textMuted;
            art.transform=CGAffineTransformIdentity;
            art.userInteractionEnabled=NO;
            art.contentMode=UIViewContentModeCenter;
            art.image=UTNothingTileGlyph(row.symbolName) ?: art.image;
            art.preferredSymbolConfiguration=[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
            art.backgroundColor=hasSwitch && row.isOn?theme.textPrimary:theme.surface2;
            art.tintColor=hasSwitch && row.isOn?theme.surface:theme.textPrimary;
            art.layer.cornerRadius=18;art.clipsToBounds=YES;
            for(NSLayoutConstraint *constraint in [tile.constraints arrayByAddingObjectsFromArray:art.constraints]){
                if(constraint.firstItem!=art)continue;
                if(constraint.firstAttribute==NSLayoutAttributeWidth)constraint.constant=36;
                if(constraint.firstAttribute==NSLayoutAttributeTrailing)constraint.active=NO;
                if(constraint.firstAttribute==NSLayoutAttributeTop)constraint.constant=10;
            }
            if(hasSwitch && !options && !(_utEditing && !self.page))[art.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:12].active=YES;
            else if(hasSwitch)art.hidden=YES;
            else [art.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12].active=YES;
            [labels.topAnchor constraintGreaterThanOrEqualToAnchor:tile.topAnchor constant:55].active=YES;
        }else{
        art.tintColor=[title.textColor colorWithAlphaComponent:.14];
        art.transform=CGAffineTransformMakeRotation(-.29);
        for(NSLayoutConstraint *constraint in [tile.constraints arrayByAddingObjectsFromArray:art.constraints]){
            if(constraint.firstItem!=art)continue;
            if(constraint.firstAttribute==NSLayoutAttributeWidth)constraint.constant=108;
            if(constraint.firstAttribute==NSLayoutAttributeTrailing)constraint.constant=19;
            if(constraint.firstAttribute==NSLayoutAttributeTop)constraint.active=NO;
        }
        [art.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:14].active=YES;
        }
    }
    info.hidden=hasSwitch && !options;
    if(settings){
        info.backgroundColor=[title.textColor colorWithAlphaComponent:.12];
        info.tintColor=title.textColor;info.layer.cornerRadius=22;
        info.transform=CGAffineTransformMakeTranslation(7,6);
        for(NSLayoutConstraint *constraint in tile.constraints)
            if(constraint.firstItem==labels && constraint.firstAttribute==NSLayoutAttributeTop && constraint.secondItem==tile)constraint.constant=55;
    }
    if(_utEditing && !self.page){
        if(hasSwitch || !mono)art.hidden=YES;
        [self utEditPanel:tile index:i quick:quick];
    }
    else [self utFloat:tile index:i];
    return tile;
}
- (UIView *)utNavigation:(NSArray<CLDRowView *> *)rows {
    UIStackView *grid=[UIStackView new];grid.axis=UILayoutConstraintAxisVertical;grid.spacing=9;
    NSUInteger i=0;
    while(i<rows.count){
        NSUInteger left=rows.count-i;
        if(left==1){[grid addArrangedSubview:[self utTile:rows[i] index:i]];break;}
        UIStackView *pair=[UIStackView new];pair.spacing=9;pair.distribution=UIStackViewDistributionFillEqually;
        [pair addArrangedSubview:[self utTile:rows[i] index:i]];i++;
        if(i==1 && left>=3){
            UIStackView *right=[UIStackView new];right.axis=UILayoutConstraintAxisVertical;right.spacing=9;
            for(int n=0;n<2;n++,i++)[right addArrangedSubview:[self utTile:rows[i] index:i]];
            [pair addArrangedSubview:right];
        } else {[pair addArrangedSubview:[self utTile:rows[i] index:i]];i++;}
        [grid addArrangedSubview:pair];
    }
    return grid;
}


- (CLDRowView *)utLoaderSample {
    UIView *box=[[UIView alloc]initWithFrame:CGRectMake(0,0,280,78)];
    CLDMorphLoader *sample=[[CLDMorphLoader alloc]initWithFrame:CGRectMake(109,8,62,62)];
    sample.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin;
    [box addSubview:sample];[sample startAnimating];
    return [self previewRow:box height:78];
}
- (void)utDashboardCover:(UIView *)cover status:(UILabel *)status {
    CLDTheme *theme=CLDTheme.shared;
    cover.backgroundColor=UIColor.clearColor;
    UIView *banner=[UIView new];
    banner.layer.cornerRadius=30;
    banner.layer.cornerCurve=kCACornerCurveContinuous;
    banner.backgroundColor=UTPanelTone(.68);
    banner.clipsToBounds=YES;
    [cover insertSubview:banner atIndex:0];
    UIColor *ink=UTPanelInk(banner.backgroundColor);
    for(int i=0;i<2;i++){
        UIView *motif=[UIView new];
        motif.frame=CGRectMake(i?cover.bounds.size.width-97:-39,i?-54:29,145,145);
        motif.autoresizingMask=i?UIViewAutoresizingFlexibleLeftMargin:UIViewAutoresizingFlexibleRightMargin;
        CAShapeLayer *shape=[CAShapeLayer layer];
        shape.path=[CLDShapes sparkPathInRect:motif.bounds lobes:i?9:6 amplitude:.15].CGPath;
        shape.fillColor=[ink colorWithAlphaComponent:.075].CGColor;
        [motif.layer addSublayer:shape];
        [banner addSubview:motif];
    }
    UILabel *title=[UILabel new];
    title.text=@"UnityTok";title.textColor=ink;
    title.font=[theme displayFontOfSize:32 weight:UIFontWeightHeavy];
    UIImageView *logo=[[UIImageView alloc]initWithImage:UTCoverMark(ink)];
    logo.contentMode=UIViewContentModeScaleAspectFit;
    UIStackView *brand=[[UIStackView alloc]initWithArrangedSubviews:@[logo,title]];
    brand.spacing=5;brand.alignment=UIStackViewAlignmentCenter;
    UILabel *version=[UILabel new];version.textColor=ink;
    version.font=[theme bodyFontOfSize:13 weight:UIFontWeightSemibold];
    version.text=[NSString stringWithFormat:@"%@  ·  TikTok %@",CLDVersionString(),CLD_TIKTOK_VERSION];
    version.adjustsFontSizeToFitWidth=YES;version.minimumScaleFactor=.72;
    status.textColor=[ink colorWithAlphaComponent:.83];
    status.textAlignment=NSTextAlignmentCenter;
    status.font=[theme bodyFontOfSize:11 weight:UIFontWeightMedium];
    for(UIView *v in @[brand,version]){v.translatesAutoresizingMaskIntoConstraints=NO;[cover addSubview:v];}
    [version.widthAnchor constraintLessThanOrEqualToAnchor:cover.widthAnchor constant:-22].active=YES;
    banner.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [banner.leadingAnchor constraintEqualToAnchor:cover.leadingAnchor],[banner.trailingAnchor constraintEqualToAnchor:cover.trailingAnchor],
        [banner.topAnchor constraintEqualToAnchor:cover.topAnchor],[banner.bottomAnchor constraintEqualToAnchor:cover.bottomAnchor],
        [logo.widthAnchor constraintEqualToConstant:42],[logo.heightAnchor constraintEqualToConstant:42],
        [brand.centerXAnchor constraintEqualToAnchor:cover.centerXAnchor],[brand.topAnchor constraintEqualToAnchor:cover.topAnchor constant:12],
        [version.centerXAnchor constraintEqualToAnchor:cover.centerXAnchor],[version.topAnchor constraintEqualToAnchor:brand.bottomAnchor constant:4]]];
}
- (void)utDashboardSwitches {
    _utPanels=[NSHashTable weakObjectsHashTable];
    if(_utEditing){
        UIButton *choose=[UIButton buttonWithType:UIButtonTypeSystem];
        choose.backgroundColor=CLDTheme.shared.accentPillBg;
        choose.tintColor=CLDTheme.shared.accentPillFg;
        [choose setTitle:@"  Выбрать быстрые функции" forState:UIControlStateNormal];
        [choose setImage:[UIImage systemImageNamed:@"plus.circle.fill"] forState:UIControlStateNormal];
        [choose addTarget:self action:@selector(utChooseQuick) forControlEvents:UIControlEventTouchUpInside];
        [choose.heightAnchor constraintEqualToConstant:48].active=YES;choose.layer.cornerRadius=24;
        [self.stack addArrangedSubview:choose];
    }
    NSArray *keys=UTOrderedKeys(_utQuickCatalog);
    for(NSUInteger i=0;i<keys.count;i+=2){
        UIStackView *pair=[UIStackView new];
        pair.spacing=9;pair.distribution=UIStackViewDistributionFillEqually;
        for(NSUInteger j=i;j<MIN(i+2,keys.count);j++)
            [pair addArrangedSubview:[self utTile:_utQuickCatalog[keys[j]] index:j]];
        [self.stack addArrangedSubview:pair];
    }
}
- (void)addTiles {
    BOOL ping=[CLDSettings.shared boolForKey:@"ut.ping"];
    {
        UIView *cover=[UIView new];
        CLDTheme *theme=CLDTheme.shared;
        UIColor *ink=theme.accentBright;
        BOOL expressive=theme.design==CLDDesignExpressive;
        BOOL dots=theme.design==CLDDesignNothing;
        cover.backgroundColor=dots?theme.surface:[ink colorWithAlphaComponent:theme.winter?.18:expressive?.31:.24];
        cover.layer.cornerRadius=theme.cardRadius;
        BOOL preview=[CLDVersionString() localizedCaseInsensitiveContainsString:@"pre-release"];
        BOOL beta=preview || [CLDVersionString() localizedCaseInsensitiveContainsString:@"beta"];
        cover.layer.cornerCurve=kCACornerCurveContinuous;cover.clipsToBounds=YES;
        [cover.heightAnchor constraintEqualToConstant:119].active=YES;
        [self.stack addArrangedSubview:cover];
        UILabel *hero=[UILabel new];hero.text=@"Проверка…";
        hero.font=[theme bodyFontOfSize:12 weight:UIFontWeightMedium];hero.textColor=theme.textMuted;
        BOOL compactStatus=dots && ping && UIScreen.mainScreen.bounds.size.width<400;
        hero.numberOfLines=compactStatus?2:1;
        hero.adjustsFontSizeToFitWidth=!compactStatus;hero.minimumScaleFactor=.66;
        hero.translatesAutoresizingMaskIntoConstraints=NO;[cover addSubview:hero];
        [NSLayoutConstraint activateConstraints:@[[hero.leadingAnchor constraintEqualToAnchor:cover.leadingAnchor constant:16],[hero.trailingAnchor constraintEqualToAnchor:cover.trailingAnchor constant:dots?-104:expressive?-16:-80],[hero.bottomAnchor constraintEqualToAnchor:cover.bottomAnchor constant:compactStatus?-8:-15]]];
        if(expressive){
            [self utDashboardCover:cover status:hero];
        }else{
            UILabel *title=[UILabel new],*version=[UILabel new];
            title.text=@"UnityTok";title.font=[theme displayFontOfSize:30 weight:UIFontWeightBold];title.textColor=theme.textPrimary;
            version.text=[NSString stringWithFormat:@"%@  ·  TikTok %@",CLDVersionString(),CLD_TIKTOK_VERSION];
            version.font=dots?[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium]:[theme bodyFontOfSize:13 weight:UIFontWeightSemibold];
            version.textColor=theme.textPrimary;
            UIView *widget=dots?[UTNothingClock new]:[[UIImageView alloc]initWithImage:UTCoverMark(ink)];
            widget.backgroundColor=UIColor.clearColor;
            widget.contentMode=dots?UIViewContentModeRedraw:UIViewContentModeScaleAspectFit;
            widget.translatesAutoresizingMaskIntoConstraints=NO;
            [cover addSubview:widget];
            for(UILabel *l in @[title,version]){
                l.translatesAutoresizingMaskIntoConstraints=NO;
                l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.62;
                [cover addSubview:l];
                [l.leadingAnchor constraintEqualToAnchor:cover.leadingAnchor constant:16].active=YES;
                [l.trailingAnchor constraintEqualToAnchor:widget.leadingAnchor constant:-6].active=YES;
            }
            [NSLayoutConstraint activateConstraints:@[
                [title.topAnchor constraintEqualToAnchor:cover.topAnchor constant:13],
                [version.topAnchor constraintEqualToAnchor:cover.topAnchor constant:57],
                [widget.widthAnchor constraintEqualToConstant:dots?84:60],
                [widget.heightAnchor constraintEqualToAnchor:widget.widthAnchor],
                [widget.trailingAnchor constraintEqualToAnchor:cover.trailingAnchor constant:-14],
                [widget.centerYAnchor constraintEqualToAnchor:cover.centerYAnchor]]];
        }
        __weak UILabel *weakHero=hero;
        __block NSString *status=preview?@"Используется пререлиз":beta?@"Используется бета-версия":@"Проверка…";
        __block NSString *delay=ping?@"  ·  TikTok …":@"";
        void (^render)(void)=^{
            NSString *suffix=compactStatus?[delay stringByReplacingOccurrencesOfString:@"  ·  " withString:@"\n"]:delay;
            weakHero.text=[status stringByAppendingString:suffix];
        };
        render();
        if(!beta){
            NSURLRequest *request=[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://unitystore-118.nity-ok.workers.dev/latest"] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:6];
            [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *res,NSError *error){
                id info=!error && data.length && data.length<8192?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
                id build=[info isKindOfClass:NSDictionary.class]?info[@"build"]:nil;
                dispatch_async(dispatch_get_main_queue(),^{
                    status=[build isKindOfClass:NSNumber.class]?([build integerValue]>CLD_BUILD?@"Доступно обновление":@"Стабильных обновлений нет"):@"Нет данных";
                    render();
                });
            }] resume];
        }
        if(ping){
            static CFTimeInterval measuredAt;
            static NSString *cached;
            if(cached && CACurrentMediaTime()-measuredAt<30){delay=cached;render();}
            else{
                NSMutableURLRequest *probe=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://www.tiktok.com/robots.txt"] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:5];
                probe.HTTPMethod=@"HEAD";probe.HTTPShouldHandleCookies=NO;
                CFTimeInterval start=CACurrentMediaTime();
                [[NSURLSession.sharedSession dataTaskWithRequest:probe completionHandler:^(NSData *data,NSURLResponse *res,NSError *error){
                    double ms=(CACurrentMediaTime()-start)*1000;
                    NSInteger code=[res isKindOfClass:NSHTTPURLResponse.class]?[(NSHTTPURLResponse *)res statusCode]:0;
                    BOOL ok=!error && code>=200 && code<400 && [res.URL.host.lowercaseString isEqual:@"www.tiktok.com"];
                    dispatch_async(dispatch_get_main_queue(),^{
                        delay=ok?[NSString stringWithFormat:@"  ·  TikTok %.0f мс",ms]:@"  ·  TikTok —";
                        cached=delay;measuredAt=CACurrentMediaTime();render();
                    });
                }] resume];
            }
        }
    }
    [self utDashboardSwitches];
    NSArray *defaults=@[@"Лента и видео",@"Чаты",@"Приватность",@"Огонёк",@"Оформление",@"Профиль",@"Развлечения",@"Что нового",@"Настройки мода",@"Разделы"];
    NSMutableDictionary *ids=[NSMutableDictionary dictionary];
    for(NSString *key in defaults)ids[CLDL(key)]=key;
    _utSectionIDs=ids;
    id saved=[CLDSettings.shared objectForKey:@"ut.section.order"];
    NSMutableOrderedSet *ordered=[NSMutableOrderedSet orderedSet];
    for(NSString *key in [saved isKindOfClass:NSArray.class]?saved:@[]){
        if(![key isKindOfClass:NSString.class])continue;
        NSString *title=[defaults containsObject:key]?CLDL(key):key;
        if([_tiles containsObject:title])[ordered addObject:title];
    }
    for(NSString *key in defaults)if([_tiles containsObject:CLDL(key)])[ordered addObject:CLDL(key)];
    [ordered addObjectsFromArray:_tiles];_tiles=[ordered.array mutableCopy];
    [self.stack addArrangedSubview:[self sectionLabel:CLDL(@"Разделы")]];
    NSMutableArray *rows=[NSMutableArray array];
    __weak typeof(self) ws=self;
    for(NSString *section in _tiles){
        NSArray *style=[self tileStyleFor:section];
        CLDRowView *row=[[CLDRowView alloc] initWithSymbol:style.firstObject title:[self tileNameFor:section] subtitle:style.lastObject trailing:CLDTrailingChevron];
        __weak CLDRowView *anchor=row;
        row.onTap=^{[ws openSection:section from:anchor];};
        [rows addObject:row];
    }
    [self.stack addArrangedSubview:[self utNavigation:rows]];
}

// Long press on any free place of the menu (not a row, not a field): the tiles start editing.
- (void)addMenuLongPress {
    if (_menuPressAdded) return;
    _menuPressAdded = YES;
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(menuLongPressed:)];
    g.minimumPressDuration = 0.5;
    g.delegate = self;
    [self.view addGestureRecognizer:g];
}
- (void)utSwipeBack:(UISwipeGestureRecognizer *)gesture {
    if(gesture.state!=UIGestureRecognizerStateEnded || self.presentedViewController ||
       self.navigationController.transitionCoordinator || self.navigationController.topViewController!=self)return;
    if(self.utSheetOwner || self.utFunction || self.navigationController.viewControllers.count>1)[self donePage];else [self cldClose];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if([g isKindOfClass:UISwipeGestureRecognizer.class] && g.view==self.view){
        if(self.navigationController.interactivePopGestureRecognizer.enabled &&
           self.navigationController.viewControllers.count>1 && [touch locationInView:self.view].x<22)return NO;
        for(UIView *v=touch.view;v && v!=self.view;v=v.superview){
            if([v isKindOfClass:UIControl.class] || [v isKindOfClass:UITextView.class])return NO;
            if([v isKindOfClass:UIScrollView.class] && v!=self.scroll)return NO;
        }
        return YES;
    }
    if (![g isKindOfClass:UILongPressGestureRecognizer.class] || g.view != self.view) return YES;
    if (self.page || !_grid) return NO;
    for (UIView *v = touch.view; v && v != self.view; v = v.superview)
        if ([v isKindOfClass:CLDRowView.class] || [v isKindOfClass:UITextField.class] || v == _grid) return NO;
    return YES;
}
- (void)menuLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) [_grid setEditing:YES animated:YES];
}
- (void)gridEditing:(BOOL)on {
    _utDone.hidden=!on;_utBell.hidden=on;
    [_utDone.superview viewWithTag:117200].hidden=on;
    if(on)[self.scroll setContentOffset:CGPointZero animated:YES];
    self.search.enabled = !on;
}
- (void)endGridEditing {
    _utEditing=NO;[self gridEditing:NO];[self rebuild];
}

- (void)chooseAccentRow:(NSInteger)row {
    __weak typeof(self) ws = self; (void)ws;
    if (row < 0 || row >= (NSInteger)(sizeof kAccentOrder / sizeof kAccentOrder[0])) return;
    CLDAccent i = kAccentOrder[row];
    if (i == CLDAccentCustom) { [self pickColorForKey:@"accent.custom" title:CLDL(@"Свой акцент")]; return; }
    if (CLDSettings.shared.accent == i && ![CLDSettings.shared boolForKey:@"feature.mood"]) return;
    // 0.89 (owner: «ставлю фиолетовый, а ставится янтарный»): «Режим настроения» ведёт акцент —
    // пока он включён, выбранный акцент сразу перекрашивается. Ручной выбор акцента его выключает.
    if ([CLDSettings.shared boolForKey:@"feature.mood"]) {
        [CLDSettings.shared setBool:NO forKey:@"feature.mood"];
        CLDThemeSetLiveAccent(nil);
    }
    CLDSettings.shared.accent = (CLDAccent)i;
    [self utSuggestRestart];
    [self rebuild]; [self applyChrome];
}

// 2.1.26: a preview tile at the top of a group (the reference's live pictures of a setting).
- (CLDRowView *)previewRow:(UIView *)content height:(CGFloat)h {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:nil title:nil subtitle:nil trailing:CLDTrailingNone];
    content.frame = CGRectMake(0, 0, 300, h);
    content.userInteractionEnabled = NO;
    r.below = content;
    return r;
}
// The font as it will look: the name large and a line of words, in the family chosen.
- (CLDRowView *)fontPreviewRow {
    CLDTheme *t = CLDTheme.shared;
    NSArray *designs = @[UIFontDescriptorSystemDesignDefault, UIFontDescriptorSystemDesignRounded, UIFontDescriptorSystemDesignSerif, UIFontDescriptorSystemDesignMonospaced];
    NSInteger fam = [CLDSettings.shared integerForKey:@"font.family"];
    CGFloat ratio=[self fontScalePct]/100.;
    UIFont *custom=nil;
    if(fam==4 && self.subpage && self.customFontName.length){
        NSURL *url=[[self fontsDir] URLByAppendingPathComponent:self.customFontName.lastPathComponent];
        CFArrayRef descriptors=CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
        if(descriptors && CFArrayGetCount(descriptors))custom=(__bridge_transfer UIFont *)CTFontCreateWithFontDescriptor((CTFontDescriptorRef)CFArrayGetValueAtIndex(descriptors,0),16,NULL);
        if(descriptors)CFRelease(descriptors);
    }
    UIFont *(^face)(CGFloat, UIFontWeight) = ^UIFont *(CGFloat sz, UIFontWeight w) {
        sz*=ratio;
        if(custom)return [custom fontWithSize:sz];
        UIFontDescriptor *d = [[UIFont systemFontOfSize:sz weight:w].fontDescriptor fontDescriptorWithDesign:fam >= 0 && fam < (NSInteger)designs.count ? designs[fam] : UIFontDescriptorSystemDesignDefault];
        return d ? [UIFont fontWithDescriptor:d size:sz] : [UIFont systemFontOfSize:sz weight:w];
    };
    UIView *box = [UIView new];
    UILabel *big = [UILabel new];
    big.text = @"UnityTok";
    big.font = face(30, UIFontWeightBold);
    big.textColor = t.textPrimary;
    big.frame = CGRectMake(4, 4, 280, ceil(38*ratio));
    big.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UILabel *line = [UILabel new];
    line.text = CLDL(@"Съешь же ещё этих мягких французских булок");
    line.font = face(15, UIFontWeightRegular);
    line.textColor = t.textMuted;
    line.numberOfLines = 2;
    line.frame = CGRectMake(4, CGRectGetMaxY(big.frame)+4, 280, ceil(44*ratio));
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [box addSubview:big];
    [box addSubview:line];
    return [self previewRow:box height:CGRectGetMaxY(line.frame)+4];
}
// 2.1.30: the owner's cat stands in for the pictures of the previews (an author on the phone, the avatar); one cat for
// each opening of the menu.
// The design system chosen (from its tiles or its list): the whole menu in it at once.
- (void)applyDesign:(NSInteger)index {
    if(index<0 || index>=3)return;
    CLDDesign design=(CLDDesign[]){CLDDesignExpressive,CLDDesignNothing,CLDDesignWinter}[index];
    if (design == CLDTheme.shared.design && CLDTheme.shared.winter == (index == 2)) return;
    if (index == 2) {
        [CLDSettings.shared setInteger:[CLDSettings.shared integerForKey:@"like.anim"] forKey:@"like.beforeWinter"];
        [CLDSettings.shared setInteger:2 forKey:@"like.anim"];
    } else if (CLDTheme.shared.winter && [CLDSettings.shared integerForKey:@"like.anim"] == 2) {
        [CLDSettings.shared setInteger:[CLDSettings.shared integerForKey:@"like.beforeWinter"] forKey:@"like.anim"];
    }
    [CLDSettings.shared setBool:index == 2 forKey:@"theme.winter"];
    [CLDSettings.shared setInteger:design forKey:@"design.style"];
    [NSNotificationCenter.defaultCenter postNotificationName:CLDDesignDidChangeNotification object:nil];
    [UIView transitionWithView:self.view duration:UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.3
                      options:UIViewAnimationOptionTransitionCrossDissolve
                   animations:^{ [self applyChrome]; [self rebuild]; } completion:nil];
    [self utSuggestRestart];
}
- (CLDRowView *)designTilesRow {
    NSMutableArray *pics = [NSMutableArray array];
    for (NSInteger i = 0; i < [self designNames].count; i++) { UIImage *p = [self designPreview:i]; [pics addObject:p ?: [UIImage new]]; }
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:pics labels:[self designNames] chosen:(CLDTheme.shared.winter ? 2 : CLDTheme.shared.design == CLDDesignNothing ? 1 : 0) tile:CGSizeMake(104, 132)];
    __weak typeof(self) ws = self;
    tiles.onPick = ^(NSInteger i) { dispatch_async(dispatch_get_main_queue(), ^{ [ws applyDesign:i]; }); };
    tiles.frame = CGRectMake(0, 0, 300, 132);
    return [self tilesRow:@"square.stack.3d.up" title:CLDL(@"Дизайн-система") choice:tiles];
}
// 2.1.31 (owner: «если нужна картинка-аватарка для предпросмотра, то возьми мою»): the owner's picture, not a cat.
- (UIImage *)menuCat {
    static UIImage *img;
    if (!img) img = [UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)cld_preview_avatar_jpg length:sizeof cld_preview_avatar_jpg freeWhenDone:NO]];
    return img;
}
// 2.1.30 (the reference's phone): the feed as the switches below make it look; it follows them while the menu is open.
// 2.1.30 (the reference's frames card): the avatar large, in its shape and frame.
- (CLDRowView *)avatarPreviewRow {
    CLDAvatarArt *a = [CLDAvatarArt art];
    a.picture = [UIImage systemImageNamed:@"person.crop.circle.fill"];
    return [self previewRow:a height:150];
}
// 2.1.30 (the reference's cat card): a cat as wide as the list, r28; a tap opens all the cats.
- (CLDRowView *)catPreviewRow {
    UIImageView *iv = [[UIImageView alloc] initWithImage:[self menuCat]];
    iv.contentMode = UIViewContentModeScaleAspectFill;
    iv.clipsToBounds = YES;
    iv.layer.cornerRadius = 28;
    iv.layer.cornerCurve = kCACornerCurveContinuous;
    CLDRowView *r = [self previewRow:iv height:190];
    r.accessibilityLabel = CLDL(@"Коты и кошки подписчиков ✅");
    __weak typeof(self) ws = self;
    r.onTap = ^{ [ws showCat]; };
    return r;
}
// The accent on things it colours: a filled button, a tonal chip, a liked heart.
- (CLDRowView *)accentPreviewRow {
    CLDTheme *t = CLDTheme.shared;
    UIColor *acc = t.accentBright;
    UIView *box = [UIView new];
    UILabel *btn = [UILabel new];
    btn.text = CLDL(@"Подписаться");
    btn.font = [t bodyFontOfSize:14 weight:UIFontWeightSemibold];
    btn.textAlignment = NSTextAlignmentCenter;
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [acc getRed:&r green:&g blue:&b alpha:&a];
    btn.textColor = (r * 299 + g * 587 + b * 114) / 1000 > 0.59 ? [UIColor colorWithRed:0.11 green:0.17 blue:0.14 alpha:1] : UIColor.whiteColor;
    btn.backgroundColor = acc;
    btn.layer.cornerRadius = 18;
    btn.layer.masksToBounds = YES;
    btn.frame = CGRectMake(0, 10, 132, 36);
    UILabel *chip = [UILabel new];
    chip.text = CLDL(@"Для вас");
    chip.font = [t bodyFontOfSize:13 weight:UIFontWeightMedium];
    chip.textAlignment = NSTextAlignmentCenter;
    chip.textColor = t.textPrimary;
    chip.backgroundColor = [acc colorWithAlphaComponent:0.24];
    chip.layer.cornerRadius = 8;
    chip.layer.masksToBounds = YES;
    chip.frame = CGRectMake(144, 14, 76, 28);
    UIImageView *heart = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill" withConfiguration:
                          [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightRegular]]];
    heart.tintColor = acc;
    heart.contentMode = UIViewContentModeCenter;
    heart.frame = CGRectMake(232, 8, 40, 40);
    for (UIView *v in @[btn, chip, heart]) [box addSubview:v];
    return [self previewRow:box height:56];
}

// 2.1.26 (owner: «превью и выборы как у эталона»): a row whose choices are tiles under its name, chosen with one tap.
- (CLDRowView *)tilesRow:(NSString *)symbol title:(NSString *)title choice:(CLDTileChoice *)c {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingNone];
    r.below = c;
    return r;
}
// 2.1.31 (owner: «кнопку выбора своего акцента замени на радужную, как кольцо со цветами»): the custom colour's swatch is a
// ring of every hue around its chosen colour (or around nothing, before one is chosen).
static UIImage *CLDSwatchImage(UIColor *c, BOOL rainbow) {
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(40, 40)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        if (!rainbow) { [c setFill]; UIRectFill(CGRectMake(0, 0, 40, 40)); return; }
        for (int k = 0; k < 48; k++) {   // the ring: hues all the way round
            UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(20, 20) radius:16.5
                                                           startAngle:k * M_PI / 24 - M_PI_2 endAngle:(k + 1.08) * M_PI / 24 - M_PI_2 clockwise:YES];
            arc.lineWidth = 7;
            CGFloat h = k / 48.0 * 6, x = 1 - fabs(fmod(h, 2) - 1), r = 0, g = 0, b = 0;
            switch ((int)h) { case 0: r = 1; g = x; break; case 1: r = x; g = 1; break; case 2: g = 1; b = x; break;
                              case 3: g = x; b = 1; break; case 4: r = x; b = 1; break; default: r = 1; b = x; break; }
            CGContextSetRGBStrokeColor(ctx.CGContext, r, g, b, 1);
            [arc stroke];
        }
        if (c) { [c setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.5, 10.5, 19, 19)] fill]; }
    }];
}
- (CLDRowView *)accentTilesRow {
    NSArray<UIColor *> *sw = [self accentSwatches];
    NSUInteger n = sizeof kAccentOrder / sizeof kAccentOrder[0];
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        BOOL custom = kAccentOrder[i] == CLDAccentCustom;
        UIColor *c = i < sw.count ? sw[i] : CLDTheme.shared.accentBright;
        [imgs addObject:CLDSwatchImage(custom && ![CLDSettings.shared objectForKey:@"accent.custom"] ? nil : c, custom)];
    }
    CLDTileChoice *dots = [[CLDTileChoice alloc] initWithImages:imgs labels:@[] chosen:CLDAccentRow(CLDSettings.shared.accent) tile:CGSizeMake(40, 40)];
    dots.dots = YES;
    __weak typeof(self) ws = self;
    dots.onPick = ^(NSInteger i) { dispatch_async(dispatch_get_main_queue(), ^{ [ws chooseAccentRow:i]; }); };
    return [self tilesRow:@"paintpalette" title:CLDL(@"Акцент") choice:dots];
}
- (CLDRowView *)iconTilesRow {
    __weak typeof(self) ws = self;
    if (!UIApplication.sharedApplication.supportsAlternateIcons)
        return [self valueRow:@"app.badge" title:CLDL(@"Иконка") value:[self appIconName] tap:^{ [ws pickAppIcon]; }];
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSString *ident in [self appIconIDs]) {
        UIImage *img = ident.length ? [UIImage imageNamed:[@"cld_icon_" stringByAppendingString:ident]] : [UIImage imageNamed:@"UTPrimary60"];
        [imgs addObject:[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(52, 52)] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 52, 52) cornerRadius:12] addClip];
            if (img) [img drawInRect:CGRectMake(0, 0, 52, 52)];
            else { [CLDTheme.shared.accentBright setFill]; UIRectFill(CGRectMake(0, 0, 52, 52)); }
        }]];
    }
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:imgs labels:[self appIconNames]
                                                          chosen:(NSInteger)[[self appIconIDs] indexOfObject:[self currentIconID]] tile:CGSizeMake(80, 96)];
    tiles.onPick = ^(NSInteger i) {
        NSString *ident = [ws appIconIDs][i];
        [UIApplication.sharedApplication setAlternateIconName:(ident.length ? ident : nil) completionHandler:^(NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (e) CLDLog(@"app icon: %@", e);
                else {
                    NSString *credit = [ws appIconCredit:ident];
                    if (credit) [CLDInfoCard showWithIcon:[UIImage imageNamed:[@"cld_icon_" stringByAppendingString:ident]] tint:nil
                                                    title:[ws appIconNames][(NSUInteger)i] body:credit details:@[]];
                }
            });
        }];
    };
    return [self tilesRow:@"app.badge" title:CLDL(@"Иконка") choice:tiles];
}
static UIFont *CLDBundledFont(NSString *name, CGFloat size) {
    NSString *path = [NSBundle.mainBundle pathForResource:name ofType:@"ttf"];
    if (!path) return nil;
    CFArrayRef ds = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)[NSURL fileURLWithPath:path]);
    UIFont *f = nil;
    if (ds && CFArrayGetCount(ds)) f = (__bridge_transfer UIFont *)CTFontCreateWithFontDescriptor((CTFontDescriptorRef)CFArrayGetValueAtIndex(ds, 0), size, NULL);
    if (ds) CFRelease(ds);
    return f;
}
static UIImage *CLDAaImage(UIFont *f) {
    return [[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(56, 40)] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        NSDictionary *a = @{NSFontAttributeName: f, NSForegroundColorAttributeName: UIColor.blackColor};
        CGSize sz = [@"Aa" sizeWithAttributes:a];
        [@"Aa" drawAtPoint:CGPointMake((56 - sz.width) / 2, (40 - sz.height) / 2) withAttributes:a];
    }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
- (CLDRowView *)fontTilesRow {
    NSArray *names = [self fontFamilyNames];
    NSArray *designs = @[UIFontDescriptorSystemDesignDefault, UIFontDescriptorSystemDesignRounded, UIFontDescriptorSystemDesignSerif, UIFontDescriptorSystemDesignMonospaced];
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIFontDescriptor *d = [[UIFont systemFontOfSize:26 weight:UIFontWeightSemibold].fontDescriptor fontDescriptorWithDesign:i < designs.count ? designs[i] : UIFontDescriptorSystemDesignDefault];
        UIFont *f = d ? [UIFont fontWithDescriptor:d size:26] : [UIFont systemFontOfSize:26];
        if (i >= designs.count) f = [UIFont italicSystemFontOfSize:26];   // «Свой»: its own file
        [imgs addObject:CLDAaImage(f)];
    }
    // 2.1.48 (owner: «в варианты выбора шрифта добавь шрифт, который я прикреплю»): «Minecraft» (the owner's file,
    // cld_minecraft.ttf in the app), one tap: installed as the own font.
    NSInteger mcAt = (NSInteger)names.count;
    names = [names arrayByAddingObject:@"Minecraft"];
    UIFont *mc = CLDBundledFont(@"cld_minecraft", 26);
    [imgs addObject:CLDAaImage(mc ?: [UIFont systemFontOfSize:26])];
    NSInteger fam = [CLDSettings.shared integerForKey:@"font.family"];
    if (fam == 4 && [[self customFontName] isEqualToString:@"Minecraft.ttf"]) fam = mcAt;
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:imgs labels:names chosen:fam tile:CGSizeMake(84, 84)];
    __weak typeof(self) ws = self;
    __weak CLDTileChoice *wt = tiles;
    tiles.onPick = ^(NSInteger i) {
        if (i == mcAt) { [ws useBundledFont:@"cld_minecraft" as:@"Minecraft.ttf"]; return; }
        [CLDSettings.shared setInteger:i forKey:@"font.family"];
        [CLDSettings.shared setBool:YES forKey:kFlagGlobalFont];
        [ws askFontRestartWhenFree:0];
        dispatch_async(dispatch_get_main_queue(),^{[ws rebuild];});
        (void)wt;
    };
    for (UIView *t in tiles.subviews) for (UIView *iv in t.subviews) if ([iv isKindOfClass:UIImageView.class]) ((UIImageView *)iv).tintColor = CLDTheme.shared.textPrimary;
    return [self tilesRow:@"character" title:CLDL(@"Семейство") choice:tiles];
}
- (CLDRowView *)shapeTilesRow {
    UIColor *c = CLDTheme.shared.accentBright;
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self avatarShapeNames].count; i++) [imgs addObject:[CLDShapes avatarPreviewForShape:(NSInteger)i side:44 color:c]];
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:imgs labels:[self avatarShapeNames] chosen:[CLDSettings.shared integerForKey:@"avatar.shape"] tile:CGSizeMake(84, 90)];
    __weak typeof(self) ws = self;
    tiles.onPick = ^(NSInteger i) {
        [CLDSettings.shared setInteger:i forKey:@"avatar.shape"];
        [CLDSettings.shared setBool:YES forKey:kFlagAvatarShape];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws rebuild]; });
    };
    return [self tilesRow:@"square.on.circle" title:CLDL(@"Форма") choice:tiles];
}

// 2.1.24: a choice made right in its row (Material 3 segmented buttons under the name).
- (CLDRowView *)unityTokPaletteRow {
    NSArray *names=UnityTokPaletteNames();
    NSUInteger selected=[CLDSettings.shared integerForKey:@"profile.gradientTone"];
    if(selected>=names.count)selected=0;
    CLDRowView *row=[[CLDRowView alloc] initWithSymbol:@"paintpalette" title:names[selected] subtitle:nil trailing:CLDTrailingNone];
    UIStackView *grid=[[UIStackView alloc] initWithFrame:CGRectMake(0,0,240,144)];
    grid.axis=UILayoutConstraintAxisVertical;
    grid.distribution=UIStackViewDistributionFillEqually;
    __weak typeof(self) weak=self;
    for(NSUInteger y=0;y<3;y++){
        UIStackView *line=[UIStackView new];
        line.distribution=UIStackViewDistributionFillEqually;
        [grid addArrangedSubview:line];
        for(NSUInteger x=0;x<5;x++){
            NSUInteger index=y*5+x;
            if(index>=names.count){[line addArrangedSubview:[UIView new]];continue;}
            UIButton *button=[UIButton buttonWithType:UIButtonTypeCustom];
            button.accessibilityLabel=names[index];
            UIView *chip=[UIView new];chip.userInteractionEnabled=NO;
            chip.translatesAutoresizingMaskIntoConstraints=NO;
            [button addSubview:chip];
            [NSLayoutConstraint activateConstraints:@[
                [chip.widthAnchor constraintEqualToConstant:34],[chip.heightAnchor constraintEqualToConstant:34],
                [chip.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],[chip.centerYAnchor constraintEqualToAnchor:button.centerYAnchor]]];
            CAGradientLayer *fill=[CAGradientLayer layer];fill.name=@"cld.UnityTok.palette";
            fill.frame=CGRectMake(0,0,34,34);fill.cornerRadius=17;
            fill.startPoint=CGPointZero;fill.endPoint=CGPointMake(1,1);
            fill.colors=UnityTokPalette(index);
            [chip.layer addSublayer:fill];
            if(index==selected){
                button.accessibilityTraits|=UIAccessibilityTraitSelected;
                UIImageView *mark=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"checkmark"]];
                mark.frame=CGRectMake(7,7,20,20);mark.contentMode=UIViewContentModeScaleAspectFit;
                mark.tintColor=UIColor.whiteColor;mark.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.62];
                mark.layer.cornerRadius=10;mark.clipsToBounds=YES;[chip addSubview:mark];
            }
            [button addAction:[UIAction actionWithHandler:^(UIAction *action){
                [CLDSettings.shared setInteger:index forKey:@"profile.gradientTone"];
                [weak rebuild];
            }] forControlEvents:UIControlEventTouchUpInside];
            [line addArrangedSubview:button];
        }
    }
    row.below=grid;return row;
}
- (CLDRowView *)choiceRow:(NSString *)symbol title:(NSString *)title key:(NSString *)key labels:(NSArray<NSString *> *)labels {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingNone];
    NSInteger cur = MAX(0, MIN((NSInteger)labels.count - 1, [CLDSettings.shared integerForKey:key]));
    CLDSegments *seg = [[CLDSegments alloc] initWithLabels:labels chosen:cur];
    __weak typeof(self) weak=self;
    seg.onPick = ^(NSInteger i) {
        if([key isEqual:@"loader.style"])[CLDSettings.shared setBool:YES forKey:@"loader.unitytok"];
        [CLDSettings.shared setInteger:i forKey:key];
        dispatch_async(dispatch_get_main_queue(),^{
            if(!weak.viewIfLoaded.window)return;
            CGPoint pos=weak.scroll.contentOffset;
            [weak rebuild];[weak.view layoutIfNeeded];
            [weak.scroll setContentOffset:pos animated:NO];
        });
    };
    r.below = seg;
    return r;
}
- (void)pickDownloadChoice:(NSString *)key title:(NSString *)title {
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:title options:CLDDownloadChoices(key) swatches:nil
                     selected:[CLDSettings.shared integerForKey:key] onPick:^(NSInteger i) {
        [CLDSettings.shared setInteger:i forKey:key];
        [ws rebuild];
    }];
}

- (void)boardUp:(UIView *)tile {
    CLDPlankHost *host = [CLDPlankHost new];
    host.userInteractionEnabled = NO;
    host.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:host];
    UIView *a = CLDPlank(-0.22), *b = CLDPlank(0.18);
    [host addSubview:a];
    [host addSubview:b];
    UILabel *sign = [UILabel new];
    sign.text = CLDL(@"На ремонте");
    sign.font = [CLDTheme.shared displayFontOfSize:13 weight:UIFontWeightHeavy];
    sign.textColor = [CLDTheme colorFromHex:0x3B2410];
    sign.textAlignment = NSTextAlignmentCenter;
    sign.backgroundColor = [CLDTheme colorFromHex:0xF2C94C];
    sign.layer.cornerRadius = 6;
    sign.layer.masksToBounds = YES;
    sign.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:sign];
    [NSLayoutConstraint activateConstraints:@[
        [host.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [host.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],
        [host.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],
        [host.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],
        [a.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [a.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:-14],
        [a.widthAnchor constraintEqualToAnchor:host.widthAnchor multiplier:1.08],
        [a.heightAnchor constraintEqualToConstant:24],
        [b.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [b.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:22],
        [b.widthAnchor constraintEqualToAnchor:host.widthAnchor multiplier:1.08],
        [b.heightAnchor constraintEqualToConstant:24],
        [sign.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [sign.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:4],
        [sign.widthAnchor constraintEqualToConstant:108],
        [sign.heightAnchor constraintEqualToConstant:26],
    ]];
    tile.clipsToBounds = YES;
    tile.layer.cornerRadius = UTCornerRadius(24);
    tile.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", CLDL(@"Огонёк"), CLDL(@"На ремонте")];
}

- (void)streakClosedTapped:(UIView *)tile {
    [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
    CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    shake.values = @[@0, @-8, @8, @-5, @5, @0];
    shake.duration = 0.35;
    [tile.layer addAnimation:shake forKey:@"cld.shake"];
    [CLDSheet showActionsFrom:self title:CLDL(@"Огонёк на ремонте")
                     subtitle:CLDL(@"Раздел временно закрыт: продление огоньков переделывается. Пока он закрыт, мод ничего не отправляет.")
                      actions:@[CLDL(@"Понятно")] symbols:@[@"hammer.fill"] destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (void)tileTapped:(CLDMenuTile *)tile {
    if (_grid.editing) return;   // editing the tiles: a tap does not open the section
    [self openSection:tile.section from:tile];
}
- (void)openSection:(NSString *)section from:(UIView *)tile {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if ([section isEqualToString:CLDL(@"Огонёк")] && CLDStreakClosed()) { [self streakClosedTapped:tile]; return; }
    // 0.69: the admin panel is its own screen (search, filters, many people at once).
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = section;
    pg.pageIndex = (NSInteger)[_tiles indexOfObject:section] + 1;
    pg.pageCount = (NSInteger)_tiles.count;
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    [self.navigationController pushViewController:pg animated:UTFeel()!=2];
}

static __weak CLDRowView *gAskingRow;   // 2.1.54: the row whose tap is running (a choice it opens comes under it)
- (CLDRowView *)valueRow:(NSString *)symbol title:(NSString *)title value:(NSString *)value tap:(void(^)(void))tap {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingValueChevron];
    r.value = value;
    if(tap)objc_setAssociatedObject(r,&utDirectPicker,tap,OBJC_ASSOCIATION_COPY_NONATOMIC);
    __weak CLDRowView *wr = r;
    void (^t)(void) = [tap copy];
    r.onTap = t ? ^{
        CLDRowView *me = wr;
        if (me.below && [objc_getAssociatedObject(me, &gAskingRow) boolValue]) {   // open: a second tap folds it
            UIResponder *rsp = me;
            while (rsp && ![rsp isKindOfClass:CLDSettingsViewController.class]) rsp = rsp.nextResponder;
            [(CLDSettingsViewController *)rsp foldChoiceOf:me];
            return;
        }
        gAskingRow = me;
        t();
        gAskingRow = nil;
    } : nil;
    r.preview = [self previewForTitle:title];
    return r;
}

#pragma mark - Мини-превью (0.70)

// 0.70 (owner: «мини-превью функций, где это нужно — значком минималистично показать, как это будет
// выглядеть»): a tiny live drawing on the rows whose value is easier seen than read.
static UIColor *CLDHexColor(NSString *h) {
    if (![h isKindOfClass:NSString.class]) return nil;
    NSString *s = [h hasPrefix:@"#"] ? [h substringFromIndex:1] : h;
    unsigned v = 0;
    if (s.length != 6 || ![[NSScanner scannerWithString:s] scanHexInt:&v]) return nil;
    return [CLDTheme colorFromHex:v];
}

- (UIView *)previewForTitle:(NSString *)title {
    CLDTheme *t = CLDTheme.shared;
    UIColor *acc = t.accentBright, *muted = [t.textMuted colorWithAlphaComponent:0.55], *plate = t.surface2;
    if ([title isEqualToString:CLDL(@"Кнопка «+»")]) {
        NSInteger mode = [CLDSettings.shared integerForKey:@"tabbar.plus"];
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            // a phone-ish frame: the capsule at the bottom, «+» where it goes
            [[muted colorWithAlphaComponent:0.25] setStroke];
            UIBezierPath *ph = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 6, 0.5) cornerRadius:5];
            ph.lineWidth = 1; [ph stroke];
            CGRect cap = CGRectMake(9, r.size.height - 8, r.size.width - 18, 5);
            [plate setFill]; [[UIBezierPath bezierPathWithRoundedRect:cap cornerRadius:2.5] fill];
            NSInteger dots = mode == 0 ? 4 : 4;
            CGFloat step = cap.size.width / (mode == 0 ? 5 : 4);
            [muted setFill];
            for (NSInteger i = 0, k = 0; i < (mode == 0 ? 5 : 4); i++) {
                CGFloat x = cap.origin.x + step * (i + 0.5);
                if (mode == 0 && i == 2) {
                    [acc setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x - 2.5, cap.origin.y - 0.5, 5, 6) cornerRadius:1.5] fill]; [muted setFill];
                    continue;
                }
                if (k++ >= dots) break;
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 1.2, cap.origin.y + 1.3, 2.4, 2.4)] fill];
            }
            if (mode >= 2) {
                CGFloat x = mode == 2 ? 10 : r.size.width - 15;
                [acc setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, 6, 5, 5)] fill];
            }
        }];
    }
    if ([title isEqualToString:CLDL(@"Акцент")]) {
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            [t.accentPillBg setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 6, r.size.width - 8, 14) cornerRadius:7] fill];
            [acc setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6, 8, 10, 10)] fill];
            [t.accentPillFg setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(19, 11.5, r.size.width - 28, 3) cornerRadius:1.5] fill];
        }];
    }
    if ([title isEqualToString:CLDL(@"Форма")]) {
        NSInteger shape = [CLDSettings.shared integerForKey:@"avatar.shape"];
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 22) / 2, 2, 22, 22);
            [[acc colorWithAlphaComponent:0.35] setFill];
            UIBezierPath *p = [CLDShapes avatarPathForShape:shape inRect:a];
            [p fill];
            [acc setStroke]; p.lineWidth = 1.5; [p stroke];
        }];
    }
    if ([title isEqualToString:CLDL(@"Рамка аватара")]) {
        NSInteger kind = [CLDSettings.shared integerForKey:@"avatar.frame"];
        UIImage *img = kind > 0 ? CLDAvatarFramePreview(kind) : nil;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 16) / 2, 9, 16, 16);
            [[acc colorWithAlphaComponent:0.45] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:a] fill];
            if (img && kind > 100) [img drawInRect:a];   // 0.100: a badge ring sits inside the avatar
            else if (img) {
                CGFloat w = 24, h = w * img.size.height / MAX(1, img.size.width);
                [img drawInRect:CGRectMake((r.size.width - w) / 2, MAX(0, 13 - h * 0.75), w, h)];
            }
        }];
    }
    if ([title isEqualToString:CLDL(@"Цвет обводки")]) {
        NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
        UIColor *ring = CLDHexColor(h) ?: UIColor.blackColor;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 20) / 2, 3, 20, 20);
            [[acc colorWithAlphaComponent:0.35] setFill]; [[UIBezierPath bezierPathWithOvalInRect:a] fill];
            [ring setStroke];
            UIBezierPath *p = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(a, 1, 1)]; p.lineWidth = 2.5; [p stroke];
            [[t.textMuted colorWithAlphaComponent:0.4] setStroke];
            UIBezierPath *o = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(a, -0.5, -0.5)]; o.lineWidth = 0.5; [o stroke];
        }];
    }
    return nil;
}
- (CLDRowView *)toggleRow:(NSString *)symbol title:(NSString *)title subtitle:(NSString *)sub key:(NSString *)key {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:sub trailing:CLDTrailingToggle];
    r.on = [CLDSettings.shared storedBoolForKey:key];
    objc_setAssociatedObject(r,&utQuickKey,key,OBJC_ASSOCIATION_COPY_NONATOMIC);
    __weak typeof(self) ws = self;
    r.onToggle = ^(BOOL on){
        // 0.84: 120 Hz only where the screen can do it.
        if (on && [key isEqualToString:@"fun.proMotion"] && !CLDDeviceHas120Hz()) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws rebuild];
                [CLDSheet showActionsFrom:ws title:CLDL(@"Ваше устройство не поддерживает 120 Гц")
                                 subtitle:CLDL(@"ProMotion есть только у iPhone 13 Pro и новее Pro-моделей, iPhone 17 и iPad Pro / Air с ProMotion. На этом экране максимум 60 кадров в секунду.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"speedometer"] destructive:-1 onPick:^(__unused NSInteger i) {}];
            });
            return;
        }
        [CLDSettings.shared setBool:on forKey:key];
        if(on && ([key isEqual:@"ut.profile"] || [key isEqual:@"feature.m3Profile"])){
            BOOL m=[key isEqual:@"ut.profile"];
            [CLDSettings.shared setBool:NO forKey:m?@"feature.m3Profile":@"ut.profile"];
            [ws rebuild];
            [ws utSuggestRestart];
        }
        if(on && [key isEqual:@"perf.mode"])[ws unityTokPerformancePrompt];
        if([key hasPrefix:@"oled.black"])[ws rebuild];
    };
    r.detail = [CLDTheme styled:[CLDSettingsViewController rowDetails][key]];
    __weak CLDRowView *wr = r;
    r.onInfo = ^{ [ws showDetailOf:wr]; };   // the ⓘ an ON row shows instead of its description
    return r;
}
// A group heading inside a section's list (0.42). Not a real row: on a section page the rows
// after it go to their own card under this small title; in search it is left out.

- (CLDRowView *)groupRow:(NSString *)name {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:@"circle" title:name subtitle:nil trailing:CLDTrailingNone];
    r.tag = kGroupTag;
    return r;
}

- (UIView *)groupLabel:(NSString *)text {
    CLDTheme *t = CLDTheme.shared;
    UIView *wrap = [UIView new];
    UILabel *l = [UILabel new];
    l.text = text.uppercaseString;
    l.font = [t bodyFontOfSize:12 weight:UIFontWeightBold];
    l.textColor = [t.controlOn colorWithAlphaComponent:0.85];
    if ((t.design == CLDDesignWinter || t.design == CLDDesignExpressive)) {   // 2.1.24: the reference's titleSmall — as written, the accent lightened
        l.text = text;
        l.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
        CGFloat r = 0, g = 0, b = 0, a = 1, k = 0.45;
        [t.accentBright getRed:&r green:&g blue:&b alpha:&a];
        l.textColor = [UIColor colorWithRed:r + (1 - r) * k green:g + (1 - g) * k blue:b + (1 - b) * k alpha:1];
        l.translatesAutoresizingMaskIntoConstraints = NO;
        [wrap addSubview:l];
        [NSLayoutConstraint activateConstraints:@[
            [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:16],
            [l.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:4],
            [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        ]];
        return wrap;
    }
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:l];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:10],
        [l.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:4],
        [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor constant:-2],
    ]];
    return wrap;
}

// 2.1.31 (owner: «сделай больше разделов: меню мода → раздел → мелкие разделы, где подходящие друг другу функции, как в
// маргиТ»): a section's groups («Видео», «Лента», «Акцент» …) are subsections now. The section's page lists them —
// each a row with its own shape, its name and what is inside — and a tap opens the group as a page of its own. A
// section with a single group (or very few rows) stays one page.
- (void)openSub:(NSString *)name source:(UIView *)source {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = self.page;
    pg.subpage = name;
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    UINavigationController *nav = self.navigationController;
    BOOL expand = UTFeel()!=2 && source.window && (CLDTheme.shared.design == CLDDesignWinter || CLDTheme.shared.design == CLDDesignExpressive) &&
        [CLDSettings.shared boolForKey:@"settings.expandCards"] && !UIAccessibilityIsReduceMotionEnabled();
    if (!expand) { [nav pushViewController:pg animated:UTFeel()!=2]; return; }
    CGRect start = [source convertRect:source.bounds toView:nav.view];
    UIView *snapshot = [self.view snapshotViewAfterScreenUpdates:NO];
    if (!snapshot || CGRectIsEmpty(start)) { [nav pushViewController:pg animated:UTFeel()!=2]; return; }
    pg->_didAnimateEntrance = YES;
    [nav pushViewController:pg animated:NO];
    [nav.view layoutIfNeeded];
    UIView *page = pg.view;
    if (!page.superview || CGRectIsEmpty(page.bounds)) return;
    snapshot.frame = page.frame;
    snapshot.userInteractionEnabled = NO;
    [page.superview insertSubview:snapshot belowSubview:page];
    start = [nav.view convertRect:start toView:page];
    CAShapeLayer *mask = [CAShapeLayer layer];
    mask.frame = page.bounds;
    mask.path = [UIBezierPath bezierPathWithRoundedRect:page.bounds cornerRadius:0.1].CGPath;
    page.layer.mask = mask;
    CABasicAnimation *reveal = [CABasicAnimation animationWithKeyPath:@"path"];
    reveal.fromValue = (__bridge id)[UIBezierPath bezierPathWithRoundedRect:start cornerRadius:MAX(.1,UTCornerRadius(16))].CGPath;
    reveal.toValue = (__bridge id)mask.path;
    reveal.duration = UTTime(.31);
    reveal.timingFunction = [CAMediaTimingFunction functionWithControlPoints:.2 :.8 :.2 :1];
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{
        if (page.layer.mask == mask) page.layer.mask = nil;
        [snapshot removeFromSuperview];
    }];
    [mask addAnimation:reveal forKey:@"ut.expand"];
    [CATransaction commit];
}
- (BOOL)addSubsectionIndex:(NSArray<CLDRowView *> *)rows {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray<CLDRowView *> *> *byName = [NSMutableDictionary dictionary];
    NSMutableArray<CLDRowView *> *lead = [NSMutableArray array];
    NSString *cur = nil;
    for (CLDRowView *r in rows) {
        if (r.tag == kGroupTag) { cur = r.titleText; if (cur && !byName[cur]) { byName[cur] = [NSMutableArray array]; [names addObject:cur]; } continue; }
        if (cur) [byName[cur] addObject:r]; else [lead addObject:r];
    }
    if (!names.count) return NO;
    if(names.count==1 && !lead.count && byName[names.firstObject].count){
        self.subpage=names.firstObject;
        [self addGroupedRows:rows];
        return YES;
    }
    NSMutableArray<CLDRowView *> *links = [NSMutableArray array];
    __weak typeof(self) ws = self;
    void (^flushLinks)(void) = ^{
        if (!links.count) return;
        [ws.stack addArrangedSubview:[ws utNavigation:[links copy]]];
        [links removeAllObjects];
    };
    for (NSString *n in names) {
        NSArray<CLDRowView *> *its = byName[n];
        if (!its.count) continue;
        if (CLDTheme.shared.winter && ([n isEqualToString:CLDL(@"Иконка приложения")] || [n isEqualToString:CLDL(@"Дизайн-система")])) {
            flushLinks();
            [self.stack addArrangedSubview:[self groupLabel:n]];
            [self.stack addArrangedSubview:[self cardWithRows:its]];
            continue;
        }
        NSMutableArray<NSString *> *what = [NSMutableArray array];
        for (CLDRowView *r in its) if (r.titleText.length && what.count < 3) [what addObject:r.titleText];
        CLDRowView *link = [[CLDRowView alloc] initWithSymbol:[self symbolForGroup:n] title:n
                                                     subtitle:[[what componentsJoinedByString:@", "] lowercaseString] trailing:CLDTrailingChevron];
        link.keepsIcon = YES;
        NSString *summary = [what componentsJoinedByString:@", "];
        NSString *note = its.firstObject.subtitleText;
        if (its.count == 1 && its.firstObject.detail.length) note = its.firstObject.detail;
        if (note.length > 180) note = its.firstObject.subtitleText;
        link.detail = its.count == 1 && note.length ? note :
            [NSString stringWithFormat:CLDL(@"В этом подразделе можно настроить %@%@."), summary.length ? summary : n,
             its.count > what.count ? CLDL(@" и другие параметры") : @""];
        __weak CLDRowView *weakLink = link;
        link.onInfo = ^{ [ws showDetailOf:weakLink]; };
        link.onTap = ^{ [ws openSub:n source:weakLink]; };
        [links addObject:link];
    }
    flushLinks();
    return YES;
}
// A symbol for a subsection, by its name (the shape around it comes from the row).
- (NSString *)symbolForGroup:(NSString *)n {
    NSDictionary<NSString *, NSString *> *m = @{
        CLDL(@"Видео"): @"play.rectangle", CLDL(@"Лента"): @"rectangle.stack", CLDL(@"Акцент"): @"paintpalette",
        CLDL(@"Вид"): @"dock.rectangle", CLDL(@"Язык"): @"globe", CLDL(@"Дизайн-система"): @"square.stack.3d.up",
        CLDL(@"Движение"): @"wind", CLDL(@"Репосты"): @"arrow.2.squarepath", CLDL(@"Скрытие интерфейса"): @"eye.slash",
        CLDL(@"Ник"): @"textformat.abc", CLDL(@"Чаты"): @"bubble.left.and.bubble.right", CLDL(@"Комментарии"): @"text.bubble",
        CLDL(@"Профиль"): @"person.crop.square", CLDL(@"Аватарка"): @"person.crop.circle", CLDL(@"Форма"): @"seal",
    };
    return m[n] ?: @"square.grid.2x2";
}

// A section page: each group → its small title + its own card.
- (void)addGroupedRows:(NSArray<CLDRowView *> *)rows {
    if (![self.page hasPrefix:@"fn:"] && rows.count && rows.firstObject.tag != kGroupTag) {
        NSString *name = rows.firstObject.titleText.length ? rows.firstObject.titleText : self.page;
        rows = [@[[self groupRow:name]] arrayByAddingObjectsFromArray:rows];
    }
    // A subsection shows only its own group; a section's page lists its subsections
    if (self.subpage) {
        NSMutableArray<CLDRowView *> *mine = [NSMutableArray array];
        NSString *cur = nil;
        for (CLDRowView *r in rows) {
            if (r.tag == kGroupTag) { cur = r.titleText; continue; }
            if ([cur isEqualToString:self.subpage]) [mine addObject:r];
        }
        if(!self.utFunction && mine.count==1){
            CLDRowView *only=mine.firstObject;
            NSArray *children=objc_getAssociatedObject(only,&utChildrenKey);
            if(children.count){
                only.disclosure=NO;only.onTap=nil;only.below=nil;
                if(only.onToggle)[self.stack addArrangedSubview:[self cardWithRows:mine]];
                [self unityTokAppendGroups:children];
            }else [self.stack addArrangedSubview:[self cardWithRows:mine]];
            return;
        }
        if(self.utFunction){
            for(CLDRowView *r in mine){
                if(self.utFunctionKey ? ![self.utFunctionKey isEqual:objc_getAssociatedObject(r,&utQuickKey)] : ![r.titleText isEqual:self.utFunction])continue;
                NSString *detail=r.detail.length?r.detail:r.subtitleText;
                if(detail.length){
                    UIView *note=[UIView new];
                    note.backgroundColor=[CLDTheme.shared.accentBright colorWithAlphaComponent:.12];
                    note.layer.cornerRadius=CLDTheme.shared.design==CLDDesignExpressive?28:18;
                    UILabel *body=[UILabel new];body.numberOfLines=0;body.text=detail;
                    body.font=[CLDTheme.shared bodyFontOfSize:15 weight:UIFontWeightRegular];
                    body.textColor=CLDTheme.shared.textPrimary;
                    body.translatesAutoresizingMaskIntoConstraints=NO;[note addSubview:body];
                    [NSLayoutConstraint activateConstraints:@[
                        [body.topAnchor constraintEqualToAnchor:note.topAnchor constant:14],
                        [body.bottomAnchor constraintEqualToAnchor:note.bottomAnchor constant:-14],
                        [body.leadingAnchor constraintEqualToAnchor:note.leadingAnchor constant:16],
                        [body.trailingAnchor constraintEqualToAnchor:note.trailingAnchor constant:-16]]];
                    [self.stack addArrangedSubview:note];
                }
                NSArray *children=objc_getAssociatedObject(r,&utChildrenKey);
                if(children.count){
                    r.disclosure=NO;r.onTap=nil;r.below=nil;
                    if(r.onToggle)[self.stack addArrangedSubview:[self cardWithRows:@[r]]];
                    if(((UIView *)children.firstObject).tag==kGroupTag)[self unityTokAppendGroups:children];
                    else [self.stack addArrangedSubview:[self cardWithRows:children]];
                }else [self.stack addArrangedSubview:[self cardWithRows:@[r]]];
                return;
            }
        }
        if(!self.utFunction){
            // Every ordinary function has a detail page with its original editor.
            // Flush contiguous groups before full-width custom previews, never insert a spacer.
            NSMutableArray<CLDRowView *> *tiles=[NSMutableArray array];
            void (^flushTiles)(void)=^{
                for(NSUInteger i=0;i<tiles.count;i+=2){
                    UIStackView *pair=[UIStackView new];pair.spacing=8;
                    pair.distribution=UIStackViewDistributionFillEqually;
                    for(NSUInteger j=i;j<MIN(tiles.count,i+2);j++){
                        UIView *card=[self utTile:tiles[j] index:j];
                        [pair addArrangedSubview:card];
                    }
                    [self.stack addArrangedSubview:pair];
                }
                [tiles removeAllObjects];
            };
            for(CLDRowView *r in mine){
                if(!r.titleText.length || (!r.onTap && !r.onToggle && (r.below || !r.preview))){
                    flushTiles();
                    [self.stack addArrangedSubview:[self cardWithRows:@[r]]];
                }else [tiles addObject:r];
            }
            flushTiles();
        }else if (mine.count) [self.stack addArrangedSubview:[self cardWithRows:mine]];
        return;
    }
    if (![self.page hasPrefix:@"fn:"] && [self addSubsectionIndex:rows]) return;
    [self unityTokAppendGroups:rows];
}

- (void)unityTokAppendGroups:(NSArray<CLDRowView *> *)rows {
    NSMutableArray<CLDRowView *> *chunk = [NSMutableArray array];
    NSString *name = nil;
    void (^flush)(void) = ^{
        if (!chunk.count) return;
        if (name.length) {
            UIView *label = [self groupLabel:name];
            [self.stack addArrangedSubview:label];
            if ((CLDTheme.shared.design == CLDDesignWinter || CLDTheme.shared.design == CLDDesignExpressive)) [self.stack setCustomSpacing:8 afterView:label];
        }
        [self.stack addArrangedSubview:[self cardWithRows:[chunk copy]]];
        [chunk removeAllObjects];
    };
    for (CLDRowView *r in rows) {
        if (r.tag == kGroupTag) { flush(); name = r.titleText; continue; }
        [chunk addObject:r];
    }
    flush();
}

- (NSArray<CLDRowView *> *)withoutGroups:(NSArray<CLDRowView *> *)rows {
    return [rows filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(CLDRowView *r, __unused id b) { return r.tag != kGroupTag; }]];
}

// The page's own header (owner's reference, photo 13): «3 / 7» in a pill, the big title.
// 2.1.24: Material 3 pages open as the reference's do — a round back button, the page's name large on the left, what is
// inside it under the name.
- (UIView *)m3PageHeader {
    CLDTheme *t = CLDTheme.shared;
    self.navigationItem.hidesBackButton = YES;
    UIStackView *col = [UIStackView new];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 4;
    UIStackView *row = [UIStackView new];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    [back setImage:[UIImage systemImageNamed:@"arrow.left" withConfiguration:
                    [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    back.tintColor = t.textPrimary;
    back.backgroundColor = t.surface;
    back.layer.cornerRadius = 20;
    back.accessibilityLabel = CLDL(@"Назад");
    [back.widthAnchor constraintEqualToConstant:40].active = YES;
    [back.heightAnchor constraintEqualToConstant:40].active = YES;
    [back addTarget:self action:@selector(donePage) forControlEvents:UIControlEventTouchUpInside];
    UILabel *title = [UILabel new];
    title.text = self.utFunction ?: self.subpage ?: ([self.page hasPrefix:@"fn:"] ? [self.page substringFromIndex:3] : [self tileNameFor:self.page]);
    title.font = [t displayFontOfSize:24 weight:UIFontWeightRegular];
    title.textColor = t.textPrimary;
    title.numberOfLines = 2;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.7;
    title.accessibilityTraits = UIAccessibilityTraitHeader;
    if(self.utSheetOwner){
        [back setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
        back.accessibilityLabel=@"Закрыть";
        [row addArrangedSubview:title];[row addArrangedSubview:back];
        title.font=[t displayFontOfSize:22 weight:UIFontWeightBold];
        col.layoutMarginsRelativeArrangement=YES;
        col.layoutMargins=UIEdgeInsetsMake(12,6,6,6);
    }else{
        [row addArrangedSubview:back];[row addArrangedSubview:title];
    }
    if(t.design==CLDDesignNothing){
        [back setImage:UTNothingGlyph(self.utSheetOwner?UTGlyphClose:UTGlyphBack) forState:UIControlStateNormal];
        title.font=[UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
        back.backgroundColor=t.surface;back.tintColor=t.textPrimary;
        back.layer.cornerCurve=kCACornerCurveCircular;
    }else if(t.design==CLDDesignExpressive){
        col.backgroundColor=UTPanelTone(.18);
        col.layer.cornerRadius=26;col.layer.cornerCurve=kCACornerCurveContinuous;
        col.layoutMarginsRelativeArrangement=YES;
        col.layoutMargins=UIEdgeInsetsMake(self.utSheetOwner?18:12,13,16,13);
        title.font=[t displayFontOfSize:22 weight:UIFontWeightBold];
        back.backgroundColor=t.accentPillBg;back.tintColor=t.accentPillFg;

    }
    [title setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [col addArrangedSubview:row];
    NSString *what = self.subpage ? [self tileNameFor:self.page] : [self tileStyleFor:self.page].lastObject;
    if (what.length && !self.utSheetOwner && ![self.page hasPrefix:@"fn:"]) {
        UILabel *sub = [UILabel new];
        sub.text = [what substringToIndex:1].uppercaseString.length ? [[what substringToIndex:1].uppercaseString stringByAppendingString:[what substringFromIndex:1]] : what;
        sub.font = [t bodyFontOfSize:14 weight:UIFontWeightRegular];
        sub.textColor = t.textMuted;
        sub.numberOfLines = 0;
        UIView *pad = [UIView new];
        sub.translatesAutoresizingMaskIntoConstraints = NO;
        [pad addSubview:sub];
        [NSLayoutConstraint activateConstraints:@[
            [sub.leadingAnchor constraintEqualToAnchor:pad.leadingAnchor constant:8],
            [sub.trailingAnchor constraintEqualToAnchor:pad.trailingAnchor constant:-8],
            [sub.topAnchor constraintEqualToAnchor:pad.topAnchor],
            [sub.bottomAnchor constraintEqualToAnchor:pad.bottomAnchor],
        ]];
        [col addArrangedSubview:pad];
    }
    return col;
}

- (UIView *)pageHeader { return [self m3PageHeader]; }
- (UIView *)doneButton {
    CLDTheme *t = CLDTheme.shared;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    [b setTitleColor:t.textPrimary forState:UIControlStateNormal];
    b.titleLabel.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
    b.backgroundColor = [t.accentBright colorWithAlphaComponent:0.35];
    b.layer.cornerRadius = 26;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    [b.heightAnchor constraintEqualToConstant:52].active = YES;
    [b addTarget:self action:@selector(donePage) forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)donePage {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (self.navigationController.viewControllers.count > 1) [self.navigationController popViewControllerAnimated:UTFeel()!=2];
    else if(self.utSheetOwner){
        CLDSettingsViewController *owner=self.utSheetOwner;
        [self dismissViewControllerAnimated:UTFeel()!=2 completion:^{[owner utRefreshUnderSheet];}];
    }else [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - a function's own page (2.1.6)

// 2.1.6 (owner: «меню мода — разделы — разделы для функций: у каждой функции свой раздел, если у неё есть хоть одна доп.
// настройка, и он подстроен под функцию»). A function with options keeps its switch in the section's list; a tap on the
// row opens the function's own page: its main switch as the page's largest element, then only its options.
static NSMutableDictionary<NSString *, NSString *> *gFnKeys;   // page → the function's switch key
- (CLDRowView *)fn:(CLDRowView *)row key:(NSString *)key options:(NSArray<CLDRowView *> *)opts {
    NSString *page = [@"fn:" stringByAppendingString:row.titleText ?: @""];
    if (!gFnKeys) gFnKeys = [NSMutableDictionary dictionary];
    if (key) gFnKeys[page] = key;
    [self addSection:page rows:opts];
    __weak typeof(self) ws = self;
    // 2.1.8 (owner: «убери переключатели у функций с доп. настройками, их ты включаешь при заходе в раздел»): in the list
    // such a function is a plain row with its state in the subtitle; the switch is the big one on its own page.
    // 2.1.52: the switch is back in the row and the settings open under it (the reference's disclosure arrow); a search
    // still lists the function as a row that opens its page.
    if (CLDFold(self.search.text ?: @"").length) {
        NSString *state = key ? ([CLDSettings.shared boolForKey:key] ? CLDL(@"включено") : CLDL(@"выключено")) : nil;
        NSString *sub = state ? (row.subtitleText.length ? [NSString stringWithFormat:@"%@ · %@", state, row.subtitleText] : state) : row.subtitleText;
        CLDRowView *link = [[CLDRowView alloc] initWithSymbol:row.symbolName ?: @"circle" title:row.titleText subtitle:sub trailing:CLDTrailingChevron];
        link.preview = row.preview;
        link.detail = row.detail;
        __weak CLDRowView *weakLink = link;
        link.onInfo = ^{ [ws showDetailOf:weakLink]; };
        link.onTap = ^{ [ws openFunctionPage:page]; };
        return link;
    }
    if (!gFnOpen) gFnOpen = [NSMutableSet set];
    BOOL open = [gFnOpen containsObject:page];
    CLDRowView *head = [[CLDRowView alloc] initWithSymbol:row.symbolName ?: @"circle" title:row.titleText subtitle:row.subtitleText
                                                 trailing:key ? CLDTrailingToggle : CLDTrailingNone];
    if (key) {
        head.on = [CLDSettings.shared storedBoolForKey:key];
        objc_setAssociatedObject(head,&utQuickKey,key,OBJC_ASSOCIATION_COPY_NONATOMIC);
        head.onToggle = row.onToggle ?: ^(BOOL on) { [CLDSettings.shared setBool:on forKey:key]; };
    }
    head.preview = row.preview;
    head.detail = row.detail;
    __weak CLDRowView *weakHead = head;
    head.onInfo = ^{ [ws showDetailOf:weakHead]; };
    head.disclosure = YES;
    head.expanded = open;
    NSArray<CLDRowView *> *inner = [key isEqualToString:@"profile.gradient"] ? opts : [self withoutGroups:opts];
    if(self.page && ![self.page hasPrefix:@"fn:"] && (!self.utFunction || [self.utFunction isEqual:head.titleText]))
        objc_setAssociatedObject(head,&utChildrenKey,inner,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (open && inner.count && !self.utFunction) head.below = [[CLDFnBody alloc] initWithRows:inner];
    __weak CLDRowView *wh = head;
    head.onTap = ^{ [ws toggleDisclosure:wh key:page rows:inner]; };
    return head;
}
// 2.1.54 (owner: «при развороте чего-либо текст багается иногда»): a disclosure opens in place. The row grows with its
// settings under it in one animation; their words are laid out before they show. The page is no longer rebuilt (the
// rebuild's crossfade showed the new rows mid-layout).
static const void *kDiscKeyKey = &kDiscKeyKey;   // on a head row: the key it opens with
- (void)toggleDisclosure:(CLDRowView *)head key:(NSString *)openKey rows:(NSArray<CLDRowView *> *)inner {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (!gFnOpen) gFnOpen = [NSMutableSet set];
    BOOL open = ![gFnOpen containsObject:openKey];
    objc_setAssociatedObject(head, kDiscKeyKey, openKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    // 2.1.64 (owner: «возьми у эталона логику сворачивания»): like the reference, one section is open at a time — opening
    // one folds the one that was open (an inline choice inside it is left alone).
    if (open && ![openKey hasPrefix:@"choice:"]) {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:self.view];
        NSMutableArray<CLDRowView *> *others = [NSMutableArray array];
        for (int n = 0; q.count && n < 3000; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if ([v isKindOfClass:CLDRowView.class] && v != head && ((CLDRowView *)v).below) {
                NSString *k = objc_getAssociatedObject(v, kDiscKeyKey);
                if (k && ![k hasPrefix:@"choice:"] && [gFnOpen containsObject:k] && ![head isDescendantOfView:v]) { [others addObject:(CLDRowView *)v]; continue; }
            }
            [q addObjectsFromArray:v.subviews];
        }
        for (CLDRowView *o in others) [self toggleDisclosure:o key:objc_getAssociatedObject(o, kDiscKeyKey) rows:@[]];
    }
    if (open) [gFnOpen addObject:openKey]; else [gFnOpen removeObject:openKey];
    NSLayoutConstraint *hc = nil;
    for (NSLayoutConstraint *c in head.constraints)
        if (c.firstItem == head && c.firstAttribute == NSLayoutAttributeHeight && !c.secondItem) hc = c;
    if (!hc || !head.window || (open && !inner.count)) { [self rebuild]; return; }
    UIView *gone = nil;
    if (open) {
        CLDFnBody *body = [[CLDFnBody alloc] initWithRows:inner];
        body.alpha = 0;
        head.below = body;
        [UIView performWithoutAnimation:^{ [head layoutIfNeeded]; [body layoutIfNeeded]; for (UIView *r in body.subviews) [r layoutIfNeeded]; }];
    } else {
        gone = head.below;
        head.below = nil;
        if (gone) { [head addSubview:gone]; gone.frame = gone.frame; }
    }
    head.clipsToBounds = YES;
    hc.constant = [head preferredHeight];
    UIView *body = head.below;
    body.alpha = 1;
    // 2.1.62 (owner: «возьми у эталона логику сворачивания»): the reference's disclosure exactly — only the height moves,
    // 180 ms; opening on the emphasized-decelerate curve (0.2, 0, 0, 1), closing on the accelerate one (0.4, 0, 1, 1). What
    // opens is uncovered by the growing row (clipped), nothing slides or fades; what closes is covered the same way.
    UICubicTimingParameters *curve = open
        ? [[UICubicTimingParameters alloc] initWithControlPoint1:CGPointMake(0.2, 0) controlPoint2:CGPointMake(0, 1)]
        : [[UICubicTimingParameters alloc] initWithControlPoint1:CGPointMake(0.4, 0) controlPoint2:CGPointMake(1, 1)];
    UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0.18 timingParameters:curve];
    [anim addAnimations:^{
        head.expanded = open;
        [self.view layoutIfNeeded];
    }];
    [anim addCompletion:^(__unused UIViewAnimatingPosition pos) {
        [gone removeFromSuperview];
        head.clipsToBounds = NO;
        [head setNeedsLayout];
        [head layoutIfNeeded];
    }];
    [anim startAnimation];
}
// The choice under its row: one quiet line per option, the chosen one with a check; a pick applies and folds it.
- (BOOL)inlineChoiceFor:(CLDRowView *)row options:(NSArray<NSString *> *)options swatches:(NSArray<UIColor *> *)swatches
                 images:(NSArray<UIImage *> *)images selected:(NSInteger)selected onPick:(void (^)(NSInteger))onPick {
    if (!row.window || row.below || options.count > 16) return NO;
    BOOL sized = NO;   // only a row of a list (its height is a constraint) can grow in place; any other keeps the window
    for (NSLayoutConstraint *c in row.constraints) if (c.firstItem == row && c.firstAttribute == NSLayoutAttributeHeight && !c.secondItem) sized = YES;
    if (!sized) return NO;
    NSMutableArray<CLDRowView *> *rows = [NSMutableArray array];
    void (^pick)(NSInteger) = [onPick copy];
    __weak typeof(self) ws = self;
    __weak CLDRowView *wrow = row;
    for (NSUInteger i = 0; i < options.count; i++) {
        BOOL chosen = (NSInteger)i == selected;
        CLDRowView *o = [[CLDRowView alloc] initWithSymbol:chosen ? @"checkmark.circle.fill" : @"circle" title:options[i] subtitle:nil trailing:CLDTrailingNone];
        if (i < images.count && [images[i] isKindOfClass:UIImage.class]) {
            UIImageView *pv = [[UIImageView alloc] initWithImage:images[i]];
            pv.contentMode = UIViewContentModeScaleAspectFit;
            pv.frame = CGRectMake(0, 0, 28, 28);
            o.preview = pv;
        } else if (i < swatches.count && [swatches[i] isKindOfClass:UIColor.class] && ![swatches[i] isEqual:UIColor.clearColor]) {
            UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 22, 22)];
            dot.backgroundColor = swatches[i];
            dot.layer.cornerRadius = 11;
            o.preview = dot;
        }
        o.onTap = ^{
            [[UISelectionFeedbackGenerator new] selectionChanged];
            CLDRowView *r = wrow;
            if (r) [ws foldChoiceOf:r];
            if (pick) pick((NSInteger)i);
        };
        [rows addObject:o];
    }
    objc_setAssociatedObject(row, &gAskingRow, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *key = [@"choice:" stringByAppendingString:row.titleText ?: @"?"];
    [gFnOpen removeObject:key];
    [self toggleDisclosure:row key:key rows:rows];
    return YES;
}
- (void)foldChoiceOf:(CLDRowView *)row {
    objc_setAssociatedObject(row, &gAskingRow, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *key = [@"choice:" stringByAppendingString:row.titleText ?: @"?"];
    if (!gFnOpen) gFnOpen = [NSMutableSet set];
    [gFnOpen addObject:key];   // open → the toggle folds it
    if (row.below) [self toggleDisclosure:row key:key rows:@[]];
    [gFnOpen removeObject:key];
}

- (void)utRefreshUnderSheet {
    if(!self.isViewLoaded)return;
    CGPoint origin=self.scroll.contentOffset;
    [self applyChrome];[self rebuild];[self.view layoutIfNeeded];
    origin.y=MIN(origin.y,MAX(0,self.scroll.contentSize.height-self.scroll.bounds.size.height+self.scroll.adjustedContentInset.bottom));
    [self.scroll setContentOffset:origin animated:NO];
}
- (void)utPresentFunction:(CLDSettingsViewController *)page {
    if(self.presentedViewController || !self.view.window)return;
    page.utSheetOwner=self;
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:page];
    nav.navigationBarHidden=YES;
    nav.modalPresentationStyle=UIModalPresentationPageSheet;
    UISheetPresentationController *sheet=nav.sheetPresentationController;
    sheet.detents=@[UISheetPresentationControllerDetent.mediumDetent,UISheetPresentationControllerDetent.largeDetent];
    sheet.prefersGrabberVisible=YES;sheet.preferredCornerRadius=CLDTheme.shared.design==CLDDesignNothing?20:32;
    sheet.prefersScrollingExpandsWhenScrolledToEdge=YES;
    nav.presentationController.delegate=(id<UIAdaptivePresentationControllerDelegate>)self;
    [self presentViewController:nav animated:UTFeel()!=2 completion:nil];
}
- (void)openFunctionPage:(NSString *)page {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = page;
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    [self utPresentFunction:pg];
}
// The page's main switch: a large pill that takes the accent when the function is on (Material 3's main switch).
- (UIView *)mainSwitchFor:(NSString *)page {
    NSString *key = gFnKeys[page];
    if (!key) return nil;
    CLDTheme *t = CLDTheme.shared;
    UIControl *pill = [UIControl new];
    pill.layer.cornerRadius = 32;
    pill.layer.cornerCurve = kCACornerCurveContinuous;
    [pill.heightAnchor constraintEqualToConstant:64].active = YES;
    UILabel *l = [UILabel new];
    l.font = [t displayFontOfSize:18 weight:UIFontWeightSemibold];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    CLDSealToggle *sw = [CLDSealToggle new];
    [sw.widthAnchor constraintEqualToConstant:54].active=YES;
    [sw.heightAnchor constraintEqualToConstant:34].active=YES;
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    sw.on = [CLDSettings.shared storedBoolForKey:key];
    [pill addSubview:l];
    [pill addSubview:sw];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:24],
        [l.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        [sw.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-18],
        [sw.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
    ]];
    void (^paint)(BOOL) = ^(BOOL on) {
        pill.backgroundColor = on ? t.accentBright : t.surface2;
        l.textColor = on ? t.accentPillFg : t.textPrimary;
        l.text = on ? CLDL(@"Включено") : CLDL(@"Выключено");
        if(t.design==CLDDesignNothing){pill.backgroundColor=t.surface;l.textColor=t.textPrimary;}
    };
    paint(sw.on);
    __weak CLDSealToggle *wsw = sw;
    void (^flip)(BOOL) = ^(BOOL on) {
        [CLDSettings.shared setBool:on forKey:key];
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        [UIView animateWithDuration:UTTime(0.3) animations:^{ paint(on); }];
    };
    [sw addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { flip(wsw.on); }] forControlEvents:UIControlEventValueChanged];
    [pill addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { CLDSealToggle *x = wsw; [x setOn:!x.on animated:YES]; flip(x.on); }]
   forControlEvents:UIControlEventTouchUpInside];
    pill.accessibilityTraits = UIAccessibilityTraitButton;
    return pill;
}

// The two tabs of «Мои бейджи»: «Мои значки» is locked (a lock, a shake) while the account has no badges.
- (CLDRowView *)bioRow {
    BOOL touch = [CLDLockBioName() isEqualToString:@"Touch ID"];
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:touch ? @"touchid" : @"faceid"
                                                 title:[NSString stringWithFormat:CLDL(@"Вход по %@"), CLDLockBioName()]
                                              subtitle:CLDL(@"пароль можно не вводить") trailing:CLDTrailingToggle];
    id v = [CLDSettings.shared objectForKey:@"privacy.lockBio"];
    r.on = v ? [v boolValue] : YES;
    r.onToggle = ^(BOOL on) { [CLDSettings.shared setObject:@(on) forKey:@"privacy.lockBio"]; };
    return r;
}
- (CLDRowView *)linkRow:(NSString *)symbol title:(NSString *)title subtitle:(NSString *)sub tap:(void(^)(void))tap {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:sub trailing:CLDTrailingChevron];
    r.onTap = tap;
    r.preview = [self previewForTitle:title];
    return r;
}

+ (void)load {
    CLDSheetInlineOptions = ^BOOL(UIViewController *host, __unused NSString *title, NSArray<NSString *> *options, NSArray<UIColor *> *swatches,
                                  NSArray<UIImage *> *images, NSInteger selected, void (^onPick)(NSInteger)) {
        CLDRowView *row = gAskingRow;
        if (!row || ![host isKindOfClass:CLDSettingsViewController.class]) return NO;
        gAskingRow = nil;
        return [(CLDSettingsViewController *)host inlineChoiceFor:row options:options swatches:swatches images:images selected:selected onPick:onPick];
    };
}
- (void)rebuild {
    // Crossfade the stack in place. (The old full-screen snapshot overlay got stuck
    // over the scroll view during rubber-band overscroll and blurred everything.)
    if (_animateRebuilds && self.stack.window && !self.scroll.dragging && !self.scroll.decelerating && UTFeel()!=2 && !CLDSettings.shared.perfMode) {
        [UIView transitionWithView:self.stack duration:UTTime(.25)
                           options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                        animations:nil completion:nil];
    }
    for (UIView *v in self.stack.arrangedSubviews) { [self.stack removeArrangedSubview:v]; [v removeFromSuperview]; }

    __weak typeof(self) ws = self;
    __unused CLDSettings *s = CLDSettings.shared;
    _tiles = [NSMutableArray array];
    [_pinRows removeAllObjects]; [_pinSections removeAllObjects];
    _utQuickCatalog=[NSMutableDictionary dictionary];
    BOOL nothingUI=CLDTheme.shared.design==CLDDesignNothing;

    // 2.1.58 (owner: «в меню мода убери быстрые настройки, плашку с ТГК и сурсами»): the home page starts with the look card
    self.utGroups = [NSMutableArray array];
    UIView *brand = self.page ? [self pageHeader] : nil;
    if (brand) { [self.stack addArrangedSubview:brand]; [self.stack setCustomSpacing:9 afterView:brand]; }

    if([self.page isEqual:@"fn:Уведомления"] || [self.page isEqual:@"fn:Лицензия UnityTok"]){
        BOOL UTNotificationPage=[self.page isEqual:@"fn:Уведомления"];
        [self utReadCards:UTNotificationPage];
        self.utGroups=nil;
        return;
    }
    if ([self.page isEqualToString:CLDL(@"Огонёк")] && !self.subpage && [CLDSettings.shared boolForKey:@"winter.garland"]) {
        UIView *lights = UTGarlandPanel();
        [lights.heightAnchor constraintEqualToConstant:108].active = YES;
        [self.stack addArrangedSubview:lights];
    }
    UIView *mainSwitch = [self.page hasPrefix:@"fn:"] ? [self mainSwitchFor:self.page] : nil;
    if (mainSwitch) [self.stack addArrangedSubview:mainSwitch];


    // Это видео — download the video behind the menu, independent of TikTok's own
    // (possibly disabled) Share / Download buttons.
    id aweme = self.contextAweme;
    if (aweme) {
        [self addSection:CLDL(@"Это видео") rows:@[
            [self linkRow:@"film" title:CLDL(@"Скачать видео") subtitle:CLDL(@"без водяного знака") tap:^{
                [ws dismissViewControllerAnimated:YES completion:^{ [CLDDownloader.shared downloadVideoFromAweme:aweme]; }];
            }],
            [self linkRow:@"music.note" title:CLDL(@"Скачать аудио") subtitle:CLDL(@"звук из видео") tap:^{
                [ws dismissViewControllerAnimated:YES completion:^{ [CLDDownloader.shared downloadAudioFromAweme:aweme]; }];
            }],
        ]];
    }


    // Оформление
    [self addSection:CLDL(@"Оформление") rows:@[
        [self groupRow:CLDL(@"Язык")],
        [self valueRow:@"globe" title:CLDL(@"Язык") value:[self languageName] tap:^{
            NSArray *codes = @[@"auto", @"en", @"ru", @"uk", @"be", @"kk"];
            NSString *cur = [CLDSettings.shared objectForKey:@"app.language"];
            NSUInteger at = [cur isKindOfClass:NSString.class] ? [codes indexOfObject:cur] : NSNotFound;
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Язык") options:@[CLDL(@"Как в TikTok"), @"English", @"Русский", @"Українська", @"Беларуская", @"Қазақша"] swatches:nil
                             selected:at == NSNotFound ? 0 : (NSInteger)at onPick:^(NSInteger i) {
                [CLDSettings.shared setObject:codes[(NSUInteger)i] forKey:@"app.language"];
                ws.title = ws.page ? [ws tileNameFor:ws.page] : @"UnityTok";
                ws.search.placeholder = CLDL(@"Поиск функций");
                [ws rebuild];
            }];
        }],
        [self groupRow:CLDL(@"Дизайн-система")],
        // 2.1.31 (owner: «у выбора дизайн-системы как в маргиТ: 3 дизайн-системы, мелкие их превью, нажатием выбираешь»)
        [self designTilesRow],
        [self groupRow:CLDL(@"Акцент")],
        [self accentTilesRow],


        [self toggleRow:@"circle.lefthalf.filled" title:@"Чёрно-белый фон TikTok" subtitle:@"Убирает оттенок акцента с фонов, сохраняя цвет значков" key:@"feature.neutralPanels"],   // 2.1.26: the colours right in the list (the reference's palette)
        [self valueRow:@"dial.medium" title:CLDL(@"Насыщенность") value:[NSString stringWithFormat:@"%ld%%", (long)lround([CLDTheme accentSaturation] * 100)] tap:^{
            [CLDSheet showSliderFrom:ws title:CLDL(@"Насыщенность акцента") min:0 max:200 step:10 value:[CLDTheme accentSaturation] * 100
                              format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f%%", v]; }
                            onChange:^(float v) {
                if (fabs([CLDTheme accentSaturation] - v/100.0) < .0001) return;
                [CLDSettings.shared setObject:@(v / 100.0) forKey:@"accent.saturation"];
                [ws utSuggestRestart];
                [ws rebuild]; [ws applyChrome];
            }];
        }],
        // 2.1.19 (owner: «если вырублен акцент к лайку — то и к этой анимации он должен быть вырублен»)
        [self toggleRow:@"heart" title:CLDL(@"Лайк в цвет акцента") subtitle:CLDL(@"кнопка лайка и его анимации в тонах акцента") key:@"like.accent"],
        // 2.1.19 (owner: «верни переключатель «цвет акцента на все фоны»»)
        [self toggleRow:@"square.on.square" title:CLDL(@"Цвет акцента на все фоны")
               subtitle:CLDL(@"фоны, плашки, кнопки и чипы TikTok в тонах акцента") key:@"feature.accentSurfaces"],
        [self groupRow:CLDL(@"Вид")],
        [self toggleRow:@"moon.fill" title:@"AMOLED интерфейс" subtitle:@"чёрный фон страниц и панелей" key:@"oled.blackUI"],
        [self toggleRow:@"dock.rectangle" title:CLDL(@"Новый таббар")
               subtitle:CLDL(@"капсула с подписью активной вкладки · после перезапуска") key:@"feature.m3TabBar"],
        [self valueRow:@"plus.app" title:CLDL(@"Кнопка «+»") value:[self plusModeName] tap:^{
            NSMutableArray *pics = [NSMutableArray array];
            for (NSInteger m = 0; m < 4; m++) [pics addObject:[ws plusPreviewImage:m]];
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Кнопка «+»") options:[ws plusModeNames] images:pics
                             selected:[CLDSettings.shared integerForKey:@"tabbar.plus"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"tabbar.plus"];
                [ws rebuild];
            }];
        }],
        // 2.1.10 (owner: «переливающийся градиент ников» and «частицы по бейджам»): how everyone else's nicknames look here.
    ]];

    // 2.1.32 (owner: «расположи разделы и функции грамотно, в маргиТ подсмотри»): the reference's categories — Оформление,
    // Профиль, Лента и видео, Чаты, Приватность, Огонёк, Смифно; small groups stay inside them, big ones are subsections.
    NSMutableArray *profileRows=[NSMutableArray arrayWithObject:[self groupRow:CLDL(@"Вид профиля")]];
    if(!nothingUI)[profileRows addObjectsFromArray:@[
        [self toggleRow:@"person.crop.square" title:@"Новый вид профиля Material Expressive" subtitle:@"Портрет, статистика и кнопки в одной карточке" key:@"ut.profile"],
        [self fn:[self toggleRow:@"sparkles" title:@"Фигуры на фоне профиля" subtitle:@"Отдельный выбор для каждой темы" key:@"ut.profileShapes"] key:@"ut.profileShapes" options:@[
            [self choiceRow:@"sparkles" title:@"Форма" key:[NSString stringWithFormat:@"ut.decor.%ld.shape",CLDTheme.shared.winter?9L:(long)CLDTheme.shared.design] labels:@[@"Цветок",@"Звезда",@"Круг"]],
            [self choiceRow:@"sparkles" title:@"Размер" key:[NSString stringWithFormat:@"ut.decor.%ld.size",CLDTheme.shared.winter?9L:(long)CLDTheme.shared.design] labels:@[@"Средний",@"Малый",@"Большой"]],
            [self choiceRow:@"sparkles" title:@"Цвет" key:[NSString stringWithFormat:@"ut.decor.%ld.tint",CLDTheme.shared.winter?9L:(long)CLDTheme.shared.design] labels:@[@"Акцент",@"Мята",@"Сирень",@"Персик"]] ]],
    ]];
    [profileRows addObjectsFromArray:@[
        // 2.1.10 (owner, photo 2): plates under the counters and the bio, capsule buttons, the avatar's side.
        [self fn:[self toggleRow:@"paintpalette" title:@"Градиент ника" subtitle:@"перелив имени и @username" key:@"profile.gradient"] key:@"profile.gradient" options:@[
            [self groupRow:@"Палитра"],
            [self unityTokPaletteRow],
            [self groupRow:@"Свои цвета"],
            [self valueRow:@"circle.fill" title:@"Цвет 1" value:[@"#" stringByAppendingString:([CLDSettings.shared objectForKey:@"profile.stop0"] ?: @"FF478B")] tap:^{ [ws pickColorForKey:@"profile.stop0" title:@"Цвет 1"]; }],
            [self valueRow:@"circle.fill" title:@"Цвет 2" value:[@"#" stringByAppendingString:([CLDSettings.shared objectForKey:@"profile.stop1"] ?: @"945DFF")] tap:^{ [ws pickColorForKey:@"profile.stop1" title:@"Цвет 2"]; }],
            [self valueRow:@"circle.fill" title:@"Цвет 3" value:[@"#" stringByAppendingString:([CLDSettings.shared objectForKey:@"profile.stop2"] ?: @"32DDEB")] tap:^{ [ws pickColorForKey:@"profile.stop2" title:@"Цвет 3"]; }],
            [self groupRow:@"Движение"],
            [self choiceRow:@"speedometer" title:@"Скорость" key:@"profile.flowSpeed" labels:@[@"Обычная",@"Медленная",@"Быстрая"]],
            [self choiceRow:@"arrow.left.arrow.right" title:@"Направление" key:@"profile.flowDirection" labels:@[@"→",@"←",@"↘",@"↓"]],
            [self toggleRow:@"pause.circle" title:@"Без движения" subtitle:@"оставить статичный градиент" key:@"profile.flowStatic"],
            [self groupRow:@"Где показывать"],
            [self toggleRow:@"person.2" title:@"Также в чужих профилях" subtitle:@"по умолчанию только в своём" key:@"profile.gradientOthers"]
        ]],
    ]];
    if(!nothingUI)[profileRows addObjectsFromArray:@[
        [self fn:[self toggleRow:@"person.crop.rectangle" title:CLDL(@"Новый вид профиля")
                        subtitle:CLDL(@"плашки, кнопки-капсулы, сторона аватарки") key:@"feature.m3Profile"]
             key:@"feature.m3Profile" options:@[
            [self groupRow:CLDL(@"Аватарка")],
            [self valueRow:@"rectangle.lefthalf.inset.filled" title:CLDL(@"Сторона аватарки") value:[self nameIn:[self avatarSideNames] at:[self avatarSide]] tap:^{
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Сторона аватарки") options:[ws avatarSideNames] swatches:nil
                                 selected:[ws avatarSide] onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:i forKey:@"profile.avatarSide"];
                    [ws rebuild];
                }];
            }],
        ]],
    ]];
    [self addSection:CLDL(@"Профиль") rows:profileRows];

    // Лента и видео
    [self addSection:CLDL(@"Лента и видео") rows:@[
        [self groupRow:CLDL(@"Видео")],
        // 2.1.19 (owner: «в настройках скачивания видео без водяного знака можно выбрать битрейт, фпс, разрешение»).
        [self fn:[self toggleRow:@"arrow.down.circle" title:CLDL(@"Загрузки") subtitle:CLDL(@"Поделиться → Скачать: видео или аудио") key:kFlagDownloads]
             key:kFlagDownloads options:@[
            [self groupRow:CLDL(@"Качество видео")],
            // 2.1.24 (owner: «например, битрейт выбор прямо без отдельного окна»): chosen right in the list
            [self choiceRow:@"rectangle.expand.vertical" title:CLDL(@"Разрешение") key:@"download.res" labels:@[CLDL(@"Макс."), @"1080p", @"720p", @"540p"]],
            [self choiceRow:@"speedometer" title:CLDL(@"Частота кадров") key:@"download.fps" labels:@[CLDL(@"Как в видео"), @"60", @"30"]],
            [self choiceRow:@"gauge.with.dots.needle.50percent" title:CLDL(@"Битрейт") key:@"download.bitrate" labels:@[CLDL(@"Макс."), CLDL(@"Средний"), CLDL(@"Экономный")]],
        ]],
        [self fn:[self toggleRow:@"drop.halffull" title:CLDL(@"Динамический фон") subtitle:@"Ambient или размытый кадр" key:@"video.backdrop"]
             key:@"video.backdrop" options:@[
            [self choiceRow:@"rays" title:@"Режим" key:@"video.dynamic" labels:@[@"Ambient",@"Размытие"]],
            [self choiceRow:@"camera.filters" title:CLDL(@"Размытие") key:@"video.blurLevel" labels:@[CLDL(@"Лёгкое"), CLDL(@"Среднее"), CLDL(@"Сильное")]],
        ]],
        [self toggleRow:@"headphones" title:CLDL(@"Умная пауза") subtitle:CLDL(@"при отключении наушников") key:@"feed.smartPause"],
        // 2.1.6 (owner: «анти-HDR: HDR-видео показывается как обычное, без бешеной яркости»).
        [self toggleRow:@"sun.max.trianglebadge.exclamationmark" title:CLDL(@"Анти-HDR") subtitle:CLDL(@"HDR-видео как обычные, без слепящей яркости") key:@"video.antiHDR"],
        [self fn:[self toggleRow:@"forward.end.alt" title:CLDL(@"Пропуск спонсоров") subtitle:CLDL(@"рекламные вставки в видео пропускаются сами, по звуку") key:@"sponsor.skip"]
             key:@"sponsor.skip" options:@[
            [self groupRow:CLDL(@"Спонсоры")],
            [self valueRow:@"list.bullet.rectangle" title:CLDL(@"Какие спонсоры") value:[self sponsorsSummary] tap:^{ [ws pickSponsors]; }],
            [self linkRow:@"text.badge.plus" title:CLDL(@"Свои спонсоры") subtitle:CLDL(@"названия других рекламных вставок") tap:^{ [ws editSponsorWords]; }],
            // 2.1.7 (owner: «добавь к нему так же пропуск по фразам»).
            [self groupRow:CLDL(@"Фразы")],
            [self linkRow:@"text.quote" title:CLDL(@"Фразы для пропуска") subtitle:[self sponsorPhrasesSummary] tap:^{ [ws editSponsorPhrases]; }],
            [self toggleRow:@"waveform" title:CLDL(@"Слушать речь")
                   subtitle:CLDSponsorSpeechPossible([self sponsorPhrases]) ? CLDL(@"фразы ищутся и в речи видео, на самом телефоне, без интернета")
                                                                            : CLDL(@"на этом телефоне нет распознавания речи без интернета")
                        key:@"sponsor.speech"],
            [self valueRow:@"goforward" title:CLDL(@"Пропуск после фразы") value:[NSString stringWithFormat:CLDL(@"%ld с"), (long)[self sponsorPhraseStep]] tap:^{
                NSArray<NSNumber *> *steps = @[@10, @15, @20, @30];
                NSMutableArray *names = [NSMutableArray array];
                for (NSNumber *n in steps) [names addObject:[NSString stringWithFormat:CLDL(@"%ld с"), (long)n.integerValue]];
                NSUInteger sel = [steps indexOfObject:@([ws sponsorPhraseStep])];
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Пропуск после фразы") options:names swatches:nil selected:sel == NSNotFound ? 1 : (NSInteger)sel onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:steps[(NSUInteger)i].integerValue forKey:@"sponsor.phraseSkip"];
                    [ws rebuild];
                }];
            }],
        ]],
        [self fn:[self toggleRow:@"clock.badge" title:CLDL(@"Дата и регион") subtitle:CLDL(@"у ника автора: «21 час 🇫🇮»") key:@"feature.videoMeta"]
             key:@"feature.videoMeta" options:@[
            // 2.1.1 (owner): the date itself, «дд.мм.гг», instead of «сколько назад».
            [self groupRow:CLDL(@"Формат даты")],
            [self valueRow:@"calendar.badge.clock" title:CLDL(@"Формат даты")
                     value:[CLDSettings.shared integerForKey:@"videoMeta.format"] == 1 ? CLDL(@"дд.мм.гг") : CLDL(@"сколько назад") tap:^{
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Формат даты") options:@[CLDL(@"Сколько назад · «21 час»"), CLDL(@"Дата · «21.11.26»")]
                                 swatches:nil selected:[CLDSettings.shared integerForKey:@"videoMeta.format"] == 1 ? 1 : 0 onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:i forKey:@"videoMeta.format"];
                    [CLDSettings.shared setBool:YES forKey:@"feature.videoMeta"];
                    [ws rebuild];
                }];
            }],
        ]],
        [self toggleRow:@"rectangle.compress.vertical" title:@"Упрощённая лента" subtitle:@"Скрывает музыку, аватар автора и верхние вкладки" key:@"feed.simple"],
        [self toggleRow:@"play.circle" title:@"Продолжить просмотр" subtitle:@"При запуске предложить последнее видео с сохранённой позиции" key:@"feed.resume"],
        [self toggleRow:@"forward.end.fill" title:@"Следующая серия" subtitle:@"Предложение в конце серии" key:@"feed.nextPart"],
        [self toggleRow:@"calendar" title:CLDL(@"Точные даты") subtitle:CLDL(@"истории и репосты: «12 нояб., 14:35» вместо «2 дня назад»") key:@"feature.exactDates"],
        // 2.1.4 (owner's list 22.11).
        [self fn:[self toggleRow:@"forward.fill" title:CLDL(@"Ускорение видео") subtitle:CLDL(@"только при удержании видео") key:@"speed.boost"]
             key:@"speed.boost" options:@[
            [self valueRow:@"speedometer" title:@"Скорость" value:[NSString stringWithFormat:@"%g×",2.+.5*UTOption(@"speed.step",0,6)] tap:^{
                [CLDSheet showOptionsFrom:ws title:@"Скорость" options:@[@"2×",@"2,5×",@"3×",@"3,5×",@"4×",@"4,5×",@"5×"] swatches:nil
                    selected:UTOption(@"speed.step",0,6) onPick:^(NSInteger i){
                        [CLDSettings.shared setInteger:i forKey:@"speed.step"];
                        [ws rebuild];
                    }];
            }],
        ]],
        [self toggleRow:@"arrow.2.squarepath" title:CLDL(@"Репосты в цвет акцента") subtitle:CLDL(@"подпись на видео") key:@"feed.repostAccent"],
        [self toggleRow:@"gauge.with.dots.needle.33percent" title:CLDL(@"Запоминать скорость") subtitle:CLDL(@"выбранная скорость остаётся на следующих видео") key:@"speed.remember"],
        [self toggleRow:@"waveform.path" title:CLDL(@"Вибрация в такт") subtitle:CLDL(@"телефон отбивает бит звука видео") key:@"vibe.beat"],
        [self fn:[self toggleRow:@"text.alignleft" title:CLDL(@"Свёрнутое описание")
                        subtitle:CLDL(@"касание раскрывает текст целиком") key:@"feed.foldDescription"]
             key:@"feed.foldDescription" options:@[
            [self choiceRow:@"textformat.size" title:CLDL(@"Количество строк") key:@"feed.descriptionLines" labels:@[@"1", @"2", @"3", @"4"]],
        ]],
        [self fn:[self toggleRow:@"timeline.selection" title:CLDL(@"Полоса перемотки") subtitle:CLDL(@"всегда видна на видео с перемоткой") key:@"feed.seekEnabled"]
             key:@"feed.seekEnabled" options:@[
            [self choiceRow:@"timeline.selection" title:CLDL(@"Стиль полосы") key:@"feed.seekStyle"
                 labels:@[CLDL(@"TikTok"), CLDL(@"Волна"), CLDL(@"Плавная"), CLDL(@"Точки")]],
        ]],
        [self fn:[self toggleRow:@"captions.bubble" title:CLDL(@"Субтитры под себя")
                        subtitle:CLDL(@"размер, цвет, фон и положение") key:@"feed.customSubtitles"]
             key:@"feed.customSubtitles" options:@[
            [self choiceRow:@"textformat.size" title:CLDL(@"Размер текста") key:@"feed.subtitleSize" labels:@[@"13", @"16", @"20", @"24"]],
            [self choiceRow:@"paintpalette" title:CLDL(@"Цвет текста") key:@"feed.subtitleColor"
                     labels:@[CLDL(@"Белый"), CLDL(@"Жёлтый"), CLDL(@"Голубой")]],
            [self choiceRow:@"rectangle" title:CLDL(@"Фон субтитров") key:@"feed.subtitleBackground"
                     labels:@[CLDL(@"Без фона"), CLDL(@"Мягкий"), CLDL(@"Плотный")]],
            [self choiceRow:@"arrow.up.and.down" title:CLDL(@"Высота субтитров") key:@"feed.subtitlePosition"
                     labels:@[CLDL(@"TikTok"), @"+26", @"+52", @"+80"]],
        ]],
        [self fn:[self toggleRow:@"pause.circle" title:CLDL(@"Иконка паузы")
                  subtitle:CLDL(@"при отключении вернётся значок TikTok, выбор сохранится") key:@"feed.pauseEnabled"]
             key:@"feed.pauseEnabled" options:@[
        [self valueRow:@"pause.circle" title:CLDL(@"Стиль значка")
                 value:[self nameIn:@[CLDL(@"TikTok"), CLDL(@"Контур"), CLDL(@"В круге"), CLDL(@"Точки")] at:UTOption(@"feed.pauseIcon", 0, 3)] tap:^{
            NSMutableArray *images = [NSMutableArray arrayWithCapacity:4];
            for (NSInteger i = 0; i < 4; i++) [images addObject:UTPauseImage(i, 27)];
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Иконка паузы")
                               options:@[CLDL(@"TikTok"), CLDL(@"Контур"), CLDL(@"В круге"), CLDL(@"Точки")] images:images
                              selected:UTOption(@"feed.pauseIcon", 0, 3) onPick:^(NSInteger index) {
                [CLDSettings.shared setInteger:index forKey:@"feed.pauseIcon"];
                [ws rebuild];
            }];
        }],
        ]],
        [self groupRow:CLDL(@"Лента")],
        [self toggleRow:@"bolt.fill" title:@"Ускоренная загрузка ленты" subtitle:@"заранее запрашивает ленту при запуске" key:@"feed.fastStart"],
        [self valueRow:@"square.stack.3d.down.right" title:CLDL(@"Анимация листания")
                 value:UTScrollNames()[UTOption(@"feed.themeScroll", 0, 9)] tap:^{
            CLDShowScrollAnimPicker(ws, UTOption(@"feed.themeScroll", 0, 9), ^(NSInteger index) {
                [CLDSettings.shared setInteger:index forKey:@"feed.themeScroll"];
                [ws rebuild];
            });
        }],
        [self fn:[self toggleRow:@"slider.horizontal.3" title:CLDL(@"Интенсивность перелистывания") subtitle:CLDL(@"сила выбранной анимации") key:@"feed.intensityEnabled"]
             key:@"feed.intensityEnabled" options:@[
            [self choiceRow:@"slider.horizontal.3" title:CLDL(@"Интенсивность") key:@"feed.themeScrollIntensity"
                 labels:@[CLDL(@"Мягкая"), CLDL(@"Средняя"), CLDL(@"Сильная")]],
        ]],
        [self fn:[self toggleRow:@"eye.slash" title:CLDL(@"Чистый экран")
                        subtitle:CLDL(@"интерфейс приглушается без касаний") key:@"feed.cleanScreen"]
             key:@"feed.cleanScreen" options:@[
            [self choiceRow:@"timer" title:CLDL(@"Задержка") key:@"feed.cleanDelay" labels:@[@"2 с", @"4 с", @"7 с", @"10 с"]],
            [self choiceRow:@"circle.lefthalf.filled" title:CLDL(@"Видимость после задержки") key:@"feed.cleanOpacity"
                     labels:@[@"45%", @"20%", CLDL(@"Скрыть")]],
            [self toggleRow:@"hand.tap" title:CLDL(@"Оставлять кнопки") subtitle:nil key:@"feed.cleanKeepActions"],
            [self toggleRow:@"text.alignleft" title:CLDL(@"Оставлять описание и автора") subtitle:nil key:@"feed.cleanKeepDescription"],
            [self toggleRow:@"timeline.selection" title:CLDL(@"Оставлять полосу перемотки") subtitle:nil key:@"feed.cleanKeepSeek"],
        ]],
        [self toggleRow:@"dot.radiowaves.left.and.right" title:CLDL(@"Без LIVE") subtitle:CLDL(@"прямые эфиры не попадают в ленту") key:@"feature.hideLive"],
        [self toggleRow:@"cpu" title:CLDL(@"Без ИИ-видео") subtitle:CLDL(@"созданные ИИ — по метке TikTok") key:@"feature.hideAI"],
        [self fn:[self toggleRow:@"number" title:CLDL(@"Фильтр хэштегов") subtitle:CLDL(@"видео с этими хэштегами не попадают в ленту") key:@"feature.hashtagFilter"]
             key:@"feature.hashtagFilter" options:@[
            [self groupRow:CLDL(@"Хэштеги")],
            [self valueRow:@"list.bullet" title:CLDL(@"Хэштеги") value:[self hashtagsSummary] tap:^{ [ws editHashtags]; }],
        ]],
        // 2.1.4 (owner: «чёрный список и фильтры»; «без повторов в ленте»).
        [self valueRow:@"person.crop.circle.badge.xmark" title:CLDL(@"Скрытые авторы") value:[self handlesSummary:@"feed.blockedAuthors"]
                   tap:^{ [ws editHandles:@"feed.blockedAuthors" title:CLDL(@"Скрытые авторы через пробел")]; }],
        [self toggleRow:@"square.stack" title:CLDL(@"Без подборок") subtitle:CLDL(@"видео из подборок не попадают в ленту") key:@"feed.hideMixes"],
    ]];
    {   // 2.1.57 (owner: «все функции Material 3 из эталона, например вкладка «Входящие»»)
        CLDRowView *im = [[CLDRowView alloc] initWithSymbol:@"tray.full" title:CLDL(@"Входящие в Material Expressive")
                                                   subtitle:CLDL(@"Карточки чатов, активности и системных уведомлений") trailing:CLDTrailingToggle];
        id v = [CLDSettings.shared objectForKey:@"inbox.m3"];
        im.on = !v || [v boolValue];
        im.onToggle = ^(BOOL on) { [CLDSettings.shared setBool:on forKey:@"inbox.m3"]; };
        objc_setAssociatedObject(im,&utQuickKey,@"inbox.m3",OBJC_ASSOCIATION_COPY_NONATOMIC);
    if(!nothingUI)[self addSection:CLDL(@"Чаты") rows:@[im]];
    if(nothingUI || CLDTheme.shared.design==CLDDesignExpressive)
        [self addSection:CLDL(@"Чаты") rows:@[
            [self toggleRow:@"paperplane.fill" title:@"Отправка под цвет акцента"
                   subtitle:@"Кнопка отправки в чатах. По умолчанию в нотинг она красная, в Material — тональная."
                        key:@"chat.sendAccent"]]];
    [self addSection:CLDL(@"Чаты") rows:@[
            [self toggleRow:@"bubble.left.and.bubble.right" title:@"Скрыть кнопку «Новый чат»"
                   subtitle:@"Выключи, чтобы показывать кнопку через 3 секунды после остановки прокрутки"
                        key:@"inbox.hideCompose"],
            [self valueRow:@"pencil" title:@"Название входящих" value:[CLDSettings.shared objectForKey:@"ut.inboxName"]?:@"Входящие" tap:^{
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Название входящих" message:@"Пустое поле вернёт исходное название" preferredStyle:UIAlertControllerStyleAlert];
            [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.text=[CLDSettings.shared objectForKey:@"ut.inboxName"];}];
            [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
            __weak UIAlertController *w=a;
            [a addAction:[UIAlertAction actionWithTitle:@"Сохранить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
                [CLDSettings.shared setObject:[w.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"" forKey:@"ut.inboxName"];[ws rebuild];
            }]];
            [ws presentViewController:a animated:YES completion:nil];
        }] ]];
    }
    [self addSection:CLDL(@"Чаты") rows:@[
        [self toggleRow:@"face.smiling" title:@"Свои стикеры" subtitle:@"Фото, фигуры и GIF по ссылке GIPHY в чате и комментариях" key:@"ut.stickers"],
        [self groupRow:CLDL(@"Комментарии")],
        [self toggleRow:@"doc.on.doc" title:@"Копировать без имени" subtitle:@"Только текст комментария" key:@"comments.copyNoAt"],
        [self toggleRow:@"character.bubble" title:@"Перевести все комментарии" subtitle:@"повторное нажатие возвращает оригиналы" key:@"comments.translateAll"],
        [self toggleRow:@"text.alignleft" title:CLDL(@"Полные комменты") subtitle:CLDL(@"комментарии сразу целиком, без «…ещё»") key:@"comments.expandAll"],
        [self valueRow:@"photo.on.rectangle.angled" title:CLDL(@"Фон комментариев")
                 value:[[CLDSettings.shared objectForKey:@"comments.bg"] length] ? CLDL(@"свой") : CLDL(@"нет") tap:^{ [ws pickCommentBackground]; }],
        [self toggleRow:@"face.smiling" title:CLDL(@"Круглые стикеры") subtitle:CLDL(@"стикеры и картинки в комментариях и чатах") key:@"stickers.round"],
        [self groupRow:CLDL(@"Входящие")],
        [self toggleRow:@"repeat" title:@"Без репостов" subtitle:@"Скрывать репосты в активности" key:@"notices.reposts"],
        [self toggleRow:@"heart.slash" title:CLDL(@"Без лайков") subtitle:CLDL(@"в «Активности» не видно лайков") key:@"notices.hideLikes"],
        [self toggleRow:@"text.bubble" title:CLDL(@"Без комментариев") subtitle:CLDL(@"в «Активности» не видно комментариев") key:@"notices.hideComments"],
        [self toggleRow:@"person.badge.plus" title:CLDL(@"Без подписчиков") subtitle:CLDL(@"в «Активности» не видно новых подписчиков") key:@"notices.hideFollows"],
        [self toggleRow:@"at" title:CLDL(@"Без упоминаний") subtitle:CLDL(@"в «Активности» не видно упоминаний") key:@"notices.hideMentions"],
        [self toggleRow:@"person.3" title:CLDL(@"Без групп") subtitle:CLDL(@"групповые чаты не показываются во «Входящих»") key:@"inbox.hideGroups"],
        [self toggleRow:@"clock" title:CLDL(@"Точное время сообщений") subtitle:CLDL(@"под каждым сообщением в чате время до секунды") key:@"chat.exactTime"],
        // 0.104 (owner): «Автопролистывание» removed for now (CLDFeedButtons.x, kAutoScrollRemoved).
    ]];
    {   // 2.1.54 (owner): TikTok's colour selfie light, for everyone
        CLDRowView *cf = [[CLDRowView alloc] initWithSymbol:@"camera.filters" title:CLDL(@"Цветная вспышка")
                                                   subtitle:CLDL(@"цветная подсветка для селфи в камере TikTok") trailing:CLDTrailingToggle];
        id v = [CLDSettings.shared objectForKey:@"camera.colorFlash"];
        cf.on = !v || [v boolValue];
        cf.onToggle = ^(BOOL on) { [CLDSettings.shared setBool:on forKey:@"camera.colorFlash"]; };
        [self addSection:CLDL(@"Лента и видео") rows:@[ [self groupRow:CLDL(@"Камера")], cf ]];
    }
    [self addSection:CLDL(@"Лента и видео") rows:@[
        [self groupRow:CLDL(@"Обложки")],
        [self fn:[self toggleRow:@"rectangle.roundedtop" title:CLDL(@"Обложки") subtitle:CLDL(@"обложки видео в профилях и списках") key:@"feature.roundCovers"]
             key:@"feature.roundCovers" options:@[
            [self groupRow:CLDL(@"Скругление")],
            [self valueRow:@"square.dashed" title:CLDL(@"Скругление") value:[NSString stringWithFormat:@"%ld pt", (long)lround([self coverRadius])] tap:^{
                [CLDSheet showSliderFrom:ws title:CLDL(@"Скругление обложек") min:4 max:24 step:1 value:[ws coverRadius]
                                  format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f pt", v]; }
                                onChange:^(float v) {
                    [CLDSettings.shared setObject:@(v) forKey:@"covers.radius"];
                    [CLDSettings.shared setBool:YES forKey:@"feature.roundCovers"];
                    [ws rebuild];
                }];
            }],
        ]],
        [self groupRow:CLDL(@"Экран")],
        [self toggleRow:@"circle.lefthalf.filled" title:CLDL(@"Антивыгорание") subtitle:CLDL(@"кнопки сдвигаются и тускнеют, пока не трогаешь экран") key:kFlagOLED],
    ]];

    // Приватность (2.1.5: one section — the ghost first, then the passwords, data protection, unsent messages)
    BOOL lockSet = CLDLockIsSet();
    BOOL appLocked = lockSet && [CLDSettings.shared boolForKey:@"privacy.lock"];
    NSMutableArray *privRows = [NSMutableArray array];
    [privRows addObjectsFromArray:@[
        [self groupRow:CLDL(@"Видимость")],
        [self fn:[self toggleRow:@"eye.slash" title:CLDL(@"Призрак") subtitle:[NSString stringWithFormat:@"Что скрывать · %@",[self ghostSummary]] key:@"feature.ghost"]
             key:@"feature.ghost" options:@[
            // 0.83 (owner: «режим призрака расширенней — выбирать, на что он действует»): each kind apart.
            [self groupRow:CLDL(@"Что скрыть")],
            [self valueRow:@"square.stack.3d.up" title:@"Быстрый выбор" value:@"Наборы" tap:^{ [ws utChooseGhostPreset]; }],
            [self valueRow:@"slider.horizontal.3" title:CLDL(@"Что скрыть") value:[self ghostSummary] tap:^{ [ws pickGhostKinds]; }],
        ]],
        [self groupRow:CLDL(@"Доступ и данные")],
        [self valueRow:@"lock.fill" title:CLDL(@"Пароль на TikTok") value:appLocked ? CLDL(@"включён") : (lockSet ? CLDL(@"только чаты") : CLDL(@"нет")) tap:^{ [ws editAppLock]; }],
        // 2.1.45 (owner): a chat's password is set from its long-press menu in «Входящие», no longer here
        [self toggleRow:@"hand.raised.fill" title:CLDL(@"Защита данных") subtitle:CLDL(@"TikTok не видит контакты, геопозицию и список приложений") key:@"privacy.protect"],
        [self toggleRow:@"trash.slash" title:CLDL(@"Отменённые сообщения") subtitle:CLDL(@"отменённые собеседником остаются в чате, полупрозрачные") key:@"feature.keepDeleted"],
    ]];
    // 2.1.48 (owner): the password can be opened with Face ID / Touch ID, when the phone has it
    if (lockSet && CLDLockBioAvailable()) [privRows insertObject:[self bioRow] atIndex:2];
    // 2.1.48 (owner: «лог автоматически присылается на сервер … можно вырубить в приватности, по умолчанию включено»);
    // 2.1.54: in «Диагностика», asked once at the first start (CLDReportConsent.m)
    CLDRowView *reportsRow = nil;
    if ([NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokServiceURL"]) {
        CLDRowView *rep = [[CLDRowView alloc] initWithSymbol:@"ladybug" title:CLDL(@"Отчёты о сбоях")
                                                    subtitle:CLDL(@"вылеты, зависания и нехватка памяти тихо уходят разработчику") trailing:CLDTrailingToggle];
        id v = [CLDSettings.shared objectForKey:@"privacy.autoReports"];
        rep.on = v ? [v boolValue] : YES;   // 2.1.61: as CLDAutoReportsOn (on until «Не отправлять»)
        NSString *last = [CLDSettings.shared objectForKey:@"reports.last"];
        if ([last isKindOfClass:NSString.class] && last.length)
            rep.subtitleOverride = [NSString stringWithFormat:CLDL(@"последний отчёт: %@"), last];
        rep.onToggle = ^(BOOL on) { [CLDSettings.shared setObject:@(on) forKey:@"privacy.autoReports"]; [CLDSettings.shared setBool:YES forKey:@"reports.asked"]; };
        rep.detail = CLDL(@"Когда UnityTok вылетает, зависает дольше полутора секунд, заметно тормозит или iOS предупреждает о нехватке памяти, мод отправляет короткий отчёт: версии, модель телефона, экран, расход памяти и последние строки журнала мода. Переписка и пароли в отчёт не попадают. Не больше 6 отчётов в день. Функция временная: её уберут, когда вылеты будут исправлены.");
        reportsRow = rep;
    }
    [self addSection:CLDL(@"Приватность") rows:privRows];

    [self addSection:CLDL(@"Оформление") rows:@[
        [self fn:[self toggleRow:@"camera.viewfinder" title:CLDL(@"Логотип на скриншотах")
                        subtitle:CLDL(@"в области Dynamic Island") key:@"settings.screenshotMark"]
             key:@"settings.screenshotMark" options:@[
            [self linkRow:@"photo" title:CLDL(@"Добавить на копию снимка")
                 subtitle:CLDL(@"выбрать из Фото и сохранить через «Поделиться»")
                 tap:^{ UTShareMarkedScreenshot(ws); }],
        ]],
    ]];
    if (CLDTheme.shared.winter) {
        [self addSection:CLDL(@"Оформление") rows:@[
            [self toggleRow:@"snowflake" title:CLDL(@"Новогодний снег") subtitle:CLDL(@"лёгкий снег поверх приложения") key:@"winter.snow"]
        ]];
    }

    // Анимация печати — 2.1.8 (owner: «анимация печати и скорость печати одна функция: нажимаешь «Анимация печати» и там
    // настраиваешь всё»): one row, its style and speed on its own page.
    [self addSection:CLDL(@"Оформление") rows:@[
        [self fn:[self linkRow:@"character.cursor.ibeam" title:CLDL(@"Анимация печати")
                      subtitle:[NSString stringWithFormat:@"%@ · %.2g×", [self nameIn:[self typingNames] at:[CLDSettings.shared integerForKey:@"typing.style"]], [self typingSpeed]] tap:nil]
             key:nil options:@[
        [self valueRow:@"character.cursor.ibeam" title:CLDL(@"Стиль") value:[self nameIn:[self typingNames] at:[CLDSettings.shared integerForKey:@"typing.style"]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Анимация печати") options:[ws typingNames] swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"typing.style"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"typing.style"];
                [ws rebuild];
            }];
        }],
        [self valueRow:@"speedometer" title:CLDL(@"Скорость") value:[NSString stringWithFormat:@"%.2g×", [ws typingSpeed]] tap:^{
            [CLDSheet showSliderFrom:ws title:CLDL(@"Скорость анимации") min:0.5 max:2.0 step:0.25 value:[ws typingSpeed]
                              format:^NSString *(float v) { return [NSString stringWithFormat:@"%.2g×", v]; }
                            onChange:^(float v) { [CLDSettings.shared setObject:@(v) forKey:@"typing.speed"]; [ws rebuild]; }];
        }],
        // 2.1.9 (owner, video 3): the thick drop-like caret and the dust when text is deleted.
        [self valueRow:@"trash" title:CLDL(@"Удаление") value:[self nameIn:[self typingDeleteNames] at:[self typingDeleteMode]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Удаление текста") options:[ws typingDeleteNames] swatches:nil
                             selected:[ws typingDeleteMode] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"typing.delete"];
                [ws rebuild];
            }];
        }],
        [self toggleRow:@"character.cursor.ibeam" title:CLDL(@"Толстая каретка") subtitle:CLDL(@"широкая, плавно перетекает при наборе и мягко мигает") key:@"typing.caret"],
        ]],
    ]];

    // Регион
    [self addSection:CLDL(@"Лента и видео") rows:@[
        [self groupRow:CLDL(@"Регион")],
        [self fn:[self toggleRow:@"antenna.radiowaves.left.and.right" title:CLDL(@"Регион") subtitle:CLDL(@"регион TikTok, оператор и часовой пояс · после перезапуска") key:@"feature.regionSpoof"] key:@"feature.regionSpoof" options:@[
        [self valueRow:@"globe" title:CLDL(@"Страна") value:[self regionName] tap:^{
            NSMutableArray *names = [NSMutableArray array];
            for (int i = 0; i < CLDRegionCount(); i++) [names addObject:CLDRegionNameAt(i)];
            if (!names.count) return;
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Страна") options:names swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"region.index"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"region.index"];
                [ws rebuild];
            }];
        }],
        ]],
    ]];

    // Огонёк (Streak 2, 0.90): only existing streaks; the boards are off (CLDStreakClosed → NO).
    CLDStreak *streak = CLDStreak.shared;
    if (CLDStreakClosed()) {
        if (!CLDFold(self.search.text ?: @"").length && !self.page) {
            if (!_tiles) _tiles = [NSMutableArray array];
            [_tiles addObject:CLDL(@"Огонёк")];
        }
    } else
    [self addSection:CLDL(@"Огонёк") rows:@[
        [self groupRow:CLDL(@"Продление")],
        [self toggleRow:@"flame" title:CLDL(@"Автоогонёк") subtitle:CLDL(@"сразу, как огонёк ждёт твоё сообщение") key:@"feature.streak"],
        [self valueRow:@"person.2.wave.2" title:CLDL(@"Кому продлевать")
                 value:[NSString stringWithFormat:CLDL(@"%lu из %lu"), (unsigned long)streak.consentCount, (unsigned long)streak.liveUIDs.count]
                   tap:^{ [ws showStreakPeople]; }],
        // 0.90: Streak 2 — a daily time (its own schedule, with catch-up when the app opens later).
        // 2.1.1 (owner: «выбор времени отправки как iOS-таймер (барабан), а не скучный переключатель; вариант «Любое
        // время»»): a wheel picker sheet with «Любое время» on top.
        [self valueRow:@"clock" title:CLDL(@"Время продления")
                 value:streak.anyTime ? CLDL(@"любое время") : [NSString stringWithFormat:@"%02ld:%02ld", (long)streak.scheduledHour, (long)streak.scheduledMinute] tap:^{
            [CLDTimeWheel showFrom:ws done:^{ [ws rebuild]; }];
        }],
        // 0.106 (owner: «добавь возможность свои стикеры для продления ставить»): text or one of your own stickers.
        [self valueRow:@"face.smiling.inverse" title:CLDL(@"Что отправлять") value:[self streakContentName] tap:^{ [ws pickStreakContent]; }],
        // 2.1.65 (owner: «автопрокачка огонька: все задания огонька выполняются автоматически; мод сам отправляет друзьям разные
        // сообщения, если функция включена»): only to the people in «Кому продлевать», only where a streak already runs
        ({
            CLDRowView *lv = [self toggleRow:@"chart.line.uptrend.xyaxis" title:CLDL(@"Автопрокачка огонька") subtitle:CLDL(@"сам выполняет задания питомца на сегодня") key:@"streak.levelUp"];
            lv.detail = CLDL(@"Раз в день мод смотрит задания питомца огонька у каждого, кто отмечен в «Кому продлевать» и с кем уже идёт огонёк, и выполняет со своей стороны то, что может: сообщение и стикер. Задания с видео, фото или голосом остаются тебе (они видны в журнале). Другим людям ничего не уходит.");
            lv;
        }),
        // 2.1.48 (owner: «в авто огоньке убери надпись «текст»: текст вписываешь, когда выбираешь вместо стикеров текст»): the text
        // is typed in the picker, on its «Аа» tile.
        // 0.98 (owner): a short test message to everyone with a streak — asks first, then one by one.
        [self groupRow:CLDL(@"Ручная отправка и журнал")],
        [self linkRow:@"paperplane" title:CLDL(@"Отправить сейчас") subtitle:CLDL(@"всем, с кем огонёк — проверить, что продление работает")
                  tap:^{ [CLDStreak.shared sendTestMessageFrom:ws]; }],
        // 0.91: journal + the log collector in one place (owner: «добавь собиратель логов»).
        [self valueRow:@"list.bullet.rectangle" title:CLDL(@"Журнал и логи")
                 value:[NSString stringWithFormat:@"%lu", (unsigned long)streak.journalLines.count]
                   tap:^{ [ws showStreakJournal]; }],
    ]];

    // Аватар
    // 2.1.6: «Форма аватара» is a function with its own page (the shape, banners, the spin); the frame stays a row of
    // the section. The outline colour row is gone with the outline itself (removed in 2.1.4).
    [self addSection:CLDL(@"Профиль") rows:@[
        [self groupRow:CLDL(@"Аватар")],
        [self fn:[self toggleRow:@"person.crop.circle" title:CLDL(@"Форма аватара") subtitle:CLDL(@"у всех аватарок — только на этом устройстве") key:kFlagAvatarShape]
             key:kFlagAvatarShape options:@[
            [self groupRow:CLDL(@"Форма")],
            [self avatarPreviewRow],
            [self shapeTilesRow],
            [self toggleRow:@"photo.artframe" title:CLDL(@"Форма у баннеров") subtitle:CLDL(@"фон шапки профиля тоже в форме аватара") key:@"avatar.banners"],
            [self groupRow:CLDL(@"Вращение")],
            [self toggleRow:@"arrow.triangle.2.circlepath" title:CLDL(@"Вращение формы") subtitle:CLDL(@"крутится форма и кольцо истории, не сама картинка") key:@"avatar.spin"],
            [self valueRow:@"speedometer" title:CLDL(@"Скорость вращения") value:[NSString stringWithFormat:CLDL(@"%.0f с на оборот"), [self spinSeconds]] tap:^{
                [CLDSheet showSliderFrom:ws title:CLDL(@"Секунд на оборот") min:2 max:30 step:1 value:(float)[ws spinSeconds]
                                  format:^NSString *(float v) { return [NSString stringWithFormat:CLDL(@"%.0f с"), v]; }
                                onChange:^(float v) { [CLDSettings.shared setObject:@(v) forKey:@"avatar.spinSpeed"]; [ws rebuild]; }];
            }],
        ]],
    ]];

    // Иконка приложения
    [self addSection:CLDL(@"Оформление") rows:@[
        [self groupRow:CLDL(@"Иконка приложения")],
        [self iconTilesRow],
        [self linkRow:@"photo.on.rectangle" title:CLDL(@"Своё изображение") subtitle:CLDL(@"ярлык на экран «Домой» с твоей картинкой")
                  tap:^{ [ws pickCustomIconImage]; }],
    ]];

    // Шрифт — выбор семейства/размера сам включает глобальный шрифт.
    [self addSection:CLDL(@"Оформление") rows:@[
        [self groupRow:CLDL(@"Шрифт")],
        [self fn:[self fontToggleRow] key:kFlagGlobalFont options:@[
        [self fontPreviewRow],
        [self fontTilesRow],
        [self valueRow:@"textformat.size" title:CLDL(@"Размер") value:[NSString stringWithFormat:@"%ld%%", (long)[self fontScalePct]] tap:^{
            [CLDSheet showSliderFrom:ws title:CLDL(@"Размер шрифта") min:80 max:150 step:5 value:[ws fontScalePct]
                              format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f%%", v]; }
                            onChange:^(float v) {
                // Only save: a restart prompt presented from this closing sheet raced its
                // dismissal. The «Перезагрузить» row applies it.
                [CLDSettings.shared setInteger:lroundf(v) forKey:@"font.scalePct"];
                [NSObject cancelPreviousPerformRequestsWithTarget:ws selector:@selector(rebuild) object:nil];
                [ws performSelector:@selector(rebuild) withObject:nil afterDelay:.12];
                [CLDSettings.shared setBool:YES forKey:kFlagGlobalFont];
            }];
        }],
        [self valueRow:@"face.smiling" title:CLDL(@"Шрифт эмодзи") value:[self emojiName] tap:^{ [ws pickEmojiFont]; }],
        [self linkRow:@"square.and.arrow.down" title:CLDL(@"Импорт шрифта") subtitle:CLDL(@".ttf / .otf из Файлов")
                  tap:^{ [ws importFont]; }],
        [self linkRow:@"arrow.clockwise" title:CLDL(@"Перезагрузить") subtitle:CLDL(@"закрыть TikTok, чтобы применить шрифт")
                  tap:^{ [ws relaunchApp]; }],
        ]],
    ]];

    CLDRowView *pro = [self toggleRow:@"speedometer" title:@"ProMotion · 120 Гц" subtitle:CLDL(@"принудительно 120 кадров в секунду · после перезапуска") key:@"fun.proMotion"];
    CLDRowView *dots = [self toggleRow:@"car.fill" title:CLDL(@"Против укачивания") subtitle:CLDL(@"точки по краям двигаются вместе с машиной, как на iPhone") key:@"fun.motionCues"];
    // 0.93 (owner: «скрытие интерфейса: Tako, разделы верхнего таббара, не ломая интерфейс; превью с анимацией»).
    CLDRowView *takoRow = [self toggleRow:@"sparkle.magnifyingglass" title:CLDL(@"Скрыть Tako") subtitle:CLDL(@"кнопка ИИ-помощника в ленте") key:@"hide.tako"];
    takoRow.preview = CLDTakoPreview();
    NSArray *hiddenTabs = [CLDSettings.shared objectForKey:@"hide.topTabs"];
    NSUInteger nHidden = [hiddenTabs isKindOfClass:NSArray.class] ? hiddenTabs.count : 0;
    CLDRowView *tabsRow = [self valueRow:@"rectangle.split.3x1" title:CLDL(@"Вкладки сверху")
                                   value:nHidden ? [NSString stringWithFormat:CLDL(@"скрыто %lu"), (unsigned long)nHidden] : CLDL(@"все")
                                     tap:^{ [ws showTopTabsPicker]; }];
    tabsRow.preview = CLDTopTabsPreview();
    CLDRowView *newTabs = [self toggleRow:@"capsule" title:CLDL(@"Новые вкладки сверху") subtitle:CLDL(@"вкладки ленты на капсуле с бегущей подсветкой") key:@"topTabs.new"];
    [self addSection:CLDL(@"Оформление") rows:@[ [self groupRow:CLDL(@"Скрытие интерфейса")], takoRow, tabsRow, newTabs,
        [self groupRow:@"Кнопки ленты"],
        [self toggleRow:@"eye" title:@"Кнопка «Простой экран»" subtitle:@"Глаз скрывает интерфейс до повторного нажатия, даже при смене ролика." key:@"ut.eye"],
        [self toggleRow:@"eye.slash" title:@"Скрыть лайк" subtitle:@"На видео" key:@"ut.hideLike"],
        [self toggleRow:@"eye.slash" title:@"Скрыть комментарии" subtitle:@"На видео" key:@"ut.hideComment"],
        [self toggleRow:@"eye.slash" title:@"Скрыть избранное" subtitle:@"На видео" key:@"ut.hideCollect"],
        [self toggleRow:@"arrow.2.squarepath" title:@"Быстрый репост" subtitle:@"Отдельная кнопка в ленте" key:@"feed.quickRepost"],
        [self toggleRow:@"eye.slash" title:@"Скрыть поделиться" subtitle:@"На видео" key:@"ut.hideShare"],
        [self toggleRow:@"eye.slash" title:@"Скрыть аватар" subtitle:@"На видео" key:@"ut.hideAvatar"] ]];

    // 2.1.1 (owner): the «Анимации» section is gone; one switch is left — «Желейные кнопки» (in «Развлечения»).
    CLDRowView *fxPress = [self toggleRow:@"hand.tap" title:CLDL(@"Желейные кнопки") subtitle:CLDL(@"любая кнопка мягко пружинит, как желе") key:@"fx.press"];
    fxPress.preview = CLDMotionFXPreview(0);

    CLDRowView *screamToggle = [self toggleRow:@"exclamationmark.triangle.fill" title:CLDL(@"Скримеры")
                                      subtitle:CLDL(@"в случайный момент появляется страшная картинка со звуком") key:@"fun.screamer"];
    // 2.1.22 (owner: «там фотки скримера и аварийки убери»): no picture in the row.
    CLDRowView *screamRow = [self fn:screamToggle key:@"fun.screamer" options:@[
        [self groupRow:CLDL(@"Скримеры")],
        [self linkRow:@"play.circle" title:CLDL(@"Показать сейчас") subtitle:CLDL(@"предпросмотр: так он и выскочит") tap:^{ CLDScreamerShowNow(); }],
        [self linkRow:@"photo" title:CLDL(@"Своя картинка") subtitle:CLDScreamerHasImage() ? CLDL(@"своя") : CLDL(@"Кошмар")
                  tap:^{ CLDPickPhoto(ws, ^(UIImage *img) { if (img) CLDScreamerSaveImage(img); [ws rebuild]; }); }],
        [self linkRow:@"speaker.wave.3" title:CLDL(@"Свой звук") subtitle:CLDScreamerHasSound() ? CLDL(@"свой") : CLDL(@"звук по умолчанию")
                  tap:^{ CLDScreamerPickSound(ws, ^(__unused NSString *st) { [ws rebuild]; }); }],
        [self linkRow:@"arrow.counterclockwise" title:CLDL(@"Восстановить скример") subtitle:CLDL(@"картинка и звук по умолчанию")
                  tap:^{ CLDScreamerReset(); [ws rebuild]; }],
    ]];

    // 2.1.48 (owner: «добавь частицы: снег, листья, дождь, своя картинка, которые плавно падают в профиле/чатах»)
    NSArray *particleKinds = @[CLDL(@"Снег"), CLDL(@"Листья"), CLDL(@"Дождь"), CLDL(@"Своя картинка")];
    NSInteger particleAt = MAX(1, MIN(4, [CLDSettings.shared integerForKey:@"particles.kind"]));
    CLDRowView *particlesRow = [self valueRow:@"snowflake" title:CLDL(@"Эффект") value:particleKinds[(NSUInteger)particleAt-1] tap:^{
        [CLDSheet showOptionsFrom:ws title:CLDL(@"Частицы") options:particleKinds swatches:nil selected:particleAt-1 onPick:^(NSInteger idx) {
            NSInteger i = idx + 1;
            void (^set)(void) = ^{ [CLDSettings.shared setInteger:i forKey:@"particles.kind"]; [ws rebuild]; };
            if (i == 4) CLDPickPhoto(ws, ^(UIImage *img) { if (img) CLDParticleSaveImage(img); if (img || CLDParticleHasOwn()) set(); });
            else set();
        }];
    }];
    if (particleAt) {   // 2.1.54: «Везде», the density and the speed
        CLDSegments *where = [[CLDSegments alloc] initWithLabels:@[CLDL(@"Профиль и чаты"), CLDL(@"Профиль"), CLDL(@"Чаты"), CLDL(@"Везде")]
                                                          chosen:MAX(0, MIN(3, [CLDSettings.shared integerForKey:@"particles.where"]))];
        where.onPick = ^(NSInteger i) { [CLDSettings.shared setInteger:i forKey:@"particles.where"]; };
        particlesRow.below = [[CLDTuneBox alloc] initWithChoice:where sliders:@[
            @[CLDL(@"Плотность"), @"particles.density", @0.25, @3, @"×%.2f"],
            @[CLDL(@"Скорость"), @"particles.speed", @0.3, @3, @"×%.2f"],
        ]];
    }

    // 2.1.22 (owner: «переименуй его в Смифно, убери смайлики; какого хуя антиукачивание в смехуятинке, моушен блюр тоже не
    // там должен быть, удалить репосты, анимация лайка, про моушен, желейные кнопки»): only the jokes stay in «Смифно»; the
    // motion settings go to «Оформление → Движение», deleting reposts to «Функции → Репосты».
    NSMutableArray *motionRows=[NSMutableArray arrayWithArray:@[
        [self groupRow:CLDL(@"Движение")],
        [self toggleRow:@"wind" title:@"Парение карточек" subtitle:@"Лёгкое движение карточек сетки" key:@"settings.floatCards"],
        [self toggleRow:@"network" title:@"Задержка сети" subtitle:@"Время ответа сайта TikTok по HTTPS · обновляется раз в 30 с" key:@"ut.ping"],
    ]];
    if(!nothingUI)[motionRows addObjectsFromArray:@[
        [self fn:[self linkRow:@"circle.hexagongrid.fill" title:@"Фон настроек" subtitle:@"Форма, оттенок и размер" tap:^{}] key:nil options:@[
        [self toggleRow:@"eye.slash" title:@"Скрыть фигуры" subtitle:@"В настройках" key:@"ut.noShapes"],
        [self choiceRow:@"star" title:@"Форма" key:@"ut.shape" labels:@[@"Авто",@"Цветок",@"Круг",@"Звезда"]],
        [self choiceRow:@"paintpalette" title:@"Оттенок" key:@"ut.tint" labels:@[@"Акцент",@"Мята",@"Сирень",@"Персик"]],
        [self choiceRow:@"arrow.up.left.and.arrow.down.right" title:@"Размер" key:@"ut.size" labels:@[@"Авто",@"Меньше",@"Больше"]],
        [self valueRow:@"arrow.uturn.backward" title:@"Вернуть фон темы" value:@"" tap:^{
            for(NSString *k in @[@"ut.noShapes",@"ut.shape",@"ut.tint",@"ut.size"])[CLDSettings.shared setInteger:0 forKey:k];
            [ws rebuild];
        }]]],
        [self toggleRow:@"rotate.right" title:CLDL(@"Вращение фигур") subtitle:CLDL(@"один оборот за 18 секунд") key:@"settings.spinChips"],
    ]];
    [motionRows addObjectsFromArray:@[
        [self fn:[self linkRow:@"waveform.path" title:@"Анимации интерфейса" subtitle:@"Стиль и темп переходов" tap:^{}] key:nil options:@[
        [self choiceRow:@"waveform.path" title:@"Стиль" key:@"settings.motionStyle" labels:@[@"Пружина",@"Плавно",@"Выкл"]],
        [self choiceRow:@"speedometer" title:@"Темп анимаций" key:@"settings.motionRate" labels:@[@"Обычный",@"Быстрый",@"Медленный"]],
        ]],
    ]];
    if(!nothingUI)[motionRows addObjectsFromArray:@[
        [self toggleRow:@"rectangle.expand.vertical" title:CLDL(@"Раскрытие карточек") subtitle:@"Material Expressive · NewYear UI" key:@"settings.expandCards"],
    ]];
    [motionRows addObjectsFromArray:@[
        [self toggleRow:@"wave.3.right" title:CLDL(@"Волна интерфейса от нажатий") subtitle:CLDL(@"в цвет акцента") key:@"settings.touchWave"],
        [self fn:[self toggleRow:@"hand.tap" title:CLDL(@"Тактильная отдача") subtitle:CLDL(@"вибрация переключателей") key:@"settings.hapticsEnabled"]
             key:@"settings.hapticsEnabled" options:@[
            [self valueRow:@"waveform" title:CLDL(@"Сила") value:@[@"Лёгкая", @"Средняя", @"Сильная"][MAX(1, UTOption(@"settings.haptics",1,3))-1] tap:^{
                [CLDSheet showOptionsFrom:ws title:@"Сила отдачи" options:@[@"Лёгкая", @"Средняя", @"Сильная"] swatches:nil
                    selected:MAX(1, UTOption(@"settings.haptics",1,3))-1 onPick:^(NSInteger i){
                        [CLDSettings.shared setInteger:i+1 forKey:@"settings.haptics"];
                        if ([CLDSettings.shared boolForKey:@"settings.hapticsEnabled"])
                            [[[UIImpactFeedbackGenerator alloc] initWithStyle:(UIImpactFeedbackStyle)i] impactOccurred];
                        [ws rebuild];
                    }];
            }],
        ]],
        [self valueRow:@"rectangle.roundedtop" title:CLDL(@"Скругление интерфейса") value:[self nameIn:@[@"Прямые", @"Малые", @"Стандарт", @"Большие"] at:[CLDSettings.shared integerForKey:@"settings.radius"]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Углы меню и комментариев") options:@[@"Прямые", @"Малые", @"Стандарт", @"Большие"] swatches:nil selected:[CLDSettings.shared integerForKey:@"settings.radius"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"settings.radius"]; [ws rebuild];
            }];
        }],
        [self toggleRow:@"lightbulb" title:CLDL(@"Гирлянда огоньков") subtitle:CLDL(@"сколько огоньков уже продлено") key:@"winter.garland"],
        [self toggleRow:@"speedometer" title:CLDL(@"Режим производительности") subtitle:CLDL(@"отключает эффекты и переходы, сохраняя видео") key:@"perf.mode"],
        fxPress,
        [self valueRow:@"heart.fill" title:CLDL(@"Анимация лайка") value:[self nameIn:@[CLDL(@"Печенье"), CLDL(@"Летит в кнопку"), CLDL(@"Новогодний"), CLDL(@"TikTok")] at:[CLDSettings.shared integerForKey:@"like.anim"]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Анимация лайка") options:@[CLDL(@"Печенье — сердце в кнопке становится печеньем"), CLDL(@"Летит в кнопку — двойной тап, сердце летит к лайку"), CLDL(@"Новогодний — снежинки вокруг сердца"), @"TikTok"] swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"like.anim"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"like.anim"];
                [ws rebuild];
            }];
        }],
        [self fn:[self toggleRow:@"wind" title:CLDL(@"Моушен блюр") subtitle:@"Размытие при прокрутке" key:@"fun.motionBlur"] key:@"fun.motionBlur" options:@[
            [self choiceRow:@"drop" title:@"Интенсивность" key:@"fun.blurStrength" labels:@[@"Обычная",@"Лёгкая",@"Сильная"]],
            [self choiceRow:@"timer" title:@"Затухание" key:@"fun.blurDecay" labels:@[@"Плавное",@"Быстрое",@"Долгое"]]
        ]],
        [self fn:[self toggleRow:@"cube" title:CLDL(@"Анимация загрузки")
                 subtitle:CLDL(@"Кольцо, волна или плавная смена фигур") key:@"loader.unitytok"] key:@"loader.unitytok" options:@[
            [self choiceRow:@"circle.dashed" title:@"Индикатор" key:@"loader.style" labels:@[@"Кольцо",@"Волна",@"Фигура"]],
            [self utLoaderSample]
        ]],
        pro, dots,
    ]];
    [self addSection:CLDL(@"Оформление") rows:motionRows];
    [self addSection:CLDL(@"Профиль") rows:@[
        [self groupRow:CLDL(@"Репосты")],
        [self linkRow:@"arrow.2.squarepath" title:CLDL(@"Удалить репосты") subtitle:CLDL(@"по очереди, с двойным подтверждением; можно остановить")
                  tap:^{ CLDDeleteAllReposts(ws); }],
    ]];
    [self addSection:CLDL(@"Развлечения") rows:@[
        [self groupRow:CLDL(@"Эффекты и юники")],
        [self toggleRow:@"sparkles" title:CLDL(@"Невесомость") subtitle:CLDL(@"встряхни — интерфейс поплывёт, ещё раз — вернётся") key:@"fun.zeroG"],
        [self fn:[self toggleRow:@"hare" title:CLDL(@"Юники") subtitle:CLDL(@"прыгают по экрану, прячутся, когда печатаешь") key:@"feature.konata"] key:@"feature.konata" options:@[
        [self linkRow:@"slider.horizontal.3" title:CLDL(@"Настройки юников") subtitle:CLDL(@"сколько, где ходят, касания, размер, звук, картинка")
                  tap:^{ CLDKonataShowSettings(ws); }],
        ]],
        [self toggleRow:@"tortoise" title:CLDL(@"Лаги") subtitle:CLDL(@"бешеные лаги, только в «Рекомендациях»") key:@"fun.lags"],
        [self fn:[self toggleRow:@"snowflake" title:CLDL(@"Частицы") subtitle:CLDL(@"эффект, область, плотность и скорость") key:@"particles.enabled"]
             key:@"particles.enabled" options:@[particlesRow]],
        screamRow,
    ]];


    if ([self.page isEqualToString:CLDL(@"Что нового")]) {
        [self addReleaseHistory];
    } else {
        [self addSection:CLDL(@"Что нового") rows:@[
            [self groupRow:[@"UnityTok " stringByAppendingString:CLDVersionString()]],
        ]];
    }

    [self addSection:CLDL(@"Разделы") rows:@[
        // 2.1.7 (owner: «добавь встроенный редактор A/B-флагов»): its own row (it was only inside «Дополнительно»).
        [self groupRow:CLDL(@"Инструменты")],
        [self linkRow:@"flag.2.crossed" title:CLDL(@"Флаги TikTok") subtitle:CLDL(@"редактор A/B-флагов: скрытые функции TikTok") tap:^{ CLDShowFlagsEditor(ws); }],
        [self linkRow:@"ellipsis.circle" title:CLDL(@"Журнал и отчёт") subtitle:CLDL(@"логи для разработчика") tap:^{ [ws showMore]; }],
    ]];
    if (reportsRow) [self addSection:CLDL(@"Разделы") rows:@[ reportsRow ]];
    // 2.1.62 (owner: «сделай возможность в моде прямо баг отправлять, с фото, на сервер»)
    if ([NSBundle.mainBundle objectForInfoDictionaryKey:@"UnityTokServiceURL"]) {
        CLDRowView *bug = [self linkRow:@"ladybug.fill" title:CLDL(@"Сообщить о баге") subtitle:CLDL(@"текст и фото уйдут разработчику") tap:^{ [ws reportBug]; }];
        bug.detail = CLDL(@"Опиши, что случилось и где, и приложи фото: снимок экрана под меню или картинку из галереи. Отчёт сразу уходит разработчику. До пяти отчётов в день.");
        [self addSection:CLDL(@"Разделы") rows:@[ bug ]];
    }

    CLDRowView *exp = [self linkRow:@"square.and.arrow.up" title:CLDL(@"Экспорт") subtitle:CLDL(@"все настройки мода в файл JSON") tap:^{ [ws exportSettings]; }];
    exp.detail = CLDL(@"Сохраняет все настройки мода в файл unitytok-settings.json — его можно отправить себе или другу и загрузить через «Импорт настроек».");
    CLDRowView *imp = [self linkRow:@"square.and.arrow.down" title:CLDL(@"Импорт") subtitle:CLDL(@"загрузить из файла JSON") tap:^{ [ws importSettings]; }];
    imp.detail = CLDL(@"Загружает настройки из файла unitytok-settings.json. Текущие настройки с теми же названиями заменятся. Шрифт и таббар — после перезапуска.");
    CLDRowView *license = [self linkRow:@"doc.text" title:@"Лицензия UnityTok"
        subtitle:@"UnityTok · Сведения об исходном коде и условиях использования" tap:^{ [ws showUnityTokLicense]; }];
    CLDRowView *telegram = [self toggleRow:@"paperplane.fill" title:CLDL(@"Кнопка Telegram")
        subtitle:CLDL(@"рядом со входом в настройки UnityTok") key:@"settings.telegramEntry"];
    [self addSection:CLDL(@"Настройки мода") rows:@[[self groupRow:CLDL(@"Перенос настроек")], exp, imp, [self groupRow:@"О проекте"], telegram, license]];
    if (self.utGroups.count) {
        NSDictionary *merge = @{CLDL(@"Регион"):CLDL(@"Лента"), CLDL(@"Камера"):CLDL(@"Видео"),
            CLDL(@"Обложки"):CLDL(@"Видео"), CLDL(@"Экран"):CLDL(@"Видео"),
            CLDL(@"Язык"):CLDL(@"Вид"), CLDL(@"Шрифт"):CLDL(@"Вид"),
            CLDL(@"Скрытие интерфейса"):CLDL(@"Вид"), CLDL(@"Репосты"):CLDL(@"Вид профиля")};
        NSMutableArray *sorted = [NSMutableArray array];
        NSMutableDictionary *groups = [NSMutableDictionary dictionary];
        NSMutableArray *current = nil;
        for (CLDRowView *row in self.utGroups) {
            if (row.tag == kGroupTag) {
                NSString *name = merge[row.titleText] ?: row.titleText;
                current = groups[name];
                if (!current) {
                    current = [NSMutableArray arrayWithObject:[self groupRow:name]];
                    groups[name] = current;
                    [sorted addObject:current];
                }
            } else [current addObject:row];
        }
        NSMutableArray *flat = [NSMutableArray array];
        for (NSArray *group in sorted) [flat addObjectsFromArray:group];
        [self addGroupedRows:flat];
    }
    self.utGroups = nil;
    if (!self.page && !CLDFold(self.search.text ?: @"").length) [self addTiles];
    if (!self.page && !CLDFold(self.search.text ?: @"").length) {   // 2.1.4: pinned functions, above everything
        UIView *pins = [self pinnedArea];
        if (pins) [self.stack insertArrangedSubview:pins atIndex:MIN(self.stack.arrangedSubviews.count,1+(UTOrderedKeys(_utQuickCatalog).count+1)/2)];
    }
    if (!self.utFunction && !CLDFold(self.search.text ?: @"").length) [self.stack addArrangedSubview:[self signatureFooter]];
    [self applySearch];   // a rebuild while searching keeps the filter
}

- (void)addReleaseHistory {
    BOOL modern=CLDTheme.shared.design==CLDDesignExpressive;
    NSString *path = [NSBundle.mainBundle pathForResource:@"ut_changelog" ofType:@"md"];
    NSString *changes = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
    CLDTheme *theme = CLDTheme.shared;
    UIStackView *history = [UIStackView new];
    history.axis = UILayoutConstraintAxisVertical;
    history.spacing = modern?6:10;
    history.tintColor=theme.accentBright;
    if(modern){
        UILabel *headline=[UILabel new];
        headline.text=@"История версий";
        headline.font=[theme displayFontOfSize:23 weight:UIFontWeightBold];
        headline.textColor=theme.textPrimary;
        [self.stack addArrangedSubview:headline];
    }
    NSArray *blocks = [[changes stringByReplacingOccurrencesOfString:@"\n## " withString:@"\n# "] componentsSeparatedByString:@"# "];
    for (NSString *block in blocks) {
        NSArray *lines = [block componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet];
        NSString *name = lines.firstObject;
        if (![name hasPrefix:@"UnityTok "]) continue;
        NSMutableArray *notes = [NSMutableArray array];
        NSArray *categories=@[@"Добавлено",@"Исправлено",@"Удалено"];
        for (NSString *raw in lines) {
            NSString *line=[raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if ([categories containsObject:line]) [notes addObject:line];
            else if ([line hasPrefix:@"- "]) [notes addObject:[@"• " stringByAppendingString:[line substringFromIndex:2]]];
        }
        BOOL open = history.arrangedSubviews.count == 0;
        UILabel *body = [UILabel new];
        body.numberOfLines = 0;
        body.font = [theme bodyFontOfSize:15 weight:UIFontWeightRegular];
        body.textColor = theme.textPrimary;
        NSMutableAttributedString *report=[NSMutableAttributedString new];
        for (NSString *entry in notes) {
            BOOL heading=[categories containsObject:entry];
            if (report.length) [report appendAttributedString:[[NSAttributedString alloc] initWithString:heading?@"\n\n":@"\n"]];
            [report appendAttributedString:[[NSAttributedString alloc] initWithString:entry attributes:@{
                NSFontAttributeName:heading?[theme displayFontOfSize:17 weight:UIFontWeightBold]:body.font,
                NSForegroundColorAttributeName:heading?theme.accentBright:theme.textPrimary}]];
        }
        if(report.length){
            NSRegularExpression *paths=[NSRegularExpression regularExpressionWithPattern:@"\\[[^\\]\\n]+\\]" options:0 error:nil];
            UIColor *ink=theme.design==CLDDesignNothing?theme.nothingRed:theme.accentBright;
            for(NSTextCheckingResult *hit in [paths matchesInString:report.string options:0 range:NSMakeRange(0,report.length)])
                [report addAttributes:@{NSForegroundColorAttributeName:ink,NSBackgroundColorAttributeName:[ink colorWithAlphaComponent:.13]} range:hit.range];
        }
        if(modern && report.length){
            NSMutableParagraphStyle *format=[NSMutableParagraphStyle new];
            format.lineSpacing=3;format.paragraphSpacing=5;
            [report addAttribute:NSParagraphStyleAttributeName value:format range:NSMakeRange(0,report.length)];
        }
        if(open)body.attributedText=report;
        body.hidden = !open;
        UIButton *header = [UIButton buttonWithType:UIButtonTypeSystem];
        header.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        header.titleLabel.font = [theme displayFontOfSize:17 weight:UIFontWeightSemibold];
        header.titleLabel.adjustsFontSizeToFitWidth = YES;
        [header setTitleColor:theme.textPrimary forState:UIControlStateNormal];
        header.tintColor = theme.accentBright;
        [header setTitle:[@"   " stringByAppendingString:name] forState:UIControlStateNormal];
        [header setImage:[UIImage systemImageNamed:open ? @"chevron.down" : @"chevron.right"] forState:UIControlStateNormal];
        header.accessibilityValue = open ? @"Раскрыто" : @"Свернуто";
        [header.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        __weak UIButton *weakHeader = header;
        __weak UILabel *weakBody = body;
        [header addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
            BOOL show = weakBody.hidden;
            if(show && !weakBody.attributedText.length)weakBody.attributedText=report;
            [weakHeader setImage:[UIImage systemImageNamed:show ? @"chevron.down" : @"chevron.right"] forState:UIControlStateNormal];
            if(modern){
                weakHeader.backgroundColor=show?theme.accentPillBg:UIColor.clearColor;
                weakHeader.tintColor=show?theme.accentPillFg:theme.accentBright;
                [weakHeader setTitleColor:show?theme.accentPillFg:theme.textPrimary forState:UIControlStateNormal];
            }
            weakHeader.accessibilityValue = show ? @"Раскрыто" : @"Свернуто";
            [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:0.2 animations:^{
                weakBody.hidden = !show;
                [weakHeader.superview.superview layoutIfNeeded];
            }];
        }] forControlEvents:UIControlEventTouchUpInside];
        UIStackView *card = [[UIStackView alloc] initWithArrangedSubviews:@[header,body]];
        card.axis = UILayoutConstraintAxisVertical;
        card.spacing = 10;
        card.layoutMarginsRelativeArrangement = YES;
        card.layoutMargins = UIEdgeInsetsMake(8,16,12,16);
        card.layer.cornerRadius = UTCornerRadius(18);
        card.layer.cornerCurve = kCACornerCurveContinuous;
        card.backgroundColor = [theme.surface colorWithAlphaComponent:.88];
        if(modern){
            card.backgroundColor=UTPanelTone(open?.20:.09);
            card.layer.cornerRadius=open?28:20;card.spacing=14;
            card.layoutMargins=UIEdgeInsetsMake(7,12,open?18:7,12);
            header.backgroundColor=open?theme.accentPillBg:UIColor.clearColor;
            header.tintColor=open?theme.accentPillFg:theme.accentBright;
            [header setTitleColor:open?theme.accentPillFg:theme.textPrimary forState:UIControlStateNormal];
            header.layer.cornerRadius=22;header.layer.cornerCurve=kCACornerCurveContinuous;
            header.contentEdgeInsets=UIEdgeInsetsMake(10,14,10,14);
            header.titleLabel.font=[theme displayFontOfSize:open?18:16 weight:UIFontWeightBold];
            header.semanticContentAttribute=UISemanticContentAttributeForceRightToLeft;
            header.contentHorizontalAlignment=UIControlContentHorizontalAlignmentFill;
            header.imageView.contentMode=UIViewContentModeScaleAspectFit;
            [header.imageView setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            header.titleLabel.textAlignment=NSTextAlignmentLeft;
            [header setTitle:[name stringByReplacingOccurrencesOfString:@"UnityTok " withString:open?@"Сейчас   ·   ":@"Версия  "] forState:UIControlStateNormal];
            if(open && theme.design!=CLDDesignNothing)UTAddWave(card,[theme.accentBright colorWithAlphaComponent:.58]);
        }
        [history addArrangedSubview:card];
    }
    if (history.arrangedSubviews.count) [self.stack addArrangedSubview:history];
}

- (void)showUnityTokLicense {
    [self utReadPage:@"Лицензия UnityTok"];

}

- (UIView *)signatureFooter {
    CLDTheme *t = CLDTheme.shared;
    UILabel *l = [UILabel new];
    l.numberOfLines = 0;
    l.textAlignment = NSTextAlignmentCenter;
    l.font = [t bodyFontOfSize:11 weight:UIFontWeightMedium];
    l.textColor = t.textMuted;
    l.text = @"UnityTok — независимая изменённая версия.\nСпасибо автору исходной базы.";
    return l;
}

#pragma mark - Поиск функций

// Typing the first letter swaps the tiles for every section's rows (and back when cleared).
// 2.1.67 (owner: «оптимизируй поиск в меню мода»): typing waits 0.12 s for the next letter, so a fast word filters once,
// not on every letter; each row's folded text is made once; only rows whose state changes are touched.
- (void)searchChanged {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(searchSettled) object:nil];
    [self performSelector:@selector(searchSettled) withObject:nil afterDelay:0.12];
}
- (void)searchSettled {
    BOOL now = CLDFold(self.search.text ?: @"").length > 0;
    if (now != _wasSearching) {
        _wasSearching = now;
        BOOL anim = _animateRebuilds;
        _animateRebuilds = NO;   // no crossfade snapshot of the whole menu on the first letter
        [self rebuild];
        _animateRebuilds = anim;
        [self.scroll setContentOffset:CGPointMake(0, -self.scroll.adjustedContentInset.top) animated:NO];
        return;
    }
    [self applySearch];
    [self.scroll setContentOffset:CGPointMake(0, -self.scroll.adjustedContentInset.top) animated:NO];
}
- (void)searchDone { [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(searchSettled) object:nil]; [self searchSettled]; [self.search resignFirstResponder]; }

static NSString *CLDFold(NSString *s) {
    return [[s.lowercaseString stringByReplacingOccurrencesOfString:@"ё" withString:@"е"]
            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

static const void *kFoldedKey = &kFoldedKey;
// A row's (or a section title's) text for the search, folded once.
static NSString *CLDFoldedOf(UIView *v) {
    NSString *f = objc_getAssociatedObject(v, kFoldedKey);
    if (f) return f;
    if ([v isKindOfClass:CLDRowView.class]) {
        CLDRowView *row = (CLDRowView *)v;
        f = CLDFold([NSString stringWithFormat:@"%@\n%@\n%@", row.titleText ?: @"", row.subtitleText ?: @"", row.detail ?: @""]);
    } else f = CLDFold(v.accessibilityLabel ?: @"");
    objc_setAssociatedObject(v, kFoldedKey, f, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return f;
}
// Every word of the query somewhere in the text, in any order («скачать видео» finds «Видео: скачать без знака»).
static BOOL CLDHasWords(NSString *text, NSArray<NSString *> *words) {
    for (NSString *w in words) if (w.length && ![text containsString:w]) return NO;
    return YES;
}
static void CLDSetHidden(UIView *v, BOOL hidden) { if (v.hidden != hidden) v.hidden = hidden; }

// Rows whose title, subtitle or description has the text stay, and so do whole sections whose
// title has it; everything else (cards, titles, the header) is hidden while searching.
- (void)applySearch {
    NSString *q = CLDFold(self.search.text ?: @"");
    NSArray<NSString *> *words = [q componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    BOOL m3 = (CLDTheme.shared.design == CLDDesignWinter || CLDTheme.shared.design == CLDDesignExpressive);
    __block BOOL sectionHit = NO;
    __block NSUInteger found = 0;
    [UIView performWithoutAnimation:^{
        UIView *sectionView = nil;
        for (UIView *v in self.stack.arrangedSubviews) {
            if (v.tag == kSectionTag) {
                sectionView = v;
                sectionHit = q.length && CLDHasWords(CLDFoldedOf(v), words);
                continue;
            }
            if (![v isKindOfClass:CLDSurfaceView.class]) { CLDSetHidden(v, q.length > 0); continue; }
            UIStackView *rows = nil;
            for (UIView *s in ((CLDSurfaceView *)v).contentView.subviews) if ([s isKindOfClass:UIStackView.class]) { rows = (UIStackView *)s; break; }
            NSMutableArray<CLDRowView *> *shownRows = [NSMutableArray array];
            NSUInteger shown = 0;
            for (UIView *r in rows.arrangedSubviews) {
                BOOL hit = !q.length || sectionHit;
                if (!hit && [r isKindOfClass:CLDRowView.class]) hit = CLDHasWords(CLDFoldedOf(r), words);
                CLDSetHidden(r, !hit);
                if (hit) shown++;
                if (!hit || ![r isKindOfClass:CLDRowView.class]) continue;
                CLDRowView *row = (CLDRowView *)r;
                BOOL sep = !m3 && shownRows.count > 0;
                if (row.showSeparator != sep) row.showSeparator = sep;
                [shownRows addObject:row];
            }
            // M3 tiles: the first and last shown row get the list's round ends, as without a search
            if (m3) [shownRows enumerateObjectsUsingBlock:^(CLDRowView *row, NSUInteger i, BOOL *stop) {
                if (![row respondsToSelector:@selector(setTileTop:)]) return;
                CGFloat top = i == 0 ? 16 : 4, bottom = i + 1 == shownRows.count ? 16 : 4;
                top=bottom=20;
                if (row.tileTop != top) row.tileTop = top;
                if (row.tileBottom != bottom) row.tileBottom = bottom;
            }];
            CLDSetHidden(v, shown == 0);
            if (sectionView) CLDSetHidden(sectionView, shown == 0);
            sectionView = nil;
            found += shown;
        }
    }];
    if (q.length && !found) CLDLog(@"menu search: nothing for «%@»", q);
}

#pragma mark - Режим призрака: что скрывать (0.83)

- (NSArray<NSString *> *)ghostKinds { return @[@"read", @"typing", @"online", @"story", @"profile", @"views"]; }
- (NSArray<NSString *> *)ghostKindNames {
    return @[CLDL(@"Прочтение сообщений"), CLDL(@"«Печатает…»"), CLDL(@"«В сети»"), CLDL(@"Просмотр историй"), CLDL(@"Заход в профиль"),
             CLDL(@"Просмотр видео (без «Недавно просмотренных»)")];   // 2.1.4 (owner ТЗ 6.6); 2.1.54: off by default
}
- (BOOL)ghostKindOn:(NSString *)k {
    id v = [CLDSettings.shared objectForKey:[@"ghost." stringByAppendingString:k]];
    if (!v && [k isEqualToString:@"views"]) return NO;
    return !v || [v boolValue];
}
- (NSString *)ghostSummary {
    NSUInteger on = 0;
    for (NSString *k in [self ghostKinds]) if ([self ghostKindOn:k]) on++;
    if (on == [self ghostKinds].count) return CLDL(@"всё");
    if (on == 0) return CLDL(@"ничего");
    return [NSString stringWithFormat:CLDL(@"%lu из %lu"), (unsigned long)on, (unsigned long)[self ghostKinds].count];
}
- (void)utChooseGhostPreset {
    __weak typeof(self) weak=self;
    [CLDSheet showActionsFrom:self title:@"Что скрывать" subtitle:@"Набор заменит выбранные пункты. Если скрыть просмотры видео, ролики не попадут в историю."
        actions:@[@"Только чаты",@"Всё, кроме просмотров видео",@"Всё, включая просмотры видео"]
        symbols:@[@"bubble.left.and.bubble.right",@"eye.slash",@"eye.slash.fill"] destructive:-1 onPick:^(NSInteger i){
            if(i<0 || i>2 || !weak)return;
            for(NSString *kind in [weak ghostKinds]){
                BOOL hide=i==0?[@[@"read",@"typing",@"online"] containsObject:kind]:(i==2 || ![kind isEqual:@"views"]);
                [CLDSettings.shared setBool:hide forKey:[@"ghost." stringByAppendingString:kind]];
            }
            [weak rebuild];
        }];
}
- (void)pickGhostKinds {
    NSArray<NSString *> *kinds = [self ghostKinds];
    NSMutableArray *states = [NSMutableArray array];
    for (NSString *k in kinds) [states addObject:@([self ghostKindOn:k])];
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Что скрыть")
                        subtitle:CLDL(@"вкл — собеседник этого не увидит, пока включён «Режим призрака»")
                           items:[self ghostKindNames] states:states emptyText:nil onToggle:^(NSInteger i, BOOL on) {
        [CLDSettings.shared setBool:on forKey:[@"ghost." stringByAppendingString:kinds[(NSUInteger)i]]];
        [ws rebuild];
    }];
}

#pragma mark - После закрытия листа

// Run `block` once this screen presents nothing (a closing sheet is gone): every 0.1 s, up to 3 s.
- (void)whenNoSheet:(void (^)(void))block tries:(int)n {
    UIViewController *p = self.presentedViewController;
    if (!p || n >= 30) {
        if (p && n >= 30) CLDLog(@"theme: a sheet stayed up (%@) — opening anyway", NSStringFromClass(p.class));
        block();
        return;
    }
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [ws whenNoSheet:block tries:n + 1];
    });
}

#pragma mark - Импорт / экспорт настроек

- (void)reportBug {
    __weak typeof(self) ws = self;
    // the screen under the menu, taken now (before the sheets cover it)
    UIImage *under = nil;
    UIViewController *below = self.navigationController.presentingViewController ?: self.presentingViewController;
    UIView *bv = below.view.window ? below.view : nil;
    if (bv) under = [[[UIGraphicsImageRenderer alloc] initWithBounds:bv.bounds] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        [bv drawViewHierarchyInRect:bv.bounds afterScreenUpdates:NO];
    }];
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Что случилось?") placeholder:CLDL(@"где и что пошло не так") text:nil onDone:^(NSString *text) {
        NSString *t = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (t.length < 3) return;
        void (^send)(UIImage *) = ^(UIImage *photo) {
            CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
            CLDSendBugReport(t, photo, ^(BOOL ok, NSString *msg) {
                if (ok) [hud finishWithTitle:CLDL(@"Отчёт отправлен") subtitle:CLDL(@"спасибо, разработчик посмотрит")];
                else [hud failWithTitle:msg ?: CLDL(@"Не получилось")];
            });
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSMutableArray *acts = [NSMutableArray array], *syms = [NSMutableArray array];
            if (under) { [acts addObject:CLDL(@"Снимок экрана под меню")]; [syms addObject:@"rectangle.dashed"]; }
            [acts addObjectsFromArray:@[CLDL(@"Из галереи"), CLDL(@"Без фото")]];
            [syms addObjectsFromArray:@[@"photo", @"text.alignleft"]];
            [CLDSheet showActionsFrom:ws title:CLDL(@"Фото к отчёту") subtitle:nil actions:acts symbols:syms destructive:-1 onPick:^(NSInteger i) {
                NSInteger k = under ? i : i + 1;
                if (k == 0) send(under);
                else if (k == 1) CLDPickPhoto(ws, ^(UIImage *img) { send(img); });
                else send(nil);
            }];
        });
    }];
}
- (void)exportSettings {
    NSDictionary *all = [CLDSettings.shared exportAll];
    NSData *json = [NSJSONSerialization dataWithJSONObject:@{ @"UnityTok": CLDVersionString(), @"settings": all }
                                                   options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:nil];
    if (!json) return;
    [self saveDiagnostic:[[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding] name:@"unitytok-settings.json"];
    CLDLog(@"settings export: %lu keys", (unsigned long)all.count);
}

// 2.1 (ТЗ §12: «Импорт настроек: открывается проводник, выбираешь JSON-файл, а не кладёшь в папку»): the system
// Files window opens at once, any JSON file can be chosen; the pick lands in -documentPicker:didPickDocumentsAtURLs:.
- (void)importSettings {
    _pickingEmoji = NO;
    _pickingSettings = YES;
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    p.delegate = self;
    p.allowsMultipleSelection = NO;
    [CLDPickerHost present:p from:self];
}

- (void)importSettingsFrom:(NSURL *)url {
    NSData *data = [NSData dataWithContentsOfURL:url];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    NSDictionary *settings = nil;
    if ([obj isKindOfClass:NSDictionary.class]) settings = [obj[@"settings"] isKindOfClass:NSDictionary.class] ? obj[@"settings"] : obj;
    NSUInteger n = settings ? [CLDSettings.shared importAll:settings] : 0;
    CLDLog(@"settings import: %lu keys from %@", (unsigned long)n, url.lastPathComponent);
    [self rebuild];
    [self applyChrome];
    [CLDSheet showActionsFrom:self title:(n ? CLDL(@"Настройки загружены") : CLDL(@"Не получилось"))
                     subtitle:(n ? [NSString stringWithFormat:CLDL(@"применено настроек: %lu. Шрифт и таббар — после перезапуска."), (unsigned long)n]
                                 : CLDL(@"это не файл настроек UnityTok"))
                      actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (void)updateDesignBackdrop {
    CALayer *backdrop = self.designBackdrop;
    CGRect bounds = self.view.bounds;
    if (!backdrop || CGRectIsEmpty(bounds)) return;
    BOOL material = (CLDTheme.shared.design == CLDDesignWinter || CLDTheme.shared.design == CLDDesignExpressive);
    BOOL music = CLDTheme.shared.design==CLDDesignExpressive;
    UIColor *ink = (material||music) ? CLDTheme.shared.accentBright : CLDTheme.shared.textPrimary;
    BOOL md=material||music||CLDTheme.shared.winter;
    CLDSettings *prefs=CLDSettings.shared;
    backdrop.hidden=!md || [prefs boolForKey:@"ut.noShapes"];
    NSInteger tint=md?[prefs integerForKey:@"ut.tint"]:0;
    if(tint==1)ink=UIColor.systemMintColor;
    if(tint==2)ink=UIColor.systemPurpleColor;
    if(tint==3)ink=UIColor.systemOrangeColor;
    UIColor *color = [ink colorWithAlphaComponent:material ? 0.13 : 0.11];
    BOOL spin = !UIAccessibilityIsReduceMotionEnabled() && self.view.window != nil;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    backdrop.frame = bounds;
    if (!backdrop.sublayers.count) {
        for (NSInteger i = 0; i < 4; i++) [backdrop addSublayer:[CAShapeLayer layer]];
    }
    const CGPoint positions[] = {{0.10, 0.23}, {0.92, 0.42}, {0.12, 0.67}, {0.87, 0.86}};
    for (NSInteger i = 0; i < 4; i++) {
        CAShapeLayer *shape = (CAShapeLayer *)backdrop.sublayers[i];
        CGFloat size = MAX(20, MIN(CGRectGetWidth(bounds) * 0.29, 128) - i * 6);
        CGRect rect = CGRectMake(0, 0, size, size);
        UIBezierPath *path;
        BOOL winter = CLDTheme.shared.winter;
        if (winter) {
            path = [UIBezierPath bezierPath];
            if (i == 2) {
                for (int j = 0; j < 3; j++) {
                    CGFloat half = size * (0.25 + 0.105*j), base = size*(0.43+0.22*j);
                    [path moveToPoint:CGPointMake(size/2,base-size*0.43)];
                    [path addLineToPoint:CGPointMake(size/2+half,base)];
                    [path addLineToPoint:CGPointMake(size/2-half,base)];
                    [path closePath];
                }
                [path appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(size*.445,size*.84,size*.11,size*.16) cornerRadius:3]];
            } else {
                for (int k = 0; k < 6; k++) {
                    UIBezierPath *arm = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(-2,-size*.46,4,size*.47) cornerRadius:2];
                    for (int side=-1;side<=1;side+=2) {
                        UIBezierPath *twig = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(-2,-size*.18,4,size*.19) cornerRadius:2];
                        CGAffineTransform tilt = CGAffineTransformMakeTranslation(0,-size*.23);
                        [twig applyTransform:CGAffineTransformRotate(tilt,side*M_PI_4)];
                        [arm appendPath:twig];
                    }
                    [arm applyTransform:CGAffineTransformRotate(CGAffineTransformMakeTranslation(size/2,size/2),k*M_PI/3)];
                    [path appendPath:arm];
                }
            }
        } else if (music) {
            path=[CLDShapes sparkPathInRect:rect lobes:5+i amplitude:.18];
        } else if (material) {
            path = i % 2 == 0 ? [CLDShapes sparkPathInRect:rect lobes:6 + i amplitude:0.17]
                              : [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, size * 0.1, size * 0.1) cornerRadius:size * 0.23];
        } else {
            path = [UIBezierPath bezierPath];
            CGFloat spacing = size / 7;
            for (NSInteger row = 0; row < 7; row++) {
                for (NSInteger col = 0; col < 7; col++) {
                    if (i % 2 == 0 ? (row == col || row + col == 6) : (row == 0 || row == 6 || col == 0 || col == 6)) {
                        [path appendPath:[UIBezierPath bezierPathWithOvalInRect:
                            CGRectMake(col * spacing + spacing * 0.3, row * spacing + spacing * 0.3, spacing * 0.4, spacing * 0.4)]];
                    }
                }
            }
        }
        NSInteger form=md?[prefs integerForKey:@"ut.shape"]:0;
        if(form)path=form==2?[UIBezierPath bezierPathWithOvalInRect:rect]:[CLDShapes sparkPathInRect:rect lobes:form==1?8:5 amplitude:form==1?.11:.28];
        NSInteger sz=md?[prefs integerForKey:@"ut.size"]:0;
        CGFloat factor=sz==1?.7:sz==2?1.35:1;
        [path applyTransform:CGAffineTransformMakeScale(factor,factor)];
        shape.bounds = CGRectMake(0,0,size*factor,size*factor);
        shape.position = CGPointMake(CGRectGetWidth(bounds) * positions[i].x, CGRectGetHeight(bounds) * positions[i].y);
        if (winter && i == 2) shape.position = CGPointMake(bounds.size.width*.25,bounds.size.height*.67);
        shape.path = path.CGPath;
        shape.fillColor = color.CGColor;
        if (i == 2) {
            shape.masksToBounds = NO;
            UTDecorateTree(shape, self.utStreaks ?: CLDStreak.shared.currentEntries, winter && [CLDSettings.shared boolForKey:@"winter.garland"]);
        }
        [CLDShapes spinLayer:shape seconds:32 + i * 9 on:spin && !(winter && i == 2)];
    }
    [CATransaction commit];
}

- (void)utMailChanged:(NSNotification *)note { [self utBellRefresh]; }
- (void)utBellRefresh {
    if(!_utBell)return;
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self utBellRefresh];});return;}
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    NSString *uid=[UTAccount.shared currentUID];
    NSMutableArray *history=[[d arrayForKey:@"ut.mail"] mutableCopy] ?: [NSMutableArray array];
    NSArray *keys=@[@"ut.first",[@"ut.installed." stringByAppendingString:CLD_VERSION],[@"ut.account." stringByAppendingString:uid?:@""]];
    NSArray *letters=@[@"Добро пожаловать в UnityTok! Открой «Оформление», чтобы выбрать тему.",@"Спасибо за установку UnityTok " CLD_VERSION @"!",@"Добро пожаловать! Ты впервые открыл UnityTok с этим аккаунтом."];
    for(int i=0;i<(uid.length?3:2);i++)if(![d boolForKey:keys[i]]){
        [d setBool:YES forKey:keys[i]];
        if(i==2 && ![d boolForKey:@"ut.account.first"] && history.count==2){[d setBool:YES forKey:@"ut.account.first"];continue;}
        [history insertObject:letters[i] atIndex:0];[d setBool:YES forKey:@"ut.unread"];
    }
    if(history.count>60)[history removeObjectsInRange:NSMakeRange(60,history.count-60)];
    if(![history isEqual:[d arrayForKey:@"ut.mail"]])[d setObject:history forKey:@"ut.mail"];
    BOOL mono=CLDTheme.shared.design==CLDDesignNothing;
    [_utBell setImage:mono?UTNothingGlyph(UTGlyphBell):[UIImage systemImageNamed:@"bell.fill"] forState:UIControlStateNormal];
    _utBell.backgroundColor=CLDTheme.shared.surface2;
    _utBell.tintColor=CLDTheme.shared.controlOn;
    UIView *dot=[_utBell viewWithTag:881];
    if(!dot){dot=[[UIView alloc]initWithFrame:CGRectMake(28,6,9,9)];dot.tag=881;dot.layer.cornerRadius=5;dot.userInteractionEnabled=NO;[_utBell addSubview:dot];}
    dot.backgroundColor=CLDTheme.shared.design==CLDDesignNothing?CLDTheme.shared.nothingRed:CLDTheme.shared.accentBright;dot.hidden=![d boolForKey:@"ut.unread"];
}
- (void)utInbox {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    if(self.navigationController.topViewController!=self || self.navigationController.transitionCoordinator)return;
    [d setBool:NO forKey:@"ut.unread"];[_utBell viewWithTag:881].hidden=YES;
    [self utReadPage:@"Уведомления"];
}
- (void)utReadPage:(NSString *)name {
    CLDSettingsViewController *page=[CLDSettingsViewController new];
    page.page=[@"fn:" stringByAppendingString:name];
    [self.navigationController pushViewController:page animated:UTFeel()!=2];
}
- (void)utReadCards:(BOOL)mail {
    CLDTheme *t=CLDTheme.shared;
    NSArray *messages=[NSUserDefaults.standardUserDefaults arrayForKey:@"ut.mail"];
    if(!mail){
        NSString *path=[NSBundle.mainBundle pathForResource:@"ut_license" ofType:@"txt"];
        NSString *body=path?[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil]:nil;
        messages=[body componentsSeparatedByString:@"                    GNU GENERAL PUBLIC LICENSE"];
        if(messages.count==2)messages=@[messages[0],[@"GNU GENERAL PUBLIC LICENSE" stringByAppendingString:messages[1]]];
    }
    if(mail && messages.count>60)messages=[messages subarrayWithRange:NSMakeRange(0,60)];
    if(!messages.count)messages=@[mail?@"Новых сообщений нет":@"GPL-3.0-only · mentaldev"];
    for(NSString *message in messages){
        if(![message isKindOfClass:NSString.class])continue;
        UIStackView *card=[UIStackView new];card.axis=UILayoutConstraintAxisVertical;
        card.spacing=10;card.layoutMarginsRelativeArrangement=YES;card.layoutMargins=UIEdgeInsetsMake(17,17,17,17);
        card.layer.cornerCurve=kCACornerCurveContinuous;
        card.layer.cornerRadius=t.design==CLDDesignExpressive?28:t.design==CLDDesignNothing?14:UTCornerRadius(23);
        card.backgroundColor=t.surface;
        card.layer.borderColor=[t.accentBright colorWithAlphaComponent:.22].CGColor;
        card.layer.borderWidth=t.design==CLDDesignNothing?0:.5;
        UILabel *title=[UILabel new];title.textColor=t.accentBright;
        title.font=[t displayFontOfSize:17 weight:UIFontWeightBold];
        title.text=mail?([message containsString:@"Спасибо"]?@"Обновление":@"Знакомство"):@"GPL-3.0-only";
        [card addArrangedSubview:title];
        UILabel *body=[UILabel new];body.numberOfLines=0;body.textColor=t.textPrimary;
        body.font=[t bodyFontOfSize:mail?16:14 weight:UIFontWeightRegular];
        body.text=[message stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        [card addArrangedSubview:body];[self.stack addArrangedSubview:card];
    }
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if(previous && CLDTheme.shared.design==CLDDesignNothing && self.isViewLoaded &&
       [self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous]){
        dispatch_async(dispatch_get_main_queue(),^{
            if(self.viewIfLoaded.window && CLDTheme.shared.design==CLDDesignNothing){[self applyChrome];[self rebuild];}
        });
    }
}
- (void)applyChrome {
    [self updateDesignBackdrop];
    CLDTheme *t = CLDTheme.shared;
    self.view.backgroundColor = t.bg;
    self.glow.colors = t.design==CLDDesignNothing?@[(id)t.surface2.CGColor,(id)t.bg.CGColor]:@[(id)[t.glow colorWithAlphaComponent:0.28].CGColor, (id)t.bg.CGColor];
    UINavigationBar *bar = self.navigationController.navigationBar;
    bar.tintColor = t.accentBright;
    // Without an explicit appearance iOS swaps in its default (light) bar once content
    // scrolls under it — the white strip at the top of the menu.
    // 0.83 (owner: «в меню слишком резкий переход сверху — сделай плавный переход из цвета в цвет»): the
    // bar was an opaque block of the page colour and the menu's glow began only BELOW it — a hard
    // edge. At the top the bar is now see-through and the page (glow included) runs up under it to the
    // screen's top; scrolled content passes under a soft blur in the page's tone, not a line.
    NSDictionary *titleAttrs = @{
        NSForegroundColorAttributeName: t.textPrimary,
        NSFontAttributeName: [t displayFontOfSize:17 weight:UIFontWeightHeavy],
    };
    UINavigationBarAppearance *top = [UINavigationBarAppearance new];
    [top configureWithTransparentBackground];
    top.titleTextAttributes = titleAttrs;
    UINavigationBarAppearance *a = [UINavigationBarAppearance new];
    [a configureWithTransparentBackground];
    _utHomeTitle.textColor=t.textPrimary;
    self.view.tintColor=t.design==CLDDesignNothing?t.textPrimary:t.accentBright;
    UIButton *editButton=(UIButton *)[_utDone.superview viewWithTag:117200];
    BOOL mono=t.design==CLDDesignNothing;
    [editButton setImage:mono?UTNothingGlyph(UTGlyphEdit):[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
    [_utClose setImage:mono?UTNothingGlyph(UTGlyphClose):[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
    _utClose.tintColor=mono?t.bg:t.textPrimary;
    _utClose.backgroundColor=mono?t.textPrimary:t.surface;
    editButton.tintColor=t.controlOn;editButton.backgroundColor=t.surface2;
    _utDone.tintColor=t.controlOn;
    [self utBellRefresh];
    bar.tintColor = t.design == CLDDesignNothing ? t.textPrimary : t.accentBright;
    self.overrideUserInterfaceStyle = t.design==CLDDesignNothing ? UIUserInterfaceStyleUnspecified : UIUserInterfaceStyleDark;
    a.shadowColor = UIColor.clearColor;
    a.titleTextAttributes = titleAttrs;
    // 2.1.55 (owner: «добавь подложку под надпись «Настройки мода», чтобы не перекрывали её настройки»): the home screen gets
    // the same soft underlay as the pages once its content scrolls under the title (at the very top it stays see-through)
    bar.standardAppearance = a;
    bar.scrollEdgeAppearance = top;
    bar.compactAppearance = a;
    bar.compactScrollEdgeAppearance = top;
    self.extendedLayoutIncludesOpaqueBars = YES;
    self.edgesForExtendedLayout = UIRectEdgeAll;
    if (@available(iOS 15.0, *)) [self setContentScrollView:self.scroll forEdge:NSDirectionalRectEdgeTop];
    self.scroll.backgroundColor = UIColor.clearColor;
    self.search.backgroundColor = t.design==CLDDesignNothing?t.surface:t.surface2;
    self.search.textColor = t.textPrimary;
    self.search.tintColor = t.accentBright;
    self.search.keyboardAppearance = t.nothingLight ? UIKeyboardAppearanceLight : UIKeyboardAppearanceDark;
    self.search.tintColor = t.design == CLDDesignNothing ? t.textPrimary : t.accentBright;
    self.search.layer.borderWidth = 0;
    self.search.layer.borderColor = t.hairline.CGColor;
    self.search.font = [t bodyFontOfSize:16 weight:UIFontWeightRegular];
    // 2.1.19 (owner: «в настройках мода в поиске убери кнопку «найти»»): a plain pill, the search runs as you type.
    self.search.layer.cornerRadius = 24;
    self.search.layer.cornerCurve = t.design==CLDDesignNothing?kCACornerCurveCircular:kCACornerCurveContinuous;
    self.search.clipsToBounds = YES;
    self.search.attributedPlaceholder = [[NSAttributedString alloc] initWithString:CLDL(@"Поиск по настройкам")
        attributes:@{NSForegroundColorAttributeName: t.textMuted}];
    if (self.search.rightView.tag == 4242) self.search.rightView = nil;
    self.search.rightViewMode = UITextFieldViewModeNever;
    self.search.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.search.leftView.tintColor = t.textMuted;
}

#pragma mark - Панель владельца

- (NSArray<NSString *> *)appIconIDs { return @[@"", @"black", @"expressive", @"nothing"]; }
- (NSArray<NSString *> *)appIconNames { return @[@"White", @"Black", @"Material Expressive", @"Nothing UI"]; }
- (NSString *)appIconCredit:(NSString *)ident { return nil; }
- (NSString *)currentIconID {
    NSString *cur = UIApplication.sharedApplication.alternateIconName;
    return [[self appIconIDs] containsObject:cur ?: @""] ? (cur ?: @"") : @"";
}

- (NSString *)appIconName {
    NSString *cur = [self currentIconID];
    NSUInteger i = [[self appIconIDs] indexOfObject:cur];
    return i == NSNotFound ? cur : [self appIconNames][i];
}

- (void)pickAppIcon {
    if (!UIApplication.sharedApplication.supportsAlternateIcons) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Иконки недоступны") subtitle:CLDL(@"В этой установке нет альтернативных иконок. Установи сборку UnityTok с комплектом иконок.")
                          actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger i) {}];
        return;
    }
    NSMutableArray<UIImage *> *previews = [NSMutableArray array];
    for (NSString *ident in [self appIconIDs]) {
        UIImage *img = ident.length ? [UIImage imageNamed:[@"cld_icon_" stringByAppendingString:ident]] : [UIImage imageNamed:@"UTPrimary60"];
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(30, 30)];
        [previews addObject:[r imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 30, 30) cornerRadius:7] addClip];
            if (img) [img drawInRect:CGRectMake(0, 0, 30, 30)];
            else { [CLDTheme.shared.accentBright setFill]; UIRectFill(CGRectMake(0, 0, 30, 30)); }
        }]];
    }
    NSString *cur = [self currentIconID];
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:CLDL(@"Иконка приложения") options:[self appIconNames] images:previews
                     selected:(NSInteger)[[self appIconIDs] indexOfObject:cur] onPick:^(NSInteger i) {
        NSString *ident = [ws appIconIDs][i];
        [UIApplication.sharedApplication setAlternateIconName:(ident.length ? ident : nil) completionHandler:^(NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{
                // 2.1 (ТЗ §12: «убери предупреждение "Не удалось сменить иконку"»): a refusal from iOS (TrollStore's
                // «System» registration) only goes to the log; no alert.
                if (e) CLDLog(@"app icon: %@", e);
                [ws rebuild];
            });
        }];
    }];
}

// iOS only switches between icons shipped inside the app, so a picture of your own
// becomes a Home Screen shortcut instead: a configuration profile with a web clip that
// opens TikTok (snssdk1233://) under your image. Saved to Files; tapping it there
// downloads the profile, Settings → Profile Downloaded installs it.
- (void)pickCustomIconImage {
    __weak typeof(self) ws = self;
    CLDPickPhoto(self, ^(UIImage *img) { [ws shareIconProfileWithImage:img]; });
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *ip = results.firstObject.itemProvider;
    if (![ip canLoadObjectOfClass:UIImage.class]) return;
    __weak typeof(self) ws = self;
    [ip loadObjectOfClass:UIImage.class completionHandler:^(id obj, __unused NSError *e) {
        if (![obj isKindOfClass:UIImage.class]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [ws shareIconProfileWithImage:obj];
        });
    }];
}

// 2.1.6 (owner: «свою иконку приложения прям из фоток выбрать, без файлов в папках»). iOS installs a Home Screen web
// clip only from a configuration profile that Safari downloads. The profile is served for one minute by the mod itself on
// the phone's own loopback address (127.0.0.1, a random port, nothing reaches the network) and Safari is opened on it:
// iOS answers «Профиль загружен», Settings installs it. No file goes through «Файлы».
static int CLDServeOnce(NSData *body, NSString *type) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return 0;
    int yes = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);
    struct sockaddr_in a = {0};
    a.sin_len = sizeof a;
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = 0;
    socklen_t len = sizeof a;
    if (bind(fd, (struct sockaddr *)&a, sizeof a) != 0 || listen(fd, 4) != 0 || getsockname(fd, (struct sockaddr *)&a, &len) != 0) { close(fd); return 0; }
    int port = ntohs(a.sin_port);
    UIApplication *app = UIApplication.sharedApplication;
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithName:@"cld.iconProfile" expirationHandler:^{ close(fd); }];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + 60;
        int served = 0;
        while (CFAbsoluteTimeGetCurrent() < until && served < 3) {
            fd_set set; FD_ZERO(&set); FD_SET(fd, &set);
            struct timeval tv = { 1, 0 };
            if (select(fd + 1, &set, NULL, NULL, &tv) <= 0) continue;
            int c = accept(fd, NULL, NULL);
            if (c < 0) break;
            char buf[2048];
            (void)recv(c, buf, sizeof buf, 0);   // the request itself does not matter: one file is served
            NSString *head = [NSString stringWithFormat:@"HTTP/1.1 200 OK\r\nContent-Type: %@\r\nContent-Length: %lu\r\nContent-Disposition: attachment; filename=\"UnityTok-icon.mobileconfig\"\r\nConnection: close\r\n\r\n",
                              type, (unsigned long)body.length];
            NSData *h = [head dataUsingEncoding:NSUTF8StringEncoding];
            send(c, h.bytes, h.length, 0);
            send(c, body.bytes, body.length, 0);
            close(c);
            served++;
        }
        close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{ [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid; });
    });
    return port;
}

- (void)shareIconProfileWithImage:(UIImage *)img {
    // Square 180 pt crop from the middle.
    CGFloat side = MIN(img.size.width, img.size.height);
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = 1;
    UIImage *icon = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(180, 180) format:f] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        CGFloat k = 180.0 / side;
        [img drawInRect:CGRectMake(-(img.size.width - side) / 2.0 * k, -(img.size.height - side) / 2.0 * k, img.size.width * k, img.size.height * k)];
    }];
    NSData *png = UIImagePNGRepresentation(icon);
    if (!png) return;
    NSString *clipUUID = NSUUID.UUID.UUIDString, *rootUUID = NSUUID.UUID.UUIDString;
    NSDictionary *profile = @{
        @"PayloadType": @"Configuration", @"PayloadVersion": @1,
        @"PayloadIdentifier": [@"com.UnityTok.icon." stringByAppendingString:rootUUID],
        @"PayloadUUID": rootUUID, @"PayloadDisplayName": CLDL(@"UnityTok — своя иконка"),
        @"PayloadDescription": CLDL(@"Ярлык на экран «Домой», открывает TikTok."),
        @"PayloadRemovalDisallowed": @NO,
        @"PayloadContent": @[ @{
            @"PayloadType": @"com.apple.webClip.managed", @"PayloadVersion": @1,
            @"PayloadIdentifier": [@"com.UnityTok.icon.clip." stringByAppendingString:clipUUID],
            @"PayloadUUID": clipUUID, @"PayloadDisplayName": @"UnityTok",
            @"Label": @"UnityTok", @"URL": @"snssdk1233://", @"Icon": png,
            @"IsRemovable": @YES, @"FullScreen": @YES, @"Precomposed": @YES, @"IgnoreManifestScope": @YES,
        } ],
    };
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:profile format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!data) return;
    [CLDSheet showActionsFrom:self title:CLDL(@"Своя иконка")
                     subtitle:CLDL(@"iOS меняет иконку приложения только на встроенные, поэтому твоя картинка станет ярлыком TikTok на экране «Домой». Нажми «Установить»: откроется Safari и загрузит профиль, затем Настройки → «Профиль загружен» → Установить. Старую иконку можно убрать в Библиотеку приложений.")
                      actions:@[CLDL(@"Установить"), CLDL(@"Отмена")] symbols:@[@"square.and.arrow.down", @"xmark"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i != 0) return;
        int port = CLDServeOnce(data, @"application/x-apple-aspen-config");
        if (!port) { CLDLog(@"icon profile: no local port"); return; }
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/UnityTok-icon.mobileconfig", port]];
        [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
    }];
}

#pragma mark - Огонёк

- (NSInteger)streakTimeIndex {
    NSInteger m = [CLDSettings.shared integerForKey:@"streak.sendMinute"];
    NSArray *mins = @[@0, @360, @540, @720, @900, @1080, @1260];
    NSUInteger i = [mins indexOfObject:@(m)];
    return i == NSNotFound ? 0 : (NSInteger)i;
}

- (NSString *)streakTimeName {
    NSArray *names = @[CLDL(@"В любое время"), @"06:00", @"09:00", @"12:00", @"15:00", @"18:00", @"21:00"];
    return names[[self streakTimeIndex]];
}

// 0.91: the people list reads TikTok afresh (nickname + days); stored contacts fill in the rest.
- (void)showStreakPeople {
    NSString *owner = CLDStreak.shared.currentAccountUID;
    __weak typeof(self) ws = self;
    [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(NSArray<CLDStreakContactEntry *> *entries, __unused BOOL ok) {
        CLDStreak *streak = CLDStreak.shared;
        if (![owner isEqual:streak.currentAccountUID]) return;
        NSMutableArray<NSString *> *uids = [NSMutableArray array];
        NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
        for (CLDStreakContactEntry *e in entries) {
            if (!e.uid.length || [uids containsObject:e.uid]) continue;
            // 0.93 (owner: «огоньки, которых уже нет, не показывай»): an ended streak is not listed.
            if (e.status == CLDStreakDialogStatusExpired || e.days <= 0) continue;
            [uids addObject:e.uid];
            // 0.93 (owner: «вместо айди — юзернейм»): @handle first, then the name, never a bare id when TikTok knows more.
            NSString *who = e.username.length ? [@"@" stringByAppendingString:e.username]
                          : (e.nickname.length && ![e.nickname isEqualToString:e.uid] ? e.nickname : e.uid);
            [names addObject:[NSString stringWithFormat:@"%@ · 🔥 %ld", who, (long)e.days]];
            [states addObject:@([streak isConsented:e.uid])];
        }
        for (NSString *uid in (entries.count ? @[] : streak.knownUIDs)) {
            if ([uids containsObject:uid]) continue;
            id rec = [streak respondsToSelector:NSSelectorFromString(@"contacts")] ? [[streak valueForKey:@"contacts"] objectForKey:uid] : nil;
            if ([rec isKindOfClass:NSDictionary.class] && [rec[@"days"] integerValue] <= 0) continue;
            [uids addObject:uid];
            // 0.100: the stored @handle and days, never a bare id.
            NSString *un = [rec isKindOfClass:NSDictionary.class] && [rec[@"username"] isKindOfClass:NSString.class] ? rec[@"username"] : nil;
            NSString *who = un.length ? [@"@" stringByAppendingString:un] : [streak nameForUID:uid];
            NSInteger d = [rec isKindOfClass:NSDictionary.class] ? [rec[@"days"] integerValue] : 0;
            [names addObject:d > 0 ? [NSString stringWithFormat:@"%@ · 🔥 %ld", who, (long)d] : who];
            [states addObject:@([streak isConsented:uid])];
        }
        typeof(self) ss = ws;
        if (!ss) return;
        [CLDSheet showSwitchListFrom:ss title:CLDL(@"Кому продлевать") subtitle:CLDL(@"вкл — продлевать огонёк этому человеку")
                               items:names states:states
                           emptyText:CLDL(@"Пусто. Человек появится здесь, когда TikTok покажет огонёк с ним в чате.")
                            onToggle:^(NSInteger i, BOOL on) {
            if (![owner isEqual:CLDStreak.shared.currentAccountUID] || i < 0 || i >= (NSInteger)uids.count) return;
            [CLDStreak.shared setConsented:on forUID:uids[i]];
            [ws rebuild];
        }];
    }];
}

- (NSString *)streakContentName {
    CLDStreak *st = CLDStreak.shared;
    if (st.contentType != CLDStreakContentTypeSticker) return [CLDSettings.shared objectForKey:@"streak.text"] ?: @"🔥";
    for (CLDStreakStickerCandidate *c in st.ownStickers)
        if ([c.stickerID isEqualToString:st.selectedStickerID] && c.displayName.length) return c.displayName;
    return CLDL(@"стикер");
}
// 2.1.6: one sticker from the favourites, chosen on a grid of their pictures with the chosen one large on top.
void CLDShowStickerPicker(UIViewController *host, void (^done)(void));
- (void)pickStreakContent {
    __weak typeof(self) ws = self;
    CLDShowStickerPicker(self, ^{ [ws rebuild]; });
}

- (void)showStreakJournal {
    NSArray<NSString *> *lines = CLDStreak.shared.journalLines;
    NSString *preview = lines.count ? [[lines subarrayWithRange:NSMakeRange(0, MIN(lines.count, (NSUInteger)6))]
                                       componentsJoinedByString:@"\n"]
                                    : CLDL(@"Пока пусто.");
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Журнал огонька") subtitle:preview
                      actions:@[CLDL(@"Собрать логи огонька"), CLDL(@"Скопировать журнал"), CLDL(@"Очистить журнал")]
                      symbols:@[@"ladybug", @"doc.on.doc", @"trash"] destructive:2 onPick:^(NSInteger i) {
        if (i == 0) {
            // One file that shows where detection breaks — the owner sends it to the developer.
            [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(__unused NSArray *e, __unused BOOL ok) {
                [ws saveDiagnostic:[CLDStreak.shared diagnosticReport] name:@"UnityTok-streak.txt"];
            }];
        } else if (i == 1) UIPasteboard.generalPasteboard.string = [lines componentsJoinedByString:@"\n"];
        else if (i == 2) { [CLDStreak.shared clearJournal]; [ws rebuild]; }
    }];
}

// 0.93: the top feed tabs — a switch per tab TikTok has shown (on = shown). «Рекомендации» is never listed.
- (void)showTopTabsPicker {
    NSArray<NSString *> *keys = CLDTopTabsKnown();
    id h = [CLDSettings.shared objectForKey:@"hide.topTabs"];
    NSMutableSet *hidden = [NSMutableSet setWithArray:[h isKindOfClass:NSArray.class] ? h : @[]];
    NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
    for (NSString *k in keys) {
        NSString *n = [k isEqualToString:@"live"] ? @"LIVE" : [k isEqualToString:@"search"] ? CLDL(@"Поиск")
                    : [[k substringToIndex:1].uppercaseString stringByAppendingString:[k substringFromIndex:1]];
        [names addObject:n];
        [states addObject:@(![hidden containsObject:k])];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Вкладки сверху") subtitle:CLDL(@"выключи — вкладка уберётся из таббара TikTok; если не пропала — перезапусти")
                           items:names states:states
                       emptyText:CLDL(@"Открой ленту — вкладки появятся здесь.")
                        onToggle:^(NSInteger i, BOOL on) {
        id cur = [CLDSettings.shared objectForKey:@"hide.topTabs"];
        NSMutableSet *set = [NSMutableSet setWithArray:[cur isKindOfClass:NSArray.class] ? cur : @[]];
        if (on) [set removeObject:keys[i]]; else [set addObject:keys[i]];
        [CLDSettings.shared setObject:set.allObjects forKey:@"hide.topTabs"];
        [ws rebuild];
    }];
}

#pragma mark - Дополнительно

- (void)showMore {
    NSString *custom = [self customFontName];
    NSMutableArray *actions = [@[CLDL(@"Скопировать логи"), CLDL(@"Поделиться логами"), CLDL(@"Очистить логи"), CLDL(@"Снимок интерфейса"),
                                 CLDL(@"Сканер IM-классов"), CLDL(@"Отчёт для разработчика"), CLDL(@"Скопировать отчёт текстом")] mutableCopy];
    NSMutableArray *symbols = [@[@"doc.on.doc", @"square.and.arrow.up", @"trash", @"rectangle.dashed",
                                 @"magnifyingglass", @"ladybug", @"doc.on.clipboard"] mutableCopy];
    // 2.0 (owner): «Флекс» — the element inspector and logs (CLDFlex.x). Always at index 7.
    BOOL flex = [CLDSettings.shared boolForKey:@"debug.flex"];
    [actions addObject:flex ? CLDL(@"Флекс: выключить") : CLDL(@"Флекс: включить")];
    [symbols addObject:@"scope"];
    [actions addObject:CLDL(@"Редактор флагов TikTok")];   // 2.1.4: index 8
    [symbols addObject:@"flag.2.crossed"];
    [actions addObject:CLDL(@"Предпросмотр сюрприза")]; [symbols addObject:@"gift"];
    if (custom) { [actions addObject:CLDL(@"Удалить свой шрифт")]; [symbols addObject:@"xmark.circle"]; }
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Диагностика")
                     subtitle:CLDL(@"Отчёт для разработчика: открой экран с багом, открой мод двумя пальцами и нажми — получится один файл, пришли его")
                      actions:actions symbols:symbols destructive:2 onPick:^(NSInteger i) {
        if (i == 0) UIPasteboard.generalPasteboard.string = [ws logReport];
        else if (i == 1) [ws shareLogs];
        else if (i == 2) [CLDLogger clear];
        else if (i == 3) [ws shareUISnapshot];
        else if (i == 4) CLDRuntimeScan(^(NSURL *file) { if (file) [ws shareFile:file]; });
        else if (i == 5) [ws shareDeveloperReport];
        else if (i == 6) [ws copyDeveloperReport];
        else if (i == 7) {
            [CLDSettings.shared setBool:!flex forKey:@"debug.flex"];
            if (!flex) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [CLDSheet showActionsFrom:ws title:CLDL(@"Флекс включён")
                                 subtitle:CLDL(@"Нажми кружок, потом любой элемент — появится его адрес, «Копировать» — и пришли его. Удержи кружок — журнал мода и сеть. Кружок можно перетаскивать.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger j) {}];
            });
        }
        else if (i == 8) [ws whenNoSheet:^{ CLDShowFlagsEditor(ws); } tries:0];
        else if (i == 9) [ws whenNoSheet:^{ UTShowHoliday(ws, YES, YES); } tries:0];
        else if (i == 10) [ws removeCustomFont];
    }];
}

// 0.60 (owner: the Files window hangs, so nothing could be sent): the same report and the freeze
// records go to the clipboard instead — paste into Telegram / Notes, no system window at all.
- (NSString *)developerReportText {
    NSMutableString *r = [NSMutableString stringWithString:[self logReport]];
    [r appendString:CLDL(@"\n==== журнал огонька ====\n")];
    [r appendString:[CLDStreak.shared.journalLines componentsJoinedByString:@"\n"]];
    [r appendString:CLDL(@"\n==== снимок экрана под меню ====\n")];
    [r appendString:self.uiSnapshot ?: CLDUIDump()];
    return r;
}
- (void)copyDeveloperReport {
    UIPasteboard.generalPasteboard.string = [self developerReportText];
    [CLDSheet showActionsFrom:self title:CLDL(@"Скопировано") subtitle:CLDL(@"Отчёт в буфере обмена — вставь его в сообщение или в «Заметки».")
                      actions:@[CLDL(@"Готово")] symbols:nil destructive:-1 onPick:^(__unused NSInteger i) {}];
}
// TikTok's view tree under the mod menu (whole screen), for the user to paste back.
static BOOL CLDIsOurs(UIView *v) {
    // Our small pieces inside TikTok's screens (the like heart, seek wave, story tile) stay in
    // the dump — 0.26 hid our heart from it; only our menu / sheets are left out.
    // 2.1.14: wide but low pieces (the tab bar capsule, the profile's buttons and chips) are in it too; the menu and
    // sheets are tall.
    if ([NSStringFromClass(v.class) hasPrefix:@"CLD"]) return v.bounds.size.height > 150;
    UIResponder *r = v.nextResponder;   // a view controller's root view
    if ([r isKindOfClass:UINavigationController.class]) r = ((UINavigationController *)r).viewControllers.firstObject;
    return [r isKindOfClass:UIViewController.class] && [NSStringFromClass(r.class) hasPrefix:@"CLD"];
}

static NSString *CLDHexCG(CGColorRef c) {
    if (!c) return @"-";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![[UIColor colorWithCGColor:c] getRed:&r green:&g blue:&b alpha:&a]) return @"?";
    return [NSString stringWithFormat:@"%02X%02X%02X/%.2f", (int)lround(r * 255), (int)lround(g * 255), (int)lround(b * 255), a];
}

// Every layer of an avatar (the story ring and outlines are layers, not views — 0.19–0.23 could
// not see what draws a ring). Ours are named cld.*.
static void CLDDumpLayer(CALayer *l, int depth, NSMutableString *out, NSUInteger *lines) {
    if (*lines > 1900 || depth > 70) return;   // depth is absolute (the avatar sits ~20 deep)
    CGRect w = [l convertRect:l.bounds toLayer:nil];
    NSString *who = [l.delegate isKindOfClass:UIView.class] ? NSStringFromClass([(id)l.delegate class]) : NSStringFromClass(l.class);
    NSMutableString *line = [NSMutableString stringWithFormat:@"%*sL %@%@ (%.0f,%.0f %.0fx%.0f)", depth, "", who,
                             l.name.length ? [NSString stringWithFormat:@" [%@]", l.name] : @"", w.origin.x, w.origin.y, w.size.width, w.size.height];
    if (l.hidden) [line appendString:@" HIDDEN"];
    if (l.opacity < 1) [line appendFormat:@" op=%.2f", l.opacity];
    if (l.backgroundColor && CGColorGetAlpha(l.backgroundColor) > 0) [line appendFormat:@" bg=%@", CLDHexCG(l.backgroundColor)];
    if (l.borderWidth > 0) [line appendFormat:@" border=%.1f/%@", l.borderWidth, CLDHexCG(l.borderColor)];
    if (l.cornerRadius > 0) [line appendFormat:@" r=%.0f%@", l.cornerRadius, l.masksToBounds ? @"c" : @""];
    if (l.contents) [line appendString:@" CONTENTS"];
    if ([l isKindOfClass:CAShapeLayer.class]) {
        CAShapeLayer *sh = (CAShapeLayer *)l;
        CGRect pb = sh.path ? CGPathGetBoundingBox(sh.path) : CGRectZero;
        [line appendFormat:@" path=%.0fx%.0f fill=%@ stroke=%@ lw=%.1f end=%.2f", pb.size.width, pb.size.height,
            CLDHexCG(sh.fillColor), CLDHexCG(sh.strokeColor), sh.lineWidth, sh.strokeEnd];
    }
    if ([l isKindOfClass:CAGradientLayer.class]) {
        NSMutableArray *cs = [NSMutableArray array];
        for (id c in ((CAGradientLayer *)l).colors) [cs addObject:CLDHexCG((__bridge CGColorRef)c)];
        [line appendFormat:@" colors=%@", [cs componentsJoinedByString:@","]];
    }
    if (l.mask) {
        CALayer *m = l.mask;
        CGRect pb = [m isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)m).path ? CGPathGetBoundingBox(((CAShapeLayer *)m).path) : CGRectZero;
        [line appendFormat:@" MASK=%@%@ path=%.0fx%.0f", NSStringFromClass(m.class), m.name.length ? [NSString stringWithFormat:@"[%@]", m.name] : @"",
            pb.size.width, pb.size.height];
    }
    [out appendFormat:@"%@\n", line];
    (*lines)++;
    for (CALayer *sub in l.sublayers) CLDDumpLayer(sub, depth + 1, out, lines);
}

static int gLayerDumps;   // avatars dumped layer by layer in this dump

static void CLDDumpView(UIView *v, int depth, CGFloat top, NSMutableString *out, NSUInteger *lines) {
    {
        if (*lines > 1500 || depth > 45 || CLDIsOurs(v)) return;   // skip our own menu / sheets
        CGRect w = [v convertRect:v.bounds toView:nil];
        if (CGRectGetMaxY(w) < top || w.size.width < 1 || w.size.height < 1) return;
        CGFloat r = 0, g = 0, b = 0, a = 0;
        NSString *bg = [v.backgroundColor getRed:&r green:&g blue:&b alpha:&a]
            ? [NSString stringWithFormat:@" bg=%02X%02X%02X/%.2f", (int)(r * 255), (int)(g * 255), (int)(b * 255), a] : @"";
        NSString *text = [v respondsToSelector:@selector(text)] ? [(id)v text] : nil;
        if (![text isKindOfClass:NSString.class]) text = nil;
        // The font that really draws the text (YYLabel: the first run of its layout) — what a
        // "font not applied" report needs.
        NSString *fontNote = @"";
        @try {
            id font = nil;
            id layout = [v respondsToSelector:NSSelectorFromString(@"textLayout")] ? [v valueForKey:@"textLayout"] : nil;
            NSAttributedString *at = [layout respondsToSelector:@selector(text)] ? [layout valueForKey:@"text"] : nil;
            if ([at isKindOfClass:NSAttributedString.class] && at.length) {
                font = [at attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
                if (!text) text = at.string;
            }
            if (!font && text && [v respondsToSelector:@selector(font)]) font = [(id)v font];
            if ([font isKindOfClass:UIFont.class])
                fontNote = [NSString stringWithFormat:@" font=%@/%.0f", ((UIFont *)font).fontName, ((UIFont *)font).pointSize];
        } @catch (__unused NSException *e) {}
        [out appendFormat:@"%*s%@ (%.0f,%.0f %.0fx%.0f)%@%@%@%@%@%@\n", depth, "", NSStringFromClass(v.class),
            w.origin.x, w.origin.y, w.size.width, w.size.height,
            v.hidden ? @" HIDDEN" : @"", v.alpha < 1 ? [NSString stringWithFormat:@" a=%.2f", v.alpha] : @"", bg,
            v.layer.mask ? @" MASK" : @"",
            v.layer.cornerRadius > 0 ? [NSString stringWithFormat:@" r=%.0f%@", v.layer.cornerRadius, v.layer.masksToBounds ? @"c" : @""] : @"", [NSString stringWithFormat:@"%@%@", text.length ? [NSString stringWithFormat:@" '%@'", [text substringToIndex:MIN(30u, text.length)]] : @"", fontNote]];
        (*lines)++;
        if (v.hidden) return;
        NSString *cls = NSStringFromClass(v.class);
        if (gLayerDumps < 6 && ([cls isEqualToString:@"TTKStoryAvatarView"] || [cls containsString:@"AvatarRingView"])) {
            gLayerDumps++;
            CLDDumpLayer(v.layer, depth + 1, out, lines);
            return;   // its views are in the layer tree
        }
        for (UIView *s in v.subviews) CLDDumpView(s, depth + 1, top, out, lines);
    }
}

NSString *CLDUIDump(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"UnityTok UI dump (whole screen)\n"];
    CGFloat top = 0;
    NSUInteger lines = 0;
    gLayerDumps = 0;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *win in ((UIWindowScene *)s).windows) {
            [out appendFormat:@"== %@ level=%.0f%@\n", NSStringFromClass(win.class), win.windowLevel, win.hidden ? @" HIDDEN" : @""];
            if (!win.hidden) CLDDumpView(win, 0, top, out, &lines);
        }
    }
    return out;
}

// Header (versions + feature flags) + the log ring; this is what the user pastes back.
- (NSString *)logReport {
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    NSMutableString *r = [NSMutableString stringWithFormat:@"UnityTok %@ · TikTok %@ (%@) · iOS %@ · %@\n",
        CLDVersionString(), info[@"CFBundleShortVersionString"], info[@"CFBundleVersion"],
        UIDevice.currentDevice.systemVersion, UIDevice.currentDevice.model];
    [r appendString:UnityTokDisplayDiagnostics()];
    [r appendString:@"----\n"];
    [r appendString:[CLDLogger dump]];
    // 2.1.30: what the last crashes wrote (CLDCrashCatch.m), newest first.
    NSString *crashes = CLDCrashReportText(3);
    if (crashes) { [r appendString:CLDL(@"\n==== прошлые вылеты ====\n")]; [r appendString:crashes]; }
    return r;
}

- (void)shareLogs {
    [self saveDiagnostic:[self logReport] name:@"UnityTok-log.txt"];   // Files window, pick a folder
}

// Everything a bug report needs in one file: versions + settings + the log, the streak
// journal, and the screen under the menu (with the fonts that draw each text).
- (void)shareDeveloperReport {
    NSMutableString *r = [NSMutableString stringWithString:[self logReport]];
    [r appendString:CLDL(@"\n==== журнал огонька ====\n")];
    [r appendString:[CLDStreak.shared.journalLines componentsJoinedByString:@"\n"]];
    [r appendString:CLDL(@"\n==== снимок экрана под меню ====\n")];
    [r appendString:self.uiSnapshot ?: CLDUIDump()];
    [self saveDiagnostic:r name:@"UnityTok-report.txt"];
}

- (void)shareUISnapshot {
    [self saveDiagnostic:self.uiSnapshot ?: CLDUIDump() name:@"UnityTok-ui.txt"];
}

// Saved to the app's own Documents/UnityTok (0.42): with UIFileSharingEnabled the folder is in
// the Files app (На iPhone → TikTok → UnityTok) — a way to get the report out with no system
// file window inside TikTok at all (those hang on the owner's phone; the cause is not known).
// 0.57 (owner: «нужно, чтобы открывался проводник и ты выбирал, куда сохранить»): the file is
// written to a temporary folder and the system Files window opens at once in export mode — pick
// any folder, «Сохранить». 0.58: no silent copy anywhere (owner) — only where you choose.
- (void)saveDiagnostic:(NSString *)text name:(NSString *)name {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSError *err = nil;
    NSURL *tmpDir = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"UnityTok-export"] isDirectory:YES];
    [fm createDirectoryAtURL:tmpDir withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *file = [tmpDir URLByAppendingPathComponent:name];
    [fm removeItemAtURL:file error:nil];
    BOOL saved = [text writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&err];
    if (!saved) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Ошибка сохранения") subtitle:err.localizedDescription
                          actions:@[CLDL(@"Скопировать текст"), CLDL(@"Закрыть")] symbols:nil destructive:-1 onPick:^(NSInteger i) {
            if (i == 0) UIPasteboard.generalPasteboard.string = text;
        }];
        return;
    }
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
    picker.shouldShowFileExtensions = YES;
    CLDLog(@"export: opening Files to save %@", name);
    [CLDPickerHost present:picker from:self];
}
- (void)shareFile:(NSURL *)url {
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    vc.popoverPresentationController.sourceView = self.view;
    vc.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMaxY(self.view.bounds) - 40, 1, 1);
    [self presentWhenFree:vc tries:0];   // a closing sheet made it silently fail now and then
}

#pragma mark - Обложки и конаты

- (NSString *)languageName {
    NSDictionary *n = @{@"en": @"English", @"ru": @"Русский", @"uk": @"Українська", @"be": @"Беларуская", @"kk": @"Қазақша"};
    NSString *set = [CLDSettings.shared objectForKey:@"app.language"];
    NSString *name = n[CLDLang()] ?: @"English";
    if (![set isKindOfClass:NSString.class] || !n[set]) return [NSString stringWithFormat:@"%@ · %@", CLDL(@"как в TikTok"), name];
    return name;
}

// «Офлайн-видео» убрано из меню (0.54) — выбор теперь в самом экране TikTok «Видео офлайн»
// (CLDExtras.x, карточка-футер под списком TikTok).

// 0.70: where the new tab bar's «+» goes (tabbar.plus; CLDM3Hook.x).
- (NSArray<NSString *> *)plusModeNames {
    return @[CLDL(@"В таббаре"), CLDL(@"Скрыть"), CLDL(@"Сверху слева"), CLDL(@"Сверху справа")];
}
- (NSString *)plusModeName { return [self nameIn:[self plusModeNames] at:[CLDSettings.shared integerForKey:@"tabbar.plus"]]; }

// 0.71 (owner: «в настройках кнопки «+» сделай превью, где она будет»): a little phone for each
// choice — the top row (LIVE · tabs · search), the capsule tab bar, and the «+» where it goes.
- (UIImage *)plusPreviewImage:(NSInteger)mode {
    CLDTheme *t = CLDTheme.shared;
    CGSize sz = CGSizeMake(40, 56);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:sz] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        UIColor *acc = t.accentBright, *muted = [t.textMuted colorWithAlphaComponent:0.6];
        CGRect phone = CGRectMake(2, 1, sz.width - 4, sz.height - 2);
        [[UIColor colorWithWhite:0 alpha:0.35] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:phone cornerRadius:7] fill];
        [[t.textMuted colorWithAlphaComponent:0.45] setStroke];
        UIBezierPath *edge = [UIBezierPath bezierPathWithRoundedRect:phone cornerRadius:7];
        edge.lineWidth = 1; [edge stroke];
        // top row: LIVE, two tab titles, search
        [muted setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6, 6, 3.5, 3.5)] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(12, 6.5, 6, 2.5) cornerRadius:1.2] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(20, 6.5, 8, 2.5) cornerRadius:1.2] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(sz.width - 9.5, 6, 3.5, 3.5)] fill];
        // the capsule tab bar
        CGRect cap = CGRectMake(5, sz.height - 11, sz.width - 10, 7);
        [t.surface2 setFill];
        [[UIBezierPath bezierPathWithRoundedRect:cap cornerRadius:3.5] fill];
        NSInteger n = mode == 0 ? 5 : 4;
        CGFloat step = cap.size.width / n;
        for (NSInteger i = 0; i < n; i++) {
            CGFloat x = cap.origin.x + step * (i + 0.5);
            if (mode == 0 && i == 2) {
                [acc setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x - 3, cap.origin.y + 0.5, 6, 6) cornerRadius:2] fill];
                continue;
            }
            [muted setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 1.4, cap.origin.y + 2.1, 2.8, 2.8)] fill];
        }
        if (mode >= 2) {   // under LIVE (left) or search (right)
            CGFloat x = mode == 2 ? 5 : sz.width - 13;
            [acc setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, 12.5, 8, 8)] fill];
            [t.bg setFill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(x + 3.4, 14, 1.2, 5)] fill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(x + 1.5, 15.9, 5, 1.2)] fill];
        }
    }];
}

// 0.84: frame kinds offered — none, the pictures, then one per badge the user holds (101…).
- (NSArray<NSNumber *> *)frameKinds {
    NSMutableArray *k = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self frameNames].count; i++) [k addObject:@(i)];
    return k;
}
- (NSString *)frameNameFor:(NSInteger)kind {
    return [self nameIn:[self frameNames] at:kind];
}
- (NSString *)autoPhotoSummary {
    if (![CLDSettings.shared boolForKey:@"autoScroll.photos"]) return CLDL(@"не листать");
    double v = [[CLDSettings.shared objectForKey:@"autoScroll.photoSeconds"] doubleValue] ?: 3;
    return [NSString stringWithFormat:CLDL(@"%.0f с"), v];
}
- (NSString *)autoScrollSummary {
    if ([CLDSettings.shared integerForKey:@"autoScroll.mode"] == 1) return CLDL(@"целиком");
    double v = [[CLDSettings.shared objectForKey:@"autoScroll.seconds"] doubleValue] ?: 15;
    return [NSString stringWithFormat:CLDL(@"%.0f с"), v];
}
- (NSArray<NSString *> *)frameNames {
    // 0.69 (owner): «Котик» is «Мэй Мэй» now; Yui Hirasawa and Boykisser added.
    return @[CLDL(@"Без рамки"), CLDL(@"Коната"), CLDL(@"Мэй Мэй"), CLDL(@"Юи Хирасава"), CLDL(@"Бойкиссер")];   // index = avatar.frame
}

- (NSString *)styleName { return CLDTheme.shared.designName; }
- (NSArray<NSString *> *)designNames { return @[@"Material Expressive", @"Nothing UI", @"NewYear UI"]; }
// 0.85: a small preview of each design system for the picker.
- (UIImage *)designPreview:(NSInteger)i {
    if(i<2)return UTSwitchPreview(i==1);
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(30, 30)];
    UIColor *acc = i == 2 ? [CLDTheme colorFromHex:0xA7E8B0] : CLDTheme.shared.accentBright;
    return [r imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        if(i==0){
            [acc setFill];[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,6,30,18) cornerRadius:9] fill];
            [CLDTheme.shared.bg setFill];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(13,7.5,15,15)] fill];
            UIBezierPath *tick=[UIBezierPath bezierPath];
            [tick moveToPoint:CGPointMake(17,15)];[tick addLineToPoint:CGPointMake(19.5,17.4)];[tick addLineToPoint:CGPointMake(24,12.5)];
            tick.lineWidth=1.8;tick.lineCapStyle=kCGLineCapRound;tick.lineJoinStyle=kCGLineJoinRound;[acc setStroke];[tick stroke];
            return;
        }
        if (i == 1) {
            UIColor *ink = CLDTheme.shared.textPrimary;
            [[ink colorWithAlphaComponent:0.14] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 7, 28, 16) cornerRadius:8] fill];
            [ink setFill];
            for (NSInteger row = 0; row < 3; row++) {
                for (NSInteger col = 0; col < 3; col++) {
                    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6 + col * 4, 10 + row * 4, 2, 2)] fill];
                }
            }
            [[CLDTheme colorFromHex:0xD71921] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(21, 12, 4, 4)] fill];
        } else {
            [acc setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 7, 28, 16) cornerRadius:8] fill];
            CGFloat x = 16;
            [UIColor.whiteColor setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, 10, 10, 10) cornerRadius:5] fill];
            if (i == 2) [[UIImage imageNamed:@"ut_santa"] drawInRect:CGRectMake(x-1, 3, 14, 10)];
        }
    }];
}

#pragma mark - Мой ник и мои значки (me.json)

- (NSArray<NSString *> *)paletteHex { return @[@"", @"#FF453A", @"#FF9F0A", @"#FFD60A", @"#30D158", @"#64D2FF", @"#0A84FF", @"#BF5AF2", @"#FF6FB5"]; }
- (NSArray<NSString *> *)paletteNames {
    return @[CLDL(@"Обычный"), CLDL(@"Красный"), CLDL(@"Оранжевый"), CLDL(@"Жёлтый"), CLDL(@"Зелёный"), CLDL(@"Голубой"), CLDL(@"Синий"), CLDL(@"Фиолетовый"), CLDL(@"Розовый")];
}

- (double)spinSeconds {
    double v = [[CLDSettings.shared objectForKey:@"avatar.spinSpeed"] doubleValue];
    return v >= 1 && v <= 30 ? v : 8;
}

- (NSArray<NSString *> *)hashtags {
    id v = [CLDSettings.shared objectForKey:@"feed.hashtags"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}

// 2.1.4: «Пропуск спонсоров» — which sponsors are skipped (each on by default) and the user's own words.
- (NSString *)sponsorsSummary {
    NSUInteger on = 0;
    for (NSString *sid in CLDSponsorIDs()) if (![[CLDSettings.shared objectForKey:[@"sponsor.off." stringByAppendingString:sid]] boolValue]) on++;
    id extra = [CLDSettings.shared objectForKey:@"sponsor.extra"];
    NSUInteger ex = [extra isKindOfClass:NSArray.class] ? [extra count] : 0;
    return ex ? [NSString stringWithFormat:CLDL(@"%lu + %lu своих"), (unsigned long)on, (unsigned long)ex] : [NSString stringWithFormat:@"%lu", (unsigned long)on];
}
- (void)pickSponsors {
    NSArray<NSString *> *ids = CLDSponsorIDs();
    NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
    for (NSString *sid in ids) {
        [names addObject:CLDSponsorName(sid)];
        [states addObject:@(![[CLDSettings.shared objectForKey:[@"sponsor.off." stringByAppendingString:sid]] boolValue])];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Какие спонсоры") subtitle:CLDL(@"узнаются по звуку вставки, свои названия по субтитрам TikTok")
                           items:names states:states emptyText:@"" onToggle:^(NSInteger i, BOOL on) {
        [CLDSettings.shared setBool:!on forKey:[@"sponsor.off." stringByAppendingString:ids[(NSUInteger)i]]];
        [ws rebuild];
    }];
}
// 2.1.8: the badge server binds an account to the device that wrote first.
- (NSArray<NSString *> *)sponsorPhrases {
    id v = [CLDSettings.shared objectForKey:@"sponsor.phrases"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (NSInteger)sponsorPhraseStep {
    NSInteger st = [CLDSettings.shared integerForKey:@"sponsor.phraseSkip"];
    return st >= 5 && st <= 60 ? st : 15;
}
- (NSString *)sponsorPhrasesSummary {
    NSArray *p = [self sponsorPhrases];
    if (!p.count) return CLDL(@"не заданы: видео с вашей фразой пропускается дальше");
    return [NSString stringWithFormat:CLDL(@"%lu: %@"), (unsigned long)p.count, [p componentsJoinedByString:@", "]];
}
- (void)editSponsorPhrases {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Фразы через запятую") placeholder:CLDL(@"например: переходи по ссылке, мой промокод")
                           text:[[self sponsorPhrases] componentsJoinedByString:@", "] onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",;\n"]]) {
            NSString *x = [w stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (x.length >= 3) [out addObject:x];
        }
        [CLDSettings.shared setObject:out.array forKey:@"sponsor.phrases"];
        [ws rebuild];
    }];
}
- (void)editSponsorWords {
    id v = [CLDSettings.shared objectForKey:@"sponsor.extra"];
    NSArray *t = [v isKindOfClass:NSArray.class] ? v : @[];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Свои спонсоры через запятую") placeholder:CLDL(@"например: хайп дроп, мега впн")
                           text:[t componentsJoinedByString:@", "] onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",;\n"]]) {
            NSString *x = [w stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (x.length >= 3) [out addObject:x];
        }
        [CLDSettings.shared setObject:out.array forKey:@"sponsor.extra"];
        [ws rebuild];
    }];
}

// 2.1.4: «Фон комментариев» — a photo, a GIF or a video from Files (Documents/UnityTok first, as everywhere in the menu).
- (void)pickCommentBackground {
    __weak typeof(self) ws = self;
    BOOL has = [[CLDSettings.shared objectForKey:@"comments.bg"] length] > 0;
    NSArray *acts = has ? @[CLDL(@"Фото из галереи"), CLDL(@"Файл: фото, GIF или видео"), CLDL(@"Убрать фон")]
                        : @[CLDL(@"Фото из галереи"), CLDL(@"Файл: фото, GIF или видео")];
    [CLDSheet showActionsFrom:self title:CLDL(@"Фон комментариев") subtitle:CLDL(@"под комментариями; видео — без звука, по кругу")
                      actions:acts symbols:has ? @[@"photo", @"folder", @"trash"] : @[@"photo", @"folder"] destructive:has ? 2 : -1 onPick:^(NSInteger i) {
        if (i == 2) { CLDCommentBGSet(nil); [ws rebuild]; return; }
        if (i == 0) {
            CLDPickPhoto(ws, ^(UIImage *img) {
                NSData *jpg = UIImageJPEGRepresentation(img, 0.9);
                NSURL *tmp = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"cld-comments-bg.jpg"]];
                if ([jpg writeToURL:tmp atomically:YES]) CLDCommentBGSet(tmp);
                [ws rebuild];
            });
            return;
        }
        [ws whenNoSheet:^{
            CLDPickLocalFile(ws, CLDL(@"Фон комментариев"), @[@"jpg", @"jpeg", @"png", @"heic", @"gif", @"webp", @"mp4", @"mov", @"m4v"], ^(NSURL *url) {
                if (url) CLDCommentBGSet(url);
                [ws rebuild];
            }, nil);
        } tries:0];
    }];
}

// 2.1.4: a list of @handles kept lowercase without «@» (blocked authors, chats under the password).
- (NSArray<NSString *> *)handlesFor:(NSString *)key {
    id v = [CLDSettings.shared objectForKey:key];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (NSString *)handlesSummary:(NSString *)key {
    NSArray *t = [self handlesFor:key];
    if (!t.count) return CLDL(@"нет");
    return t.count <= 2 ? [@"@" stringByAppendingString:[t componentsJoinedByString:@" @"]] : [NSString stringWithFormat:CLDL(@"%lu шт."), (unsigned long)t.count];
}
- (void)editHandles:(NSString *)key title:(NSString *)title {
    NSArray *t = [self handlesFor:key];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:title placeholder:@"@user1 @user2"
                           text:t.count ? [@"@" stringByAppendingString:[t componentsJoinedByString:@" @"]] : nil onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        NSCharacterSet *sep = [NSCharacterSet characterSetWithCharactersInString:@" ,;\n\t@"];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:sep]) if (w.length) [out addObject:w];
        [CLDSettings.shared setObject:out.array forKey:key];
        [ws rebuild];
    }];
}
// «Пароль на TikTok»: set (password + code word), change, or switch off — the current password first.
// 2.1.6: the code is made on the lock's own passcode screen (keypad and dots, or a letters password), then the code
// word that can reset it.
void CLDLockCreateCode(void (^done)(NSString *code));
- (void)editAppLock {
    BOOL chatsOnly=CLDLockIsSet() && ![CLDSettings.shared boolForKey:@"privacy.lock"];
    __weak typeof(self) ws = self;
    void (^setNew)(void) = ^{
        CLDLockCreateCode(^(NSString *pass) {
            if (pass.length < 4) return;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [CLDSheet showTextFieldFrom:ws title:CLDL(@"Кодовое слово для сброса") placeholder:CLDL(@"запомни его") text:nil onDone:^(NSString *word) {
                    CLDLockSet(pass, word);
                    if(chatsOnly)[CLDSettings.shared setBool:NO forKey:@"privacy.lock"];
                    [ws rebuild];
                }];
            });
        });
    };
    if (!CLDLockIsSet()) { setNew(); return; }
    BOOL appLocked=[CLDSettings.shared boolForKey:@"privacy.lock"];
    [CLDSheet showActionsFrom:self title:CLDL(@"Пароль на TikTok") subtitle:CLDL(@"Для изменения введи текущий код. Удаление кода снимет защиту и с чатов.")
                      actions:@[appLocked?CLDL(@"Оставить только для чатов"):CLDL(@"Включить на весь TikTok"), CLDL(@"Сменить пароль"), CLDL(@"Удалить код везде")] symbols:@[@"lock.shield", @"key", @"lock.open"] destructive:2 onPick:^(NSInteger i) {
        CLDLockPrompt(^{
            if (i == 1) { setNew(); return; }
            if (i == 0) [CLDSettings.shared setBool:!appLocked forKey:@"privacy.lock"];
            else CLDLockSet(nil, nil);
            [ws rebuild];
        });
    }];
}

- (NSString *)hashtagsSummary {
    NSArray *t = [self hashtags];
    if (!t.count) return CLDL(@"нет");
    return t.count <= 2 ? [@"#" stringByAppendingString:[t componentsJoinedByString:@" #"]] : [NSString stringWithFormat:CLDL(@"%lu шт."), (unsigned long)t.count];
}

// The list as text: «#tag1 #tag2 …» (spaces / commas / new lines), saved lowercase, no «#».
- (void)editHashtags {
    NSArray *t = [self hashtags];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Хэштеги через пробел") placeholder:CLDL(@"#спойлер #хоррор")
                           text:t.count ? [@"#" stringByAppendingString:[t componentsJoinedByString:@" #"]] : nil onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        NSCharacterSet *sep = [NSCharacterSet characterSetWithCharactersInString:@" ,;\n\t#"];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:sep]) if (w.length) [out addObject:w];
        [CLDSettings.shared setObject:out.array forKey:@"feed.hashtags"];
        if (out.count) [CLDSettings.shared setBool:YES forKey:@"feature.hashtagFilter"];
        [ws rebuild];
    }];
}

- (CGFloat)coverRadius {
    id r = [CLDSettings.shared objectForKey:@"covers.radius"];
    return [r respondsToSelector:@selector(doubleValue)] ? MIN(24, MAX(4, [r doubleValue])) : 12;
}

- (CGFloat)konataVolume {
    id v = [CLDSettings.shared objectForKey:@"konata.volume"];
    return [v respondsToSelector:@selector(doubleValue)] ? MIN(1, MAX(0, [v doubleValue])) : 0.8;
}

// After a sound / picture import: the menu shows the new value, a problem gets a short note.
- (void)konataStatus:(NSString *)status {
    [self rebuild];
    if (!status.length) return;
    BOOL bad = [status hasPrefix:@"Не "] || [status hasPrefix:CLDL(@"Не удалось сохранить звук")] || [status hasPrefix:CLDL(@"Не удалось прочитать этот звук")];
    if (!bad) return;
    [CLDSheet showActionsFrom:self title:status subtitle:nil actions:@[CLDL(@"Понятно")]
                      symbols:@[@"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
}

#pragma mark - Свой шрифт
#import "UTAssetNames.h"

// Keep the previous font until the replacement has been copied successfully.
- (NSURL *)utStoreTextFont:(NSURL *)source name:(NSString *)name {
    if (!UTValidTextFont(name)) return nil;
    NSURL *destination = UTAssetFile([self fontsDir], name);
    if (!destination) return nil;
    NSData *data = [NSData dataWithContentsOfURL:source options:NSDataReadingMappedIfSafe error:nil];
    if (!data.length || ![data writeToURL:destination atomically:YES]) return nil;
    [self removeOldFontExcept:name];
    [CLDSettings.shared setQuietObject:name forKey:@"ut.localTextFont"];
    return destination;
}

// A font shipped inside the app (2.1.48: the owner's Minecraft) becomes the own font in one tap.
- (void)useBundledFont:(NSString *)res as:(NSString *)fileName {
    NSString *src = [NSBundle.mainBundle pathForResource:res ofType:@"ttf"];
    if (!src) { CLDLog(@"font: %@ is not in the app", res); return; }
    if (![self utStoreTextFont:[NSURL fileURLWithPath:src] name:fileName]) return;
    [CLDSettings.shared setBool:YES forKey:@"font.customCyrillic"];
    [CLDSettings.shared setObject:fileName forKey:@"font.custom"];
    [CLDSettings.shared setInteger:4 forKey:@"font.family"];
    [CLDSettings.shared setBool:YES forKey:kFlagGlobalFont];
    CLDLog(@"font: %@ set from the app", fileName);
    [self rebuild];
    [self askFontRestartWhenFree:0];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    _pickingSettings = NO;
    CLDLog(@"picker: cancelled");
}

- (NSURL *)fontsDir {
    return CLDFilesDir(@"fonts");
}

// 0.61 (owner: «шрифт импортируешь — выбираешь файл из проводника»): the system Files window
// opens at once (any font file: .ttf / .otf / .ttc / .otc). It takes ~1 s to appear — that is the
// Files service itself (owner's picker traces 0.59–0.60: the app never stalled).
- (void)presentFontPicker {
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFont] asCopy:YES];
    p.delegate = self;
    p.allowsMultipleSelection = NO;
    [CLDPickerHost present:p from:self];
}
- (void)importFont {
    _pickingEmoji = NO;
    _pickingSettings = NO;
    [self presentFontPicker];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (controller && (controller.documentPickerMode == UIDocumentPickerModeExportToService ||
        controller.documentPickerMode == UIDocumentPickerModeMoveToService)) {
        CLDLog(@"picker: report exported (%lu)", (unsigned long)urls.count);
        return;
    }
    NSURL *src = urls.firstObject;
    if (_pickingSettings) { _pickingSettings = NO; if (src) [self importSettingsFrom:src]; return; }
    if (_pickingEmoji) { _pickingEmoji = NO; if (src) [self installEmojiFrom:src name:@"custom" downloaded:NO]; return; }
    if (!src) return;
    // Reject anything CoreText can't read before it becomes the global font.
    CFArrayRef descs = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)src);
    BOOL ok = descs && CFArrayGetCount(descs) > 0;
    if (descs) CFRelease(descs);
    if (!ok) { CLDLog(@"font import: not a font: %@", src.lastPathComponent); return; }

    NSURL *dst = [self utStoreTextFont:src name:src.lastPathComponent];
    if (!dst) { CLDLog(@"font import: invalid name or copy failed"); return; }
    CFArrayRef d2 = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)dst);
    NSCharacterSet *cs = d2 && CFArrayGetCount(d2) ? CFBridgingRelease(CTFontDescriptorCopyAttribute(
        (CTFontDescriptorRef)CFArrayGetValueAtIndex(d2, 0), kCTFontCharacterSetAttribute)) : nil;
    if (d2) CFRelease(d2);
    BOOL cyr = [cs isKindOfClass:NSCharacterSet.class] && [cs characterIsMember:0x0430] && [cs characterIsMember:0x044F];
    [CLDSettings.shared setBool:cyr forKey:@"font.customCyrillic"];
    [CLDSettings.shared setObject:dst.lastPathComponent forKey:@"font.custom"];
    [CLDSettings.shared setInteger:4 forKey:@"font.family"];
    [CLDSettings.shared setBool:YES forKey:kFlagGlobalFont];
    CLDLog(@"font import: %@ (Cyrillic: %d)", dst.lastPathComponent, cyr);
    [self rebuild];
    if (!cyr) {
        __weak typeof(self) ws = self;
        [CLDSheet showActionsFrom:self title:CLDL(@"В шрифте нет кириллицы")
                         subtitle:CLDL(@"Латиница и цифры будут этим шрифтом, а русский текст iOS нарисует системным — в комментариях, подписях и меню. Нужен файл шрифта с кириллицей (Cyrillic).")
                          actions:@[CLDL(@"Понятно")] symbols:@[@"exclamationmark.triangle"] destructive:-1
                           onPick:^(__unused NSInteger i) { [ws askFontRestart]; }];
        return;
    }
    [self askFontRestart];
}

// TikTok builds most of its fonts once at launch (and the CoreText path is only wired
// at launch), so a font change is applied by restarting.
- (CLDRowView *)fontToggleRow {
    CLDRowView *r = [self toggleRow:@"textformat" title:CLDL(@"Шрифт везде") subtitle:CLDL(@"весь TikTok и меню мода; после перезапуска") key:kFlagGlobalFont];
    __weak typeof(self) ws = self;
    r.onToggle = ^(BOOL on) {
        [CLDSettings.shared setBool:on forKey:kFlagGlobalFont];
        [ws rebuild];
        [ws askFontRestart];
    };
    return r;
}

// Leaves to the Home screen first (looks like a normal close), then ends the process.
// 0.105 (owner: «после кнопки «перезагрузить» приложение не перезагружается»): the exit was a main-queue timer 0.45 s
// after going to the Home screen — iOS freezes a backgrounded app almost at once, the timer never fired, and the next
// open simply resumed the same process. A background task now keeps the process running until the exit is done, and
// the exit runs off the main queue (not held up by the suspend animation). iOS cannot open an app by itself: the
// next tap on the icon starts TikTok fresh.
- (void)relaunchApp {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    UIApplication *app = UIApplication.sharedApplication;
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithName:@"cld.relaunch" expirationHandler:^{ exit(0); }];
    (void)task;
    [CLDSettings.shared flush];
    CLDLog(@"relaunch: leaving to the Home screen, then exit");
    SEL suspend = NSSelectorFromString(@"suspend");
    if ([app respondsToSelector:suspend]) ((void (*)(id, SEL))objc_msgSend)(app, suspend);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ exit(0); });
}

// After the sheet that triggered it is gone (up to ~3 s), then the restart prompt.
- (void)askFontRestartWhenFree:(int)tries {
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) s = ws;
        if (!s.view.window) return;
        if (s.presentedViewController && tries < 12) { [s askFontRestartWhenFree:tries + 1]; return; }
        [s rebuild];
        [s askFontRestart];
    });
}

#pragma mark - Шрифт эмодзи

- (NSArray<NSString *> *)emojiIDs { return @[@"", @"twemoji", @"noto", @"blobmoji", @"custom"]; }
- (NSArray<NSString *> *)emojiNames { return @[CLDL(@"Как в TikTok"), @"Twemoji", @"Noto", @"Blobmoji", CLDL(@"Свой файл…")]; }
- (NSString *)emojiName {
    NSString *cur = [CLDSettings.shared objectForKey:@"emoji.font"] ?: @"";
    NSUInteger i = [[self emojiIDs] indexOfObject:cur];
    NSString *n = i == NSNotFound ? [self emojiNames][0] : [self emojiNames][i];
    extern BOOL CLDEmojiChosenButNotLoaded(void);
    // 0.71: chosen, but not loaded (before a restart, or the file failed — the log says why).
    if (cur.length && CLDEmojiChosenButNotLoaded()) n = [n stringByAppendingString:CLDL(@" · после перезапуска")];
    return n;
}

// 0.61: the presets come from the configured release server, re-made for iOS (Noto and Blobmoji were
// Android-only CBDT bitmaps — iOS draws none of it: converted to Apple's sbix; all three set to
// the same clip-safe size). Faster than GitHub. Twemoji keeps its original as a fallback (iOS
// draws its COLR as is). The server answer is checked: a 404 page is never taken for a font.
// 0.62 (owner: «пусть шрифты качаются с GitHub-страниц проектов»): each preset straight from its
// own project on GitHub — Twemoji (Mozilla's COLR build), Noto Color Emoji (Google Fonts repo,
// its last CBDT build v2.051), Blobmoji (its releases). 0.65: the Android ones are rebuilt for iOS on the device.
- (NSArray<NSString *> *)emojiURLsFor:(NSString *)name {
    NSDictionary *gh = @{
        @"twemoji":  @"https://github.com/mozilla/twemoji-colr/releases/download/v0.7.0/Twemoji.Mozilla.ttf",
        @"noto":     @"https://raw.githubusercontent.com/googlefonts/noto-emoji/v2.051/fonts/NotoColorEmoji.ttf",
        @"blobmoji": @"https://github.com/C1710/blobmoji/releases/latest/download/Blobmoji.ttf",
    };
    NSString *u = gh[name];
    return u ? @[u] : @[];
}

- (void)pickEmojiFont {
    __weak typeof(self) ws = self;
    NSString *cur = [CLDSettings.shared objectForKey:@"emoji.font"] ?: @"";
    // 0.67: each row shows 😀 painted by THAT font (iOS's own for «Как в TikTok»); not downloaded
    // yet → a download sign. A font iOS can't paint shows no picture — you see it before choosing.
    NSMutableArray<UIImage *> *previews = [NSMutableArray array];
    UIImage *dl = [UIImage systemImageNamed:@"arrow.down.circle"];
    for (NSString *id_ in [self emojiIDs]) {
        UIImage *p = nil;
        if (!id_.length) {
            p = CLDEmojiSystemPreview();
        } else {
            NSURL *u = CLDEmojiFileFor(id_);
            p = u ? CLDEmojiPreview(u) : nil;
        }
        [previews addObject:p ?: dl];
    }
    [CLDSheet showOptionsFrom:self title:CLDL(@"Шрифт эмодзи") options:[self emojiNames] images:previews
                     selected:(NSInteger)[[self emojiIDs] indexOfObject:cur] onPick:^(NSInteger i) {
        NSString *name = [ws emojiIDs][(NSUInteger)i];
        if (!name.length) {
            [CLDSettings.shared setObject:@"" forKey:@"emoji.font"];
            [ws rebuild]; [ws askFontRestart];
            return;
        }
        NSURL *have = CLDEmojiFileFor(name);
        if (have && CLDEmojiFileUsable(have)) { [ws useEmoji:name]; return; }
        if ([name isEqualToString:@"custom"]) {
            // 0.73 (owner: «при импорте своего шрифта эмодзи либо не открывается проводник, либо всё
            // зависает»): opened once this list is really gone (not after a fixed 0.4 s), and first the
            // font files in Files → UnityTok → import — the system Files window only on request.
            [ws whenNoSheet:^{
                typeof(self) s0 = ws;
                if (!s0) return;
                CLDPickLocalFile(s0, CLDL(@"Свой шрифт эмодзи"), @[@"ttf", @"otf", @"ttc"],
                                 ^(NSURL *u) { [ws installEmojiFrom:u name:@"custom" downloaded:NO]; },
                                 ^{
                    typeof(self) s1 = ws;
                    if (!s1) return;
                    s1->_pickingSettings = NO;
                    s1->_pickingEmoji = YES;   // the delegate installs it as the emoji font
                    [s1 presentFontPicker];
                });
            } tries:0];
            return;
        }
        [ws downloadEmoji:name];
    }];
}

- (void)downloadEmoji:(NSString *)name {
    NSArray<NSString *> *urls = [self emojiURLsFor:name];
    CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
    [hud setTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"скачиваю…")];
    [self downloadEmoji:name urls:urls index:0 hud:hud];
}

- (void)downloadEmoji:(NSString *)name urls:(NSArray<NSString *> *)urls index:(NSUInteger)i hud:(CLDDownloadHUD *)hud {
    if (i >= urls.count) { [hud failWithTitle:CLDL(@"Не удалось скачать шрифт")]; return; }
    NSURL *url = [NSURL URLWithString:urls[i]];
    __weak typeof(self) ws = self;
    [[NSURLSession.sharedSession downloadTaskWithURL:url completionHandler:^(NSURL *loc, NSURLResponse *r, NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        NSURL *tmp = nil;
        if (loc && !e && code == 200) {
            tmp = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"emoji-dl.ttf"]];
            [NSFileManager.defaultManager removeItemAtURL:tmp error:nil];
            if (![NSFileManager.defaultManager moveItemAtURL:loc toURL:tmp error:nil]) tmp = nil;
        }
        CLDLog(@"emoji font: %@ → HTTP %ld%@", url.host, (long)code, tmp ? @"" : @" (next source)");
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) s = ws;
            if (!tmp) { [s downloadEmoji:name urls:urls index:i + 1 hud:hud]; return; }
            [hud finishWithTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"скачан")];
            [s installEmojiFrom:tmp name:name downloaded:YES];
        });
    }] resume];
}

// 0.65: Android-only colour fonts (CBDT — Noto, Blobmoji, any imported one) are rebuilt for iOS on
// the device (CLDConvertCBDTToSbix, in the background), then checked like any other font.
- (void)installEmojiFrom:(NSURL *)src name:(NSString *)name downloaded:(BOOL)downloaded {
    if (!UTValidEmojiChoice(name) || !name.length) return;
    NSString *pe = src.pathExtension.lowercaseString;
    NSString *ext = [@[@"otf", @"ttc", @"otc"] containsObject:pe] ? pe : @"ttf";
    NSURL *dst = UTAssetFile(CLDEmojiDir(), [NSString stringWithFormat:@"emoji-%@.%@", name, ext]);
    if (!dst) return;
    NSData *raw = [NSData dataWithContentsOfURL:src options:NSDataReadingMappedIfSafe error:nil];
    if (!raw) return;
    BOOL android = CLDFontIsCBDT(raw);
    CLDDownloadHUD *hud = nil;
    if (android) {
        hud = [CLDDownloadHUD showInKeyWindow];
        [hud setTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"переделываю для iOS…")];
    }
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *conv = android ? CLDConvertCBDTToSbix(raw) : nil;
        // 0.69: no gaps after ❤️ / between emoji — joiner / selector / space widths fixed (any font).
        NSData *spaced = CLDEmojiFixSpacing(conv ?: raw);
        if (spaced) conv = spaced;
        NSURL *temp = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
            URLByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:ext]];
        NSData *bytes = conv ?: raw;
        BOOL ok = [bytes writeToURL:temp atomically:YES];
        BOOL usable = ok && CLDEmojiFileUsable(temp);
        UTRemoveAssetFile(temp);
        if (usable) {
            ok = [bytes writeToURL:dst atomically:YES];
            if (ok) for (NSString *e in @[@"ttf", @"otf", @"ttc", @"otc"]) {
                if (![e isEqual:ext]) UTRemoveAssetFile(UTAssetFile(CLDEmojiDir(), [NSString stringWithFormat:@"emoji-%@.%@", name, e]));
            }
            usable = ok;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) s = ws;
            if (android) { if (usable) [hud finishWithTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"готов")]; else [hud failWithTitle:CLDL(@"Шрифт не подходит")]; }
            if (!s || !ok) return;
            if (!usable) {
                [CLDSheet showActionsFrom:s title:CLDL(@"Шрифт не подходит")
                                 subtitle:CLDL(@"В этом файле iOS не нашла эмодзи, которые умеет рисовать. Нужен цветной шрифт формата sbix или COLR.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
                return;
            }
            [s useEmoji:name];
        });
    });
}

- (void)useEmoji:(NSString *)name {
    [CLDSettings.shared setObject:name forKey:@"emoji.font"];
    [self rebuild];
    [self askFontRestart];
}

// 0.75 (owner: «окно о перезагрузке мгновенно закрывается, и мод зависает»): it was shown from inside
// the emoji list's pick callback, while that list was still closing — the new sheet went with it and
// the screen stayed blocked. Now only after the list is really gone (as «Своя тема», 0.72).
- (void)unityTokPerformancePrompt {
    __weak typeof(self) weak=self;
    dispatch_async(dispatch_get_main_queue(),^{
        if(!weak.view.window || weak.presentedViewController || !CLDPerfMode())return;
        [CLDSheet showActionsFrom:weak title:@"Перезапустить UnityTok?" subtitle:@"Режим производительности включён. Чтобы остановить уже запущенные эффекты, можно закрыть UnityTok и открыть его снова." actions:@[@"Закрыть UnityTok",@"Позже"] symbols:@[@"arrow.clockwise",@"clock"] destructive:-1 onPick:^(NSInteger i){if(i==0)[weak relaunchApp];}];
    });
}
- (void)utSuggestRestart {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(utShowAccentPrompt) object:nil];
    [self performSelector:@selector(utShowAccentPrompt) withObject:nil afterDelay:0.55];
}
- (void)utShowAccentPrompt {
    __weak typeof(self) ws = self;
    [self whenNoSheet:^{
        if (!ws.view.window || ws.presentedViewController || ws.navigationController.topViewController != ws) return;
        [CLDSheet showActionsFrom:ws title:CLDL(@"Перезапустить TikTok?")
            subtitle:CLDL(@"Некоторые элементы TikTok могут сохранить прежние цвета или оформление. Чтобы полностью применить изменения, закрой TikTok и открой его снова.")
            actions:@[CLDL(@"Закрыть TikTok"), CLDL(@"Позже")] symbols:@[@"arrow.clockwise", @"clock"]
            destructive:-1 onPick:^(NSInteger i) { if (i == 0) [ws relaunchApp]; }];
    } tries:0];
}
- (void)askFontRestart {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [ws whenNoSheet:^{ [ws showFontRestartSheet]; } tries:0]; });
}
- (void)showFontRestartSheet {
    __weak typeof(self) ws = self;
    if (!self.view.window) return;
    [CLDSheet showActionsFrom:self title:CLDL(@"Нужен перезапуск")
                     subtitle:CLDL(@"Шрифт применится ко всему TikTok и меню мода после перезапуска. Закрой TikTok и открой снова.")
                      actions:@[CLDL(@"Перезагрузить"), CLDL(@"Позже")] symbols:@[@"arrow.clockwise", @"clock"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i == 0) [ws relaunchApp];
    }];
}

- (void)removeOldFontExcept:(NSString *)keep {
    NSString *old = [self customFontName];
    // Imported preferences alone cannot designate a file for deletion.
    if (!UTValidTextFont(old) || ![old isEqual:[CLDSettings.shared objectForKey:@"ut.localTextFont"]]) return;
    if (keep && [old caseInsensitiveCompare:keep] == NSOrderedSame) return;
    UTRemoveAssetFile(UTAssetFile([self fontsDir], old));
    [CLDSettings.shared setQuietObject:nil forKey:@"ut.localTextFont"];
}

- (void)removeCustomFont {
    [self removeOldFontExcept:nil];
    [CLDSettings.shared setObject:nil forKey:@"font.custom"];
    if ([CLDSettings.shared integerForKey:@"font.family"] == 4) [CLDSettings.shared setInteger:0 forKey:@"font.family"];
    [self rebuild];
}

// Closing plays the opening backwards.
- (void)cldClose {
    UIView *nv = self.navigationController.view;
    nv.layer.cornerRadius = MAX(CLDScreenCornerRadius(), 34);
    nv.layer.cornerCurve = kCACornerCurveContinuous;
    nv.layer.masksToBounds = YES;
    [UIView animateWithDuration:UTTime(0.28) delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        nv.alpha = 0;
        nv.transform = CGAffineTransformMakeScale(0.88, 0.88);
    } completion:^(__unused BOOL f) { [self dismissViewControllerAnimated:NO completion:nil]; }];
}

@end
