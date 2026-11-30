//
//  UIKitIOS12Compat.m
//  Reynard
//
//  Runtime UIKit iOS 13+ -> iOS 12 compatibility shims.
//  All hooks and dynamic method additions are strictly gated on !@available(iOS 13.0, *).
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wundeclared-selector"
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static void ReynardAddClassMethod(Class cls, SEL sel, IMP imp, const char *types) {
    Class meta = object_getClass((id)cls);
    if (!class_getClassMethod(cls, sel)) {
        class_addMethod(meta, sel, imp, types);
    }
}

static void ReynardAddInstanceMethod(Class cls, SEL sel, IMP imp, const char *types) {
    if (!class_getInstanceMethod(cls, sel)) {
        class_addMethod(cls, sel, imp, types);
    }
}

static void ReynardExchangeClassMethods(Class cls, SEL originalSel, SEL swizzledSel) {
    Class meta = object_getClass((id)cls);
    Method origMethod = class_getClassMethod(cls, originalSel);
    Method swizMethod = class_getClassMethod(cls, swizzledSel);
    if (!origMethod || !swizMethod) return;

    if (class_addMethod(meta, originalSel, method_getImplementation(swizMethod), method_getTypeEncoding(swizMethod))) {
        class_replaceMethod(meta, swizzledSel, method_getImplementation(origMethod), method_getTypeEncoding(origMethod));
    } else {
        method_exchangeImplementations(origMethod, swizMethod);
    }
}

static void ReynardExchangeInstanceMethods(Class cls, SEL originalSel, SEL swizzledSel) {
    Method origMethod = class_getInstanceMethod(cls, originalSel);
    Method swizMethod = class_getInstanceMethod(cls, swizzledSel);
    if (!origMethod || !swizMethod) return;

    if (class_addMethod(cls, originalSel, method_getImplementation(swizMethod), method_getTypeEncoding(swizMethod))) {
        class_replaceMethod(cls, swizzledSel, method_getImplementation(origMethod), method_getTypeEncoding(origMethod));
    } else {
        method_exchangeImplementations(origMethod, swizMethod);
    }
}

#pragma mark - UIColor iOS 13+ Semantic Colors

static UIColor *ReynardCompatLabelColor(id self, SEL _cmd) {
    return [UIColor blackColor];
}

static UIColor *ReynardCompatSecondaryLabelColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.235 green:0.235 blue:0.263 alpha:0.6];
}

static UIColor *ReynardCompatTertiaryLabelColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.235 green:0.235 blue:0.263 alpha:0.3];
}

static UIColor *ReynardCompatQuaternaryLabelColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.235 green:0.235 blue:0.263 alpha:0.18];
}

static UIColor *ReynardCompatSystemBackgroundColor(id self, SEL _cmd) {
    return [UIColor whiteColor];
}

static UIColor *ReynardCompatSecondarySystemBackgroundColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0];
}

static UIColor *ReynardCompatTertiarySystemBackgroundColor(id self, SEL _cmd) {
    return [UIColor whiteColor];
}

static UIColor *ReynardCompatSystemGroupedBackgroundColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0];
}

static UIColor *ReynardCompatSecondarySystemGroupedBackgroundColor(id self, SEL _cmd) {
    return [UIColor whiteColor];
}

static UIColor *ReynardCompatTertiarySystemGroupedBackgroundColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0];
}

static UIColor *ReynardCompatSystemFillColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.471 green:0.471 blue:0.502 alpha:0.2];
}

static UIColor *ReynardCompatSecondarySystemFillColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.471 green:0.471 blue:0.502 alpha:0.16];
}

static UIColor *ReynardCompatTertiarySystemFillColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.463 green:0.463 blue:0.502 alpha:0.12];
}

static UIColor *ReynardCompatQuaternarySystemFillColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.455 green:0.455 blue:0.502 alpha:0.08];
}

static UIColor *ReynardCompatSeparatorColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.235 green:0.235 blue:0.263 alpha:0.29];
}

