#import "RBThemeManager.h"
#import <QuartzCore/QuartzCore.h>

NSString *const RBThemeDidChangeNotification = @"RBThemeDidChangeNotification";
NSString *const RBChildModeDidChangeNotification = @"RBChildModeDidChangeNotification";

static NSString *const kRBDesignStyleKey   = @"RBTheme_DesignStyle";
static NSString *const kRBBgTextureKey     = @"RBTheme_BgTexture";
static NSString *const kRBAccentColorKey   = @"RBTheme_AccentColor";
static NSString *const kRBIconShapeKey     = @"RBTheme_IconShape";
static NSString *const kRBButtonStyleKey   = @"RBTheme_ButtonStyle";
static NSString *const kRBIconGlossKey     = @"RBTheme_IconGloss";
static NSString *const kRBIconShadowKey    = @"RBTheme_IconShadow";
static NSString *const kRBCompactRowsKey   = @"RBTheme_CompactRows";
static NSString *const kRBStrictIOSOnlyKey = @"RBTheme_StrictIOSOnly";
static NSString *const kRBChildModeKey     = @"RB_ChildModeEnabled";
static NSString *const kRBChildPINKey      = @"RB_ChildModePIN";

static UIColor *RBShadeColor(UIColor *color, CGFloat factor) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat w = 0;
        [color getWhite:&w alpha:&a];
        r = g = b = w;
    }
    return [UIColor colorWithRed:MIN(1.0, MAX(0.0, r * factor))
                           green:MIN(1.0, MAX(0.0, g * factor))
                            blue:MIN(1.0, MAX(0.0, b * factor))
                           alpha:a];
}

@interface RBThemeManager ()
@property (nonatomic, strong) NSMutableDictionary *imageCache;
@property (nonatomic, readwrite) NSUInteger themeVersion;
@property (nonatomic, readwrite) BOOL childModeEnabled;
@end

@implementation RBThemeManager

+ (instancetype)sharedManager {
    static RBThemeManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[self alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _imageCache = [NSMutableDictionary dictionary];
        _themeVersion = 1;
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        [ud registerDefaults:@{
            kRBDesignStyleKey: @(RBDesignStyleIOS6Skeuo),
            kRBBgTextureKey: @(RBBackgroundTexturePinstripes),
            kRBAccentColorKey: @(RBAccentColorSteelBlue),
            kRBIconShapeKey: @(RBIconShapeClassic),
            kRBButtonStyleKey: @(RBButtonStyleGlossyIOS6),
            kRBIconGlossKey: @(YES),
            kRBIconShadowKey: @(YES),
            kRBCompactRowsKey: @(NO),
            kRBStrictIOSOnlyKey: @(YES),
            kRBChildModeKey: @(NO)
        }];
        _designStyle = (RBDesignStyle)[ud integerForKey:kRBDesignStyleKey];
        _bgTexture = (RBBackgroundTexture)[ud integerForKey:kRBBgTextureKey];
        _accentColor = (RBAccentColor)[ud integerForKey:kRBAccentColorKey];
        _iconShape = (RBIconShape)[ud integerForKey:kRBIconShapeKey];
        _buttonStyle = (RBButtonStyle)[ud integerForKey:kRBButtonStyleKey];
        _iconGlossEnabled = [ud boolForKey:kRBIconGlossKey];
        _iconShadowEnabled = [ud boolForKey:kRBIconShadowKey];
        _compactRowsEnabled = [ud boolForKey:kRBCompactRowsKey];
        _strictIOSOnly = [ud boolForKey:kRBStrictIOSOnlyKey];
        _childModeEnabled = [ud boolForKey:kRBChildModeKey];
    }
    return self;
}

- (UIImage *)cachedImageNamed:(NSString *)name stretchInsets:(UIEdgeInsets)insets hasInsets:(BOOL)hasInsets {
    if (!name) return nil;
    NSString *key = hasInsets ? [NSString stringWithFormat:@"%@_s", name] : name;
    UIImage *img = self.imageCache[key];
    if (img) return img;
    img = [UIImage imageNamed:name];
    if (img && hasInsets) {
        img = [img resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
    }
    if (img) {
        self.imageCache[key] = img;
    }
    return img;
}

- (void)notifyChange {
    self.themeVersion += 1;
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:RBThemeDidChangeNotification object:self];
}

- (void)setDesignStyle:(RBDesignStyle)designStyle {
    if (_designStyle == designStyle) return;
    _designStyle = designStyle;
    [[NSUserDefaults standardUserDefaults] setInteger:designStyle forKey:kRBDesignStyleKey];
    [self notifyChange];
}

- (void)setBgTexture:(RBBackgroundTexture)bgTexture {
    if (_bgTexture == bgTexture) return;
    _bgTexture = bgTexture;
    [[NSUserDefaults standardUserDefaults] setInteger:bgTexture forKey:kRBBgTextureKey];
    [self notifyChange];
}

- (void)setAccentColor:(RBAccentColor)accentColor {
    if (_accentColor == accentColor) return;
    _accentColor = accentColor;
    [[NSUserDefaults standardUserDefaults] setInteger:accentColor forKey:kRBAccentColorKey];
    [self notifyChange];
}

- (void)setIconShape:(RBIconShape)iconShape {
    if (_iconShape == iconShape) return;
    _iconShape = iconShape;
    [[NSUserDefaults standardUserDefaults] setInteger:iconShape forKey:kRBIconShapeKey];
    [self notifyChange];
}

- (void)setButtonStyle:(RBButtonStyle)buttonStyle {
    if (_buttonStyle == buttonStyle) return;
    _buttonStyle = buttonStyle;
    [[NSUserDefaults standardUserDefaults] setInteger:buttonStyle forKey:kRBButtonStyleKey];
    [self notifyChange];
}

- (void)setIconGlossEnabled:(BOOL)iconGlossEnabled {
    if (_iconGlossEnabled == iconGlossEnabled) return;
    _iconGlossEnabled = iconGlossEnabled;
    [[NSUserDefaults standardUserDefaults] setBool:iconGlossEnabled forKey:kRBIconGlossKey];
    [self notifyChange];
}

- (void)setIconShadowEnabled:(BOOL)iconShadowEnabled {
    if (_iconShadowEnabled == iconShadowEnabled) return;
    _iconShadowEnabled = iconShadowEnabled;
    [[NSUserDefaults standardUserDefaults] setBool:iconShadowEnabled forKey:kRBIconShadowKey];
    [self notifyChange];
}

- (void)setCompactRowsEnabled:(BOOL)compactRowsEnabled {
    if (_compactRowsEnabled == compactRowsEnabled) return;
    _compactRowsEnabled = compactRowsEnabled;
    [[NSUserDefaults standardUserDefaults] setBool:compactRowsEnabled forKey:kRBCompactRowsKey];
    [self notifyChange];
}

- (void)setStrictIOSOnly:(BOOL)strictIOSOnly {
    if (_strictIOSOnly == strictIOSOnly) return;
    _strictIOSOnly = strictIOSOnly;
    [[NSUserDefaults standardUserDefaults] setBool:strictIOSOnly forKey:kRBStrictIOSOnlyKey];
    [self notifyChange];
}

#pragma mark - Child Mode

- (BOOL)hasChildModePIN {
    NSString *pin = [[NSUserDefaults standardUserDefaults] stringForKey:kRBChildPINKey];
    return (pin.length == 4);
}

- (BOOL)verifyChildModePIN:(NSString *)pin {
    NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:kRBChildPINKey];
    if (saved.length == 0) return YES;
    return [saved isEqualToString:(pin ?: @"")];
}