static UIColor *ReynardCompatOpaqueSeparatorColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.776 green:0.776 blue:0.784 alpha:1.0];
}

static UIColor *ReynardCompatPlaceholderTextColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.235 green:0.235 blue:0.263 alpha:0.3];
}

static UIColor *ReynardCompatLinkColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.0 green:0.478 blue:1.0 alpha:1.0];
}

static UIColor *ReynardCompatSystemGray2Color(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.682 green:0.682 blue:0.698 alpha:1.0];
}

static UIColor *ReynardCompatSystemGray3Color(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.780 green:0.780 blue:0.800 alpha:1.0];
}

static UIColor *ReynardCompatSystemGray4Color(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.820 green:0.820 blue:0.839 alpha:1.0];
}

static UIColor *ReynardCompatSystemGray5Color(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.898 green:0.898 blue:0.918 alpha:1.0];
}

static UIColor *ReynardCompatSystemGray6Color(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0];
}

static UIColor *ReynardCompatSystemIndigoColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.345 green:0.337 blue:0.839 alpha:1.0];
}

static UIColor *ReynardCompatSystemTealColor(id self, SEL _cmd) {
    return [UIColor colorWithRed:0.353 green:0.784 blue:0.980 alpha:1.0];
}

static UIColor *ReynardCompatColorWithDynamicProvider(id self, SEL _cmd, UIColor *(^provider)(UITraitCollection *)) {
    if (!provider) return [UIColor clearColor];
    UITraitCollection *traits = [UIScreen mainScreen].traitCollection ?: [[UITraitCollection alloc] init];
    return provider(traits) ?: [UIColor clearColor];
}

static UIColor *ReynardCompatResolvedColorWithTraitCollection(UIColor *self, SEL _cmd, UITraitCollection *traits) {
    (void)traits;
    return self;
}

@interface UIColor (ReynardIOS12Compat)
- (instancetype)reynard_initWithDynamicProvider:(UIColor *(^)(UITraitCollection *))provider __attribute__((objc_method_family(init)));
@end

@implementation UIColor (ReynardIOS12Compat)

- (instancetype)reynard_initWithDynamicProvider:(UIColor *(^)(UITraitCollection *))provider {
    self = ReynardCompatColorWithDynamicProvider([UIColor class], _cmd, provider);
    return self;
}

@end

#pragma mark - UITraitCollection

static UITraitCollection *ReynardCompatCurrentTraitCollection(id self, SEL _cmd) {
    return [UIScreen mainScreen].traitCollection ?: [[UITraitCollection alloc] init];
}

static void ReynardCompatPerformAsCurrentTraitCollection(UITraitCollection *self, SEL _cmd, void (^actions)(void)) {
    (void)self;
    if (actions) actions();
}

static BOOL ReynardCompatHasDifferentColorAppearance(UITraitCollection *self, SEL _cmd, UITraitCollection *other) {
    (void)self;
    (void)other;
    return NO;
}

#pragma mark - UIView / UIViewController

static NSInteger ReynardCompatOverrideUserInterfaceStyle(id self, SEL _cmd) {
    (void)self;
    return 0;
}

static void ReynardCompatSetOverrideUserInterfaceStyle(id self, SEL _cmd, NSInteger style) {
    (void)self;
    (void)style;
}

static BOOL ReynardCompatIsModalInPresentation(id self, SEL _cmd) {
    (void)self;
    return NO;
}

static void ReynardCompatSetModalInPresentation(id self, SEL _cmd, BOOL modal) {
    (void)self;
    (void)modal;
}

#pragma mark - UISearchBar

static UITextField *ReynardFindTextFieldRecursive(UIView *view) {
    for (UIView *subview in view.subviews) {
        if ([subview isKindOfClass:[UITextField class]]) {
            return (UITextField *)subview;
        }
        UITextField *found = ReynardFindTextFieldRecursive(subview);
        if (found) return found;
    }
    return nil;
}