- (void)enableChildModeWithPIN:(NSString *)pin {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if (pin.length == 4) {
        [ud setObject:pin forKey:kRBChildPINKey];
    }
    _childModeEnabled = YES;
    [ud setBool:YES forKey:kRBChildModeKey];
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:RBChildModeDidChangeNotification object:self];
}

- (void)disableChildMode {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    _childModeEnabled = NO;
    [ud setBool:NO forKey:kRBChildModeKey];
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:RBChildModeDidChangeNotification object:self];
}

- (void)resetToDefaults {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    _designStyle = RBDesignStyleIOS6Skeuo;
    _bgTexture = RBBackgroundTexturePinstripes;
    _accentColor = RBAccentColorSteelBlue;
    _iconShape = RBIconShapeClassic;
    _buttonStyle = RBButtonStyleGlossyIOS6;
    _iconGlossEnabled = YES;
    _iconShadowEnabled = YES;
    _compactRowsEnabled = NO;
    _strictIOSOnly = YES;

    [ud setInteger:_designStyle forKey:kRBDesignStyleKey];
    [ud setInteger:_bgTexture forKey:kRBBgTextureKey];
    [ud setInteger:_accentColor forKey:kRBAccentColorKey];
    [ud setInteger:_iconShape forKey:kRBIconShapeKey];
    [ud setInteger:_buttonStyle forKey:kRBButtonStyleKey];
    [ud setBool:_iconGlossEnabled forKey:kRBIconGlossKey];
    [ud setBool:_iconShadowEnabled forKey:kRBIconShadowKey];
    [ud setBool:_compactRowsEnabled forKey:kRBCompactRowsKey];
    [ud setBool:_strictIOSOnly forKey:kRBStrictIOSOnlyKey];
    [self notifyChange];
}

#pragma mark - Display Names & Colors

+ (NSArray *)designStyleNames {
    return @[@"Скевоморфизм iOS 6", @"Классика iOS 7–10", @"Тёмный металл"];
}

+ (NSArray *)bgTextureNames {
    return @[@"Полоски iOS 6", @"Тёмный лён (Linen)", @"Дерево iBooks", @"Светлый App Store", @"Чистый фон"];
}

+ (NSArray *)accentColorNames {
    return @[@"Стальной синий iOS 6", @"Синий App Store", @"Коричневый Cydia", @"Графитовый чёрный", @"Рубиновый красный", @"Изумрудный зелёный"];
}

+ (NSArray *)iconShapeNames {
    return @[@"Классика iOS 6", @"Сильное скругление", @"Острая фаска"];
}

+ (NSArray *)buttonStyleNames {
    return @[@"Объёмный глянец iOS 6", @"Контурная iOS 7", @"Залитая капсула"];
}

+ (UIColor *)colorForAccent:(RBAccentColor)accent {
    switch (accent) {
        case RBAccentColorAppStore:  return [UIColor colorWithRed:0.00 green:0.48 blue:1.00 alpha:1.0];
        case RBAccentColorCydia:     return [UIColor colorWithRed:0.46 green:0.31 blue:0.18 alpha:1.0];
        case RBAccentColorGraphite:  return [UIColor colorWithRed:0.20 green:0.22 blue:0.26 alpha:1.0];
        case RBAccentColorRuby:      return [UIColor colorWithRed:0.78 green:0.14 blue:0.20 alpha:1.0];
        case RBAccentColorEmerald:   return [UIColor colorWithRed:0.10 green:0.56 blue:0.32 alpha:1.0];
        case RBAccentColorSteelBlue:
        default:                     return [UIColor colorWithRed:0.34 green:0.48 blue:0.65 alpha:1.0];
    }
}

- (UIColor *)accentUIColor {
    return [RBThemeManager colorForAccent:self.accentColor];
}

- (BOOL)isDarkStyle {
    return (self.designStyle == RBDesignStyleDarkMetal ||
            self.bgTexture == RBBackgroundTextureLinen ||
            self.bgTexture == RBBackgroundTextureWood);
}

- (UIColor *)primaryTextColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.95 green:0.95 blue:0.96 alpha:1.0];
    }
    return [UIColor colorWithRed:0.10 green:0.11 blue:0.13 alpha:1.0];
}

- (UIColor *)secondaryTextColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.68 green:0.70 blue:0.74 alpha:1.0];
    }
    return [UIColor colorWithRed:0.42 green:0.44 blue:0.48 alpha:1.0];
}

- (UIColor *)cellBackgroundColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.17 green:0.18 blue:0.20 alpha:1.0];
    }
    return [UIColor whiteColor];
}

- (UIColor *)cellSelectedColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.25 green:0.27 blue:0.31 alpha:1.0];
    }
    return [UIColor colorWithRed:0.88 green:0.91 blue:0.96 alpha:1.0];
}

- (UIColor *)separatorColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.28 green:0.30 blue:0.34 alpha:1.0];
    }
    return [UIColor colorWithRed:0.82 green:0.84 blue:0.87 alpha:1.0];
}

- (UIColor *)solidBackgroundColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:1.0];
    }
    return [UIColor colorWithRed:0.92 green:0.93 blue:0.95 alpha:1.0];
}

- (CGFloat)appRowHeight {
    return self.compactRowsEnabled ? 62.0 : 78.0;
}

- (CGFloat)cornerRadiusForIconSize:(CGFloat)size {
    switch (self.iconShape) {
        case RBIconShapeRounded: return round(size * 0.30);
        case RBIconShapeSharp:   return round(size * 0.08);
        case RBIconShapeClassic:
        default:                 return round(size * 0.19);
    }
}

#pragma mark - Pre-rendered Assets (NO UIGraphics calls during scroll!)