static UITextField *ReynardCompatSearchTextField(UISearchBar *self, SEL _cmd) {
    @try {
        id field = [self valueForKey:@"searchField"];
        if ([field isKindOfClass:[UITextField class]]) {
            return (UITextField *)field;
        }
    } @catch (NSException *exception) {
        (void)exception;
    }
    return ReynardFindTextFieldRecursive(self) ?: [[UITextField alloc] initWithFrame:self.bounds];
}

#pragma mark - UIImage / UIButton

@interface UIImage (ReynardIOS12Compat)
+ (UIImage *)reynard_imageNamed:(NSString *)name;
@end

@implementation UIImage (ReynardIOS12Compat)

+ (UIImage *)reynard_imageNamed:(NSString *)name {
    UIImage *img = [self reynard_imageNamed:name];
    if (img || !name.length) {
        return img;
    }
    Class rendererClass = NSClassFromString(@"ReynardLegacySymbolRenderer");
    SEL selector = NSSelectorFromString(@"imageNamed:");
    if (rendererClass && [rendererClass respondsToSelector:selector]) {
        IMP imp = [rendererClass methodForSelector:selector];
        typedef UIImage *(*ImageNamedFn)(id, SEL, NSString *);
        return ((ImageNamedFn)imp)(rendererClass, selector, name);
    }
    return nil;
}

@end

static UIImage *ReynardRenderTintedImage(UIImage *image, UIColor *color, UIImageRenderingMode mode) {
    if (!color || image.size.width <= 0 || image.size.height <= 0) {
        return [image imageWithRenderingMode:mode];
    }
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = image.scale;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:image.size format:format];
    UIImage *tinted = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        (void)context;
        CGRect rect = CGRectMake(0, 0, image.size.width, image.size.height);
        [image drawInRect:rect];
        [color setFill];
        UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
    }];
    return [tinted imageWithRenderingMode:mode];
}

static UIImage *ReynardCompatImageWithTintColor(UIImage *self, SEL _cmd, UIColor *color) {
    (void)_cmd;
    return ReynardRenderTintedImage(self, color, UIImageRenderingModeAlwaysOriginal);
}

static UIImage *ReynardCompatImageWithTintColorMode(UIImage *self, SEL _cmd, UIColor *color, UIImageRenderingMode mode) {
    (void)_cmd;
    return ReynardRenderTintedImage(self, color, mode);
}

static UIImage *ReynardCompatImageWithConfiguration(UIImage *self, SEL _cmd, id configuration) {
    (void)configuration;
    return self;
}

static void ReynardCompatSetPreferredSymbolConfiguration(UIButton *self, SEL _cmd, id configuration, UIControlState state) {
    (void)self;
    (void)configuration;
    (void)state;
}

#pragma mark - UIBlurEffect / UIVisualEffectView

static const void *kReynardIOS12MaterialFallbackColorKey = &kReynardIOS12MaterialFallbackColorKey;
static const void *kReynardIOS12UsesFallbackSurfaceKey = &kReynardIOS12UsesFallbackSurfaceKey;

@interface UIBlurEffect (ReynardIOS12Compat)
+ (UIBlurEffect *)reynard_effectWithStyle:(UIBlurEffectStyle)style;
@end

@implementation UIBlurEffect (ReynardIOS12Compat)