- (UIImage *)backgroundTextureImage {
    switch (self.bgTexture) {
        case RBBackgroundTexturePinstripes: return [self cachedImageNamed:@"tex_pinstripes" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
        case RBBackgroundTextureLinen:      return [self cachedImageNamed:@"tex_linen" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
        case RBBackgroundTextureWood:       return [self cachedImageNamed:@"tex_wood" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
        case RBBackgroundTextureCanvas:     return [self cachedImageNamed:@"tex_canvas" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
        case RBBackgroundTextureSolid:
        default:                            return nil;
    }
}

- (UIImage *)glossOverlayImage {
    return [self cachedImageNamed:@"icon_gloss_ios6" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
}

- (UIImage *)cardBackgroundImage {
    NSString *name = (self.designStyle == RBDesignStyleDarkMetal) ? @"card_bg_dark" : @"card_bg_light";
    return [self cachedImageNamed:name stretchInsets:UIEdgeInsetsMake(12, 12, 12, 12) hasInsets:YES];
}

- (UIImage *)installButtonImage {
    return [self cachedImageNamed:@"btn_install" stretchInsets:UIEdgeInsetsMake(8, 10, 8, 10) hasInsets:YES];
}

- (UIImage *)openButtonImage {
    return [self cachedImageNamed:@"btn_open" stretchInsets:UIEdgeInsetsMake(8, 10, 8, 10) hasInsets:YES];
}

- (UIImage *)versionsButtonImage {
    return [self cachedImageNamed:@"btn_versions" stretchInsets:UIEdgeInsetsMake(8, 10, 8, 10) hasInsets:YES];
}

- (UIImage *)settingsTabBarIcon {
    return [self cachedImageNamed:@"tab_settings" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
}

- (UIImage *)tweaksTabBarIcon {
    return [self cachedImageNamed:@"tab_tweaks" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
}

- (UIImage *)appIconPlaceholder {
    UIImage *appIcon = [self cachedImageNamed:@"Icon-60@2x" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
    if (appIcon) return appIcon;
    return [self cachedImageNamed:@"Icon" stretchInsets:UIEdgeInsetsZero hasInsets:NO];
}

#pragma mark - UIKit Styling Helpers

- (void)applyToNavigationBar:(UINavigationBar *)navBar {
    if (!navBar) return;
    UIColor *accent = [self accentUIColor];

    if (self.designStyle == RBDesignStyleIOS6Skeuo) {
        UIImage *bg = [self cachedImageNamed:@"navbar_ios6" stretchInsets:UIEdgeInsetsMake(0, 2, 0, 2) hasInsets:YES];
        [navBar setBackgroundImage:bg forBarMetrics:UIBarMetricsDefault];
        navBar.tintColor = [UIColor whiteColor];
        if ([navBar respondsToSelector:@selector(setBarTintColor:)]) {
            navBar.barTintColor = accent;
        }
        NSShadow *shadow = [[NSShadow alloc] init];
        shadow.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.5];
        shadow.shadowOffset = CGSizeMake(0, -1);
        navBar.titleTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor whiteColor],
            NSShadowAttributeName: shadow
        };
    } else if (self.designStyle == RBDesignStyleDarkMetal) {
        UIImage *bg = [self cachedImageNamed:@"navbar_dark" stretchInsets:UIEdgeInsetsMake(0, 2, 0, 2) hasInsets:YES];
        [navBar setBackgroundImage:bg forBarMetrics:UIBarMetricsDefault];
        navBar.tintColor = RBShadeColor(accent, 1.28);
        if ([navBar respondsToSelector:@selector(setBarTintColor:)]) {
            navBar.barTintColor = [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:1.0];
        }
        NSShadow *shadow = [[NSShadow alloc] init];
        shadow.shadowColor = [UIColor blackColor];
        shadow.shadowOffset = CGSizeMake(0, -1);
        navBar.titleTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor whiteColor],
            NSShadowAttributeName: shadow
        };
    } else {
        [navBar setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
        navBar.tintColor = accent;
        if ([navBar respondsToSelector:@selector(setBarTintColor:)]) {
            navBar.barTintColor = [UIColor colorWithWhite:0.97 alpha:1.0];
        }
        navBar.titleTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor blackColor]
        };
    }
}

- (void)applyToTabBar:(UITabBar *)tabBar {
    if (!tabBar) return;
    UIColor *accent = [self accentUIColor];

    if (self.designStyle == RBDesignStyleIOS6Skeuo) {
        UIImage *bg = [self cachedImageNamed:@"tabbar_ios6" stretchInsets:UIEdgeInsetsMake(0, 2, 0, 2) hasInsets:YES];
        tabBar.backgroundImage = bg;
        tabBar.tintColor = RBShadeColor(accent, 1.35);
        if ([tabBar respondsToSelector:@selector(setBarTintColor:)]) {
            tabBar.barTintColor = [UIColor colorWithWhite:0.10 alpha:1.0];
        }
        if ([tabBar respondsToSelector:@selector(setUnselectedItemTintColor:)]) {
            tabBar.unselectedItemTintColor = [UIColor colorWithWhite:0.65 alpha:1.0];
        }
    } else if (self.designStyle == RBDesignStyleDarkMetal) {
        UIImage *bg = [self cachedImageNamed:@"tabbar_dark" stretchInsets:UIEdgeInsetsMake(0, 2, 0, 2) hasInsets:YES];
        tabBar.backgroundImage = bg;
        tabBar.tintColor = RBShadeColor(accent, 1.35);
        if ([tabBar respondsToSelector:@selector(setBarTintColor:)]) {
            tabBar.barTintColor = [UIColor colorWithRed:0.10 green:0.11 blue:0.13 alpha:1.0];
        }
        if ([tabBar respondsToSelector:@selector(setUnselectedItemTintColor:)]) {
            tabBar.unselectedItemTintColor = [UIColor colorWithWhite:0.55 alpha:1.0];
        }
    } else {
        tabBar.backgroundImage = nil;
        tabBar.tintColor = accent;
        if ([tabBar respondsToSelector:@selector(setBarTintColor:)]) {
            tabBar.barTintColor = [UIColor colorWithWhite:0.97 alpha:1.0];
        }
        if ([tabBar respondsToSelector:@selector(setUnselectedItemTintColor:)]) {
            tabBar.unselectedItemTintColor = [UIColor colorWithWhite:0.52 alpha:1.0];
        }
    }
}

- (void)applyToTableView:(UITableView *)tableView {
    if (!tableView) return;
    UIImage *tex = [self backgroundTextureImage];
    UIColor *bg = tex ? [UIColor colorWithPatternImage:tex] : [self solidBackgroundColor];
    tableView.backgroundColor = bg;
    if (tex) {
        UIView *bgView = [[UIView alloc] initWithFrame:tableView.bounds];
        bgView.opaque = YES;
        bgView.backgroundColor = bg;
        tableView.backgroundView = bgView;
    } else {
        tableView.backgroundView = nil;
    }
    tableView.separatorColor = [self separatorColor];
}

- (void)applyToCollectionView:(UICollectionView *)collectionView {
    if (!collectionView) return;
    UIImage *tex = [self backgroundTextureImage];
    UIColor *bg = tex ? [UIColor colorWithPatternImage:tex] : [self solidBackgroundColor];
    collectionView.backgroundColor = bg;
    collectionView.opaque = YES;
    UIView *bgView = [[UIView alloc] initWithFrame:collectionView.bounds];
    bgView.opaque = YES;
    bgView.backgroundColor = bg;
    collectionView.backgroundView = bgView;
}

- (void)applyToSearchBar:(UISearchBar *)searchBar {
    if (!searchBar) return;
    searchBar.tintColor = [self accentUIColor];
    if (self.designStyle == RBDesignStyleDarkMetal) {
        searchBar.barStyle = UIBarStyleBlack;
        if ([searchBar respondsToSelector:@selector(setBarTintColor:)]) {
            searchBar.barTintColor = [UIColor colorWithRed:0.16 green:0.17 blue:0.19 alpha:1.0];
        }
    } else {
        searchBar.barStyle = UIBarStyleDefault;
        if ([searchBar respondsToSelector:@selector(setBarTintColor:)]) {
            searchBar.barTintColor = [UIColor colorWithWhite:0.90 alpha:1.0];
        }
    }
}

- (void)applyToSegmentedControl:(UISegmentedControl *)seg {
    if (!seg) return;
    if (self.designStyle == RBDesignStyleIOS6Skeuo) {
        seg.tintColor = [UIColor whiteColor];
    } else if (self.designStyle == RBDesignStyleDarkMetal) {
        seg.tintColor = RBShadeColor([self accentUIColor], 1.30);
    } else {
        seg.tintColor = [self accentUIColor];
    }
}

- (UIView *)sectionHeaderViewWithTitle:(NSString *)title tableWidth:(CGFloat)width {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 30)];
    v.backgroundColor = [UIColor clearColor];

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 6, width - 28, 20)];
    lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    lbl.backgroundColor = [UIColor clearColor];
    lbl.font = [UIFont boldSystemFontOfSize:13.0];
    lbl.text = (self.designStyle == RBDesignStyleIOS7Flat) ? [title uppercaseString] : title;

    if ([self isDarkStyle]) {
        lbl.textColor = [UIColor colorWithWhite:0.95 alpha:1.0];
        lbl.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.65];
        lbl.shadowOffset = CGSizeMake(0, -1);
    } else {
        lbl.textColor = [UIColor colorWithRed:0.22 green:0.26 blue:0.32 alpha:1.0];
        lbl.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.75];
        lbl.shadowOffset = CGSizeMake(0, 1);
    }
    [v addSubview:lbl];
    return v;
}

@end