+ (UIBlurEffect *)reynard_effectWithStyle:(UIBlurEffectStyle)style {
    NSInteger raw = (NSInteger)style;
    UIBlurEffectStyle mapped = style;
    UIColor *fallbackColor = nil;
    if (raw >= 6) {
        // Map iOS 13+ system material styles to iOS 12 equivalents and tag a lightweight solid fallback color
        if (raw >= 16 && raw <= 20) {
            mapped = UIBlurEffectStyleDark;
            fallbackColor = [UIColor colorWithWhite:0.14 alpha:0.95];
        } else if (raw == 6 || raw == 11) {
            mapped = UIBlurEffectStyleExtraLight;
            fallbackColor = [UIColor colorWithWhite:0.98 alpha:0.96];
        } else {
            mapped = UIBlurEffectStyleLight;
            fallbackColor = [UIColor colorWithWhite:0.96 alpha:0.97];
        }
    }
    UIBlurEffect *effect = [self reynard_effectWithStyle:mapped];
    if (effect && fallbackColor) {
        objc_setAssociatedObject(effect, kReynardIOS12MaterialFallbackColorKey, fallbackColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return effect;
}

@end

@interface UIVisualEffectView (ReynardIOS12Compat)
- (instancetype)reynard_initWithEffect:(UIVisualEffect *)effect __attribute__((objc_method_family(init)));
- (void)reynard_setEffect:(UIVisualEffect *)effect;
@end

@implementation UIVisualEffectView (ReynardIOS12Compat)

- (instancetype)reynard_initWithEffect:(UIVisualEffect *)effect {
    UIColor *fallbackColor = effect ? objc_getAssociatedObject(effect, kReynardIOS12MaterialFallbackColorKey) : nil;
    if (fallbackColor) {
        self = [self reynard_initWithEffect:nil];
        if (self) {
            self.backgroundColor = fallbackColor;
            objc_setAssociatedObject(self, kReynardIOS12UsesFallbackSurfaceKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return self;
    }
    return [self reynard_initWithEffect:effect];
}

- (void)reynard_setEffect:(UIVisualEffect *)effect {
    UIColor *fallbackColor = effect ? objc_getAssociatedObject(effect, kReynardIOS12MaterialFallbackColorKey) : nil;
    if (fallbackColor) {
        [self reynard_setEffect:nil];
        self.backgroundColor = fallbackColor;
        objc_setAssociatedObject(self, kReynardIOS12UsesFallbackSurfaceKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!effect && objc_getAssociatedObject(self, kReynardIOS12UsesFallbackSurfaceKey)) {
        self.backgroundColor = [UIColor clearColor];
        objc_setAssociatedObject(self, kReynardIOS12UsesFallbackSurfaceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [self reynard_setEffect:effect];
}

@end

#pragma mark - UITableView / UITableViewController (.insetGrouped -> .grouped)

@interface UITableView (ReynardIOS12Compat)
- (instancetype)reynard_initWithFrame:(CGRect)frame style:(UITableViewStyle)style __attribute__((objc_method_family(init)));
@end

@implementation UITableView (ReynardIOS12Compat)

- (instancetype)reynard_initWithFrame:(CGRect)frame style:(UITableViewStyle)style {
    UITableViewStyle mapped = ((NSInteger)style == 2) ? UITableViewStyleGrouped : style;
    return [self reynard_initWithFrame:frame style:mapped];
}

@end

@interface UITableViewController (ReynardIOS12Compat)
- (instancetype)reynard_initWithStyle:(UITableViewStyle)style __attribute__((objc_method_family(init)));
@end

@implementation UITableViewController (ReynardIOS12Compat)

- (instancetype)reynard_initWithStyle:(UITableViewStyle)style {
    UITableViewStyle mapped = ((NSInteger)style == 2) ? UITableViewStyleGrouped : style;
    return [self reynard_initWithStyle:mapped];
}

@end

#pragma mark - UIActivityIndicatorView (.medium / .large -> iOS 12 styles)

static UIActivityIndicatorViewStyle ReynardMapActivityIndicatorStyle(UIActivityIndicatorViewStyle style) {
    NSInteger raw = (NSInteger)style;
    if (raw == 100) { // UIActivityIndicatorViewStyleMedium
        return UIActivityIndicatorViewStyleGray;
    }
    if (raw == 101) { // UIActivityIndicatorViewStyleLarge
        return UIActivityIndicatorViewStyleWhiteLarge;
    }
    return style;
}

@interface UIActivityIndicatorView (ReynardIOS12Compat)
- (instancetype)reynard_initWithActivityIndicatorStyle:(UIActivityIndicatorViewStyle)style __attribute__((objc_method_family(init)));
- (void)reynard_setActivityIndicatorViewStyle:(UIActivityIndicatorViewStyle)style;
@end

@implementation UIActivityIndicatorView (ReynardIOS12Compat)

- (instancetype)reynard_initWithActivityIndicatorStyle:(UIActivityIndicatorViewStyle)style {
    UIActivityIndicatorViewStyle mapped = ReynardMapActivityIndicatorStyle(style);
    self = [self reynard_initWithActivityIndicatorStyle:mapped];
    if (self && (NSInteger)style == 101 && self.color == nil) {
        self.color = [UIColor grayColor];
    }
    return self;
}

- (void)reynard_setActivityIndicatorViewStyle:(UIActivityIndicatorViewStyle)style {
    UIActivityIndicatorViewStyle mapped = ReynardMapActivityIndicatorStyle(style);
    [self reynard_setActivityIndicatorViewStyle:mapped];
    if ((NSInteger)style == 101 && self.color == nil) {
        self.color = [UIColor grayColor];
    }
}

@end

#pragma mark - UIMenuController

static void ReynardCompatShowMenuFromView(UIMenuController *self, SEL _cmd, UIView *view, CGRect rect) {
    [self setTargetRect:rect inView:view];
    [self setMenuVisible:YES animated:YES];
}

static void ReynardCompatHideMenuFromView(UIMenuController *self, SEL _cmd, UIView *view) {
    (void)view;
    [self setMenuVisible:NO animated:YES];
}

#pragma mark - ChildView (XUL) iOS 12 UITextInteraction Nil-Array Guard

@interface ReynardIOS12DummyTextInteraction : NSObject
+ (instancetype)sharedInstance;
- (BOOL)inGesture;
- (UIView *)view;
- (NSArray *)gesturesForFailureRequirements;
- (void)setDelegate:(id)delegate;
- (void)setTextInput:(id)textInput;
@end

@implementation ReynardIOS12DummyTextInteraction

+ (instancetype)sharedInstance {
    static ReynardIOS12DummyTextInteraction *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (BOOL)inGesture { return NO; }
- (UIView *)view { return nil; }
- (NSArray *)gesturesForFailureRequirements { return @[]; }
- (void)setDelegate:(id)delegate { (void)delegate; }
- (void)setTextInput:(id)textInput { (void)textInput; }

@end

static IMP sOriginalChildViewSetupTextInput = NULL;

static void ReynardCompatChildViewSetupTextInput(id self, SEL _cmd) {
    if (sOriginalChildViewSetupTextInput) {
        ((void (*)(id, SEL))sOriginalChildViewSetupTextInput)(self, _cmd);
    }
    if ([self isKindOfClass:[UIView class]]) {
        UIView *view = (UIView *)self;
        view.opaque = NO;
        view.backgroundColor = [UIColor clearColor];
    }
    Ivar editableIvar = class_getInstanceVariable([self class], "mEditable");
    if (!editableIvar) {
        NSLog(@"[REYNARD_DEBUG] UIKitIOS12Compat: ChildView mEditable ivar not found");
        return;
    }
    ptrdiff_t baseOffset = ivar_getOffset(editableIvar);
    void **editableSlot = (void **)((uint8_t *)(__bridge void *)self + baseOffset + 0x48);
    void **readOnlySlot = (void **)((uint8_t *)(__bridge void *)self + baseOffset + 0x50);
    void *dummy = (__bridge void *)[ReynardIOS12DummyTextInteraction sharedInstance];
    if (*editableSlot == NULL) {
        *editableSlot = dummy;
    }
    if (*readOnlySlot == NULL) {
        *readOnlySlot = dummy;
    }
}

#pragma mark - UIFont iOS 13+ Compatibility

static UIFont *ReynardCompatMonospacedSystemFontOfSizeWeight(id self, SEL _cmd, CGFloat fontSize, UIFontWeight weight) {
    NSString *fontName = (weight >= UIFontWeightSemibold) ? @"Menlo-Bold" : @"Menlo-Regular";
    UIFont *font = [UIFont fontWithName:fontName size:fontSize];
    if (!font) {
        font = [UIFont fontWithName:@"Courier" size:fontSize];
    }
    return font ?: [UIFont systemFontOfSize:fontSize weight:weight];
}

#pragma mark - Installer

@interface ReynardUIKitIOS12Compat : NSObject
@end

@implementation ReynardUIKitIOS12Compat

+ (void)load {
    if (@available(iOS 13.0, *)) {
        return;
    }

    ReynardAddClassMethod([UIFont class], @selector(monospacedSystemFontOfSize:weight:), (IMP)ReynardCompatMonospacedSystemFontOfSizeWeight, "@@:dd");

    Class colorCls = [UIColor class];
    ReynardAddClassMethod(colorCls, @selector(labelColor), (IMP)ReynardCompatLabelColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(secondaryLabelColor), (IMP)ReynardCompatSecondaryLabelColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(tertiaryLabelColor), (IMP)ReynardCompatTertiaryLabelColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(quaternaryLabelColor), (IMP)ReynardCompatQuaternaryLabelColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemBackgroundColor), (IMP)ReynardCompatSystemBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(secondarySystemBackgroundColor), (IMP)ReynardCompatSecondarySystemBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(tertiarySystemBackgroundColor), (IMP)ReynardCompatTertiarySystemBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGroupedBackgroundColor), (IMP)ReynardCompatSystemGroupedBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(secondarySystemGroupedBackgroundColor), (IMP)ReynardCompatSecondarySystemGroupedBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(tertiarySystemGroupedBackgroundColor), (IMP)ReynardCompatTertiarySystemGroupedBackgroundColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemFillColor), (IMP)ReynardCompatSystemFillColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(secondarySystemFillColor), (IMP)ReynardCompatSecondarySystemFillColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(tertiarySystemFillColor), (IMP)ReynardCompatTertiarySystemFillColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(quaternarySystemFillColor), (IMP)ReynardCompatQuaternarySystemFillColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(separatorColor), (IMP)ReynardCompatSeparatorColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(opaqueSeparatorColor), (IMP)ReynardCompatOpaqueSeparatorColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(placeholderTextColor), (IMP)ReynardCompatPlaceholderTextColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(linkColor), (IMP)ReynardCompatLinkColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGray2Color), (IMP)ReynardCompatSystemGray2Color, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGray3Color), (IMP)ReynardCompatSystemGray3Color, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGray4Color), (IMP)ReynardCompatSystemGray4Color, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGray5Color), (IMP)ReynardCompatSystemGray5Color, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemGray6Color), (IMP)ReynardCompatSystemGray6Color, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemIndigoColor), (IMP)ReynardCompatSystemIndigoColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(systemTealColor), (IMP)ReynardCompatSystemTealColor, "@@:");
    ReynardAddClassMethod(colorCls, @selector(colorWithDynamicProvider:), (IMP)ReynardCompatColorWithDynamicProvider, "@@:@?");

    Method dynInitMethod = class_getInstanceMethod(colorCls, @selector(reynard_initWithDynamicProvider:));
    if (dynInitMethod) {
        ReynardAddInstanceMethod(colorCls, @selector(initWithDynamicProvider:), method_getImplementation(dynInitMethod), method_getTypeEncoding(dynInitMethod));
    }
    ReynardAddInstanceMethod(colorCls, @selector(resolvedColorWithTraitCollection:), (IMP)ReynardCompatResolvedColorWithTraitCollection, "@@:@");

    Class traitCls = [UITraitCollection class];
    ReynardAddClassMethod(traitCls, @selector(currentTraitCollection), (IMP)ReynardCompatCurrentTraitCollection, "@@:");
    ReynardAddInstanceMethod(traitCls, @selector(performAsCurrentTraitCollection:), (IMP)ReynardCompatPerformAsCurrentTraitCollection, "v@:@?");
    ReynardAddInstanceMethod(traitCls, @selector(hasDifferentColorAppearanceComparedToTraitCollection:), (IMP)ReynardCompatHasDifferentColorAppearance, "B@:@");

    Class viewCls = [UIView class];
    ReynardAddInstanceMethod(viewCls, @selector(overrideUserInterfaceStyle), (IMP)ReynardCompatOverrideUserInterfaceStyle, "q@:");
    ReynardAddInstanceMethod(viewCls, @selector(setOverrideUserInterfaceStyle:), (IMP)ReynardCompatSetOverrideUserInterfaceStyle, "v@:q");

    Class vcCls = [UIViewController class];
    ReynardAddInstanceMethod(vcCls, @selector(overrideUserInterfaceStyle), (IMP)ReynardCompatOverrideUserInterfaceStyle, "q@:");
    ReynardAddInstanceMethod(vcCls, @selector(setOverrideUserInterfaceStyle:), (IMP)ReynardCompatSetOverrideUserInterfaceStyle, "v@:q");
    ReynardAddInstanceMethod(vcCls, @selector(isModalInPresentation), (IMP)ReynardCompatIsModalInPresentation, "B@:");
    ReynardAddInstanceMethod(vcCls, @selector(setModalInPresentation:), (IMP)ReynardCompatSetModalInPresentation, "v@:B");

    ReynardAddInstanceMethod([UISearchBar class], @selector(searchTextField), (IMP)ReynardCompatSearchTextField, "@@:");

    Class imgCls = [UIImage class];
    ReynardExchangeClassMethods(imgCls, @selector(imageNamed:), @selector(reynard_imageNamed:));
    ReynardAddInstanceMethod(imgCls, @selector(imageWithTintColor:), (IMP)ReynardCompatImageWithTintColor, "@@:@");
    ReynardAddInstanceMethod(imgCls, @selector(imageWithTintColor:renderingMode:), (IMP)ReynardCompatImageWithTintColorMode, "@@:@q");
    ReynardAddInstanceMethod(imgCls, @selector(imageWithConfiguration:), (IMP)ReynardCompatImageWithConfiguration, "@@:@");
    ReynardAddInstanceMethod(imgCls, @selector(imageByApplyingSymbolConfiguration:), (IMP)ReynardCompatImageWithConfiguration, "@@:@");

    ReynardAddInstanceMethod([UIButton class], @selector(setPreferredSymbolConfiguration:forImageInState:), (IMP)ReynardCompatSetPreferredSymbolConfiguration, "v@:@Q");

    ReynardExchangeClassMethods([UIBlurEffect class], @selector(effectWithStyle:), @selector(reynard_effectWithStyle:));
    ReynardExchangeInstanceMethods([UIVisualEffectView class], @selector(initWithEffect:), @selector(reynard_initWithEffect:));
    ReynardExchangeInstanceMethods([UIVisualEffectView class], @selector(setEffect:), @selector(reynard_setEffect:));
    ReynardExchangeInstanceMethods([UITableView class], @selector(initWithFrame:style:), @selector(reynard_initWithFrame:style:));
    ReynardExchangeInstanceMethods([UITableViewController class], @selector(initWithStyle:), @selector(reynard_initWithStyle:));
    ReynardExchangeInstanceMethods([UIActivityIndicatorView class], @selector(initWithActivityIndicatorStyle:), @selector(reynard_initWithActivityIndicatorStyle:));
    ReynardExchangeInstanceMethods([UIActivityIndicatorView class], @selector(setActivityIndicatorViewStyle:), @selector(reynard_setActivityIndicatorViewStyle:));

    Class menuCls = [UIMenuController class];
    ReynardAddInstanceMethod(menuCls, @selector(showMenuFromView:rect:), (IMP)ReynardCompatShowMenuFromView, "v@:@{CGRect={CGPoint=dd}{CGSize=dd}}");
    ReynardAddInstanceMethod(menuCls, @selector(hideMenuFromView:), (IMP)ReynardCompatHideMenuFromView, "v@:@");

    Class childViewCls = NSClassFromString(@"ChildView");
    if (childViewCls) {
        Method setupMethod = class_getInstanceMethod(childViewCls, @selector(setupTextInput));
        if (setupMethod) {
            sOriginalChildViewSetupTextInput = method_setImplementation(setupMethod, (IMP)ReynardCompatChildViewSetupTextInput);
            NSLog(@"[REYNARD_DEBUG] UIKitIOS12Compat hooked ChildView.setupTextInput");
        }
    }
}

@end

#pragma clang diagnostic pop
