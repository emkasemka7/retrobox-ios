#import "RBThemeManager.h"
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>

NSString *const RBThemeDidChangeNotification = @"RBThemeDidChangeNotification";

static NSString *const kRBDesignStyleKey    = @"RBTheme_DesignStyle";
static NSString *const kRBBgTextureKey      = @"RBTheme_BgTexture";
static NSString *const kRBAccentColorKey    = @"RBTheme_AccentColor";
static NSString *const kRBIconShapeKey      = @"RBTheme_IconShape";
static NSString *const kRBButtonStyleKey    = @"RBTheme_ButtonStyle";
static NSString *const kRBIconGlossKey      = @"RBTheme_IconGloss";
static NSString *const kRBIconShadowKey     = @"RBTheme_IconShadow";
static NSString *const kRBCompactRowsKey    = @"RBTheme_CompactRows";
static NSString *const kRBStrictIOSOnlyKey  = @"RBTheme_StrictIOSOnly";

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
@property (nonatomic, strong) NSMutableDictionary *textureCache;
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
        _textureCache = [NSMutableDictionary dictionary];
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
            kRBStrictIOSOnlyKey: @(YES)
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
    }
    return self;
}

- (void)notifyChange {
    [self.textureCache removeAllObjects];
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

+ (NSArray *)designStyleNames {
    return @[@"Скевоморфизм iOS 6", @"Классика iOS 7–10", @"Тёмный металл"];
}

+ (NSArray *)bgTextureNames {
    return @[@"Полоски Настроек (iOS 6)", @"Тёмный лён (Linen)", @"Деревянные полки", @"Тёплая бумага", @"Чистый однотонный"];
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

- (UIColor *)accentDarkUIColor {
    return RBShadeColor([self accentUIColor], 0.68);
}

- (BOOL)isDarkStyle {
    return (self.designStyle == RBDesignStyleDarkMetal ||
            self.bgTexture == RBBackgroundTextureLinen ||
            self.bgTexture == RBBackgroundTextureWood);
}

- (UIColor *)primaryTextColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithWhite:0.95 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.10 alpha:1.0];
}

- (UIColor *)secondaryTextColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithWhite:0.68 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.42 alpha:1.0];
}

- (UIColor *)cellBackgroundColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.17 green:0.18 blue:0.20 alpha:0.94];
    }
    if (self.bgTexture == RBBackgroundTextureWarmPaper) {
        return [UIColor colorWithRed:0.99 green:0.97 blue:0.92 alpha:0.96];
    }
    if (self.bgTexture == RBBackgroundTextureLinen || self.bgTexture == RBBackgroundTextureWood) {
        return [UIColor colorWithWhite:0.97 alpha:0.95];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.96];
}

- (UIColor *)cellSelectedColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithRed:0.26 green:0.28 blue:0.32 alpha:1.0];
    }
    return [[self accentUIColor] colorWithAlphaComponent:0.15];
}

- (UIColor *)separatorColor {
    if (self.designStyle == RBDesignStyleDarkMetal) {
        return [UIColor colorWithWhite:0.30 alpha:0.85];
    }
    return [UIColor colorWithWhite:0.80 alpha:0.9];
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

#pragma mark - Procedural CoreGraphics Textures & Graphics

- (UIImage *)backgroundTextureImage {
    NSString *key = [NSString stringWithFormat:@"bg_%ld_%ld", (long)self.bgTexture, (long)self.designStyle];
    UIImage *cached = self.textureCache[key];
    if (cached) return cached;

    UIImage *img = nil;
    if (self.bgTexture == RBBackgroundTexturePinstripes) {
        CGSize sz = CGSizeMake(14, 14);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        if (self.designStyle == RBDesignStyleDarkMetal) {
            CGContextSetRGBFillColor(ctx, 0.14, 0.15, 0.17, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, sz.height));
            CGContextSetRGBFillColor(ctx, 0.19, 0.20, 0.23, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, 7, sz.height));
        } else {
            CGContextSetRGBFillColor(ctx, 0.80, 0.83, 0.87, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, sz.height));
            CGContextSetRGBFillColor(ctx, 0.86, 0.88, 0.91, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, 7, sz.height));
        }
        img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    } else if (self.bgTexture == RBBackgroundTextureLinen) {
        CGSize sz = CGSizeMake(24, 24);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGContextSetRGBFillColor(ctx, 0.22, 0.23, 0.25, 1.0);
        CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, sz.height));
        for (int y = 0; y < 24; y += 2) {
            CGFloat alpha = ((y / 2) % 2 == 0) ? 0.12 : 0.05;
            CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, alpha);
            CGContextFillRect(ctx, CGRectMake(0, y, 24, 1));
        }
        for (int x = 0; x < 24; x += 2) {
            CGFloat alpha = ((x / 2) % 2 == 0) ? 0.10 : 0.04;
            CGContextSetRGBFillColor(ctx, 0.0, 0.0, 0.0, alpha);
            CGContextFillRect(ctx, CGRectMake(x, 0, 1, 24));
        }
        img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    } else if (self.bgTexture == RBBackgroundTextureWood) {
        CGSize sz = CGSizeMake(64, 78);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat colors[] = {
            0.47, 0.30, 0.16, 1.0,
            0.38, 0.23, 0.12, 1.0,
            0.44, 0.27, 0.14, 1.0
        };
        CGFloat locs[] = {0.0, 0.55, 1.0};
        CGGradientRef grad = CGGradientCreateWithColorComponents(cs, colors, locs, 3);
        CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, sz.height), 0);
        CGGradientRelease(grad);
        CGColorSpaceRelease(cs);

        // Wood grain lines
        CGContextSetLineWidth(ctx, 1.0);
        for (int y = 4; y < 74; y += 7) {
            CGContextSetRGBStrokeColor(ctx, 0.24, 0.13, 0.05, 0.22);
            CGContextMoveToPoint(ctx, 0, y);
            CGContextAddCurveToPoint(ctx, 20, y - 2, 44, y + 2, 64, y);
            CGContextStrokePath(ctx);
        }
        // Shelf bevel highlight & shadow
        CGContextSetRGBFillColor(ctx, 0.62, 0.43, 0.25, 0.45);
        CGContextFillRect(ctx, CGRectMake(0, sz.height - 8, sz.width, 2));
        CGContextSetRGBFillColor(ctx, 0.15, 0.08, 0.03, 0.55);
        CGContextFillRect(ctx, CGRectMake(0, sz.height - 3, sz.width, 3));
        img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    } else if (self.bgTexture == RBBackgroundTextureWarmPaper) {
        CGSize sz = CGSizeMake(32, 32);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGContextSetRGBFillColor(ctx, 0.96, 0.92, 0.84, 1.0);
        CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, sz.height));
        for (int i = 0; i < 32; i += 4) {
            CGContextSetRGBFillColor(ctx, 0.72, 0.63, 0.48, 0.06);
            CGContextFillRect(ctx, CGRectMake(0, i, 32, 1));
            CGContextFillRect(ctx, CGRectMake(i, 0, 1, 32));
        }
        img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    }

    if (img) {
        self.textureCache[key] = img;
    }
    return img;
}

- (UIImage *)glossOverlayImageForSize:(CGSize)size cornerRadius:(CGFloat)radius {
    if (size.width <= 0 || size.height <= 0) return nil;
    NSString *key = [NSString stringWithFormat:@"gloss_%.0f_%.0f_%.0f", size.width, size.height, radius];
    UIImage *cached = self.textureCache[key];
    if (cached) return cached;

    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    UIBezierPath *clip = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height)
                                                    cornerRadius:radius];
    [clip addClip];

    CGContextSaveGState(ctx);
    UIBezierPath *arc = [UIBezierPath bezierPath];
    [arc moveToPoint:CGPointMake(0, 0)];
    [arc addLineToPoint:CGPointMake(size.width, 0)];
    [arc addLineToPoint:CGPointMake(size.width, size.height * 0.46)];
    [arc addQuadCurveToPoint:CGPointMake(0, size.height * 0.46)
                controlPoint:CGPointMake(size.width * 0.5, size.height * 0.60)];
    [arc closePath];
    [arc addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat colors[] = {
        1.0, 1.0, 1.0, 0.52,
        1.0, 1.0, 1.0, 0.14
    };
    CGFloat locs[] = {0.0, 1.0};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, colors, locs, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, size.height * 0.55), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    // Subtle inner rim highlight
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.35);
    CGContextSetLineWidth(ctx, 1.0);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.5, 0.5, size.width - 1.0, size.height - 1.0)
                                cornerRadius:MAX(0, radius - 0.5)] stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (img) self.textureCache[key] = img;
    return img;
}

- (UIImage *)badgeBackgroundImageForSize:(CGSize)size {
    if (size.width <= 0 || size.height <= 0) return nil;
    UIColor *accent = [self accentUIColor];
    UIColor *dark = RBShadeColor(accent, 0.72);
    UIColor *light = RBShadeColor(accent, 1.18);

    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect rect = CGRectMake(0.5, 0.5, size.width - 1.0, size.height - 1.0);

    if (self.buttonStyle == RBButtonStyleOutline) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:5.0];
        [accent setStroke];
        path.lineWidth = 1.1;
        [path stroke];
    } else if (self.buttonStyle == RBButtonStyleCapsule) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:rect.size.height * 0.5];
        [accent setFill];
        [path fill];
    } else {
        // Glossy dimensional iOS 6 button
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:5.0];
        CGContextSaveGState(ctx);
        [path addClip];

        CGFloat r1, g1, b1, a1, r2, g2, b2, a2;
        [light getRed:&r1 green:&g1 blue:&b1 alpha:&a1];
        [dark getRed:&r2 green:&g2 blue:&b2 alpha:&a2];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat colors[] = {r1, g1, b1, 1.0, r2, g2, b2, 1.0};
        CGFloat locs[] = {0.0, 1.0};
        CGGradientRef grad = CGGradientCreateWithColorComponents(cs, colors, locs, 2);
        CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, size.height), 0);
        CGGradientRelease(grad);

        // Top gloss band
        CGFloat gColors[] = {1.0, 1.0, 1.0, 0.36, 1.0, 1.0, 1.0, 0.06};
        CGGradientRef gGrad = CGGradientCreateWithColorComponents(cs, gColors, locs, 2);
        CGContextDrawLinearGradient(ctx, gGrad, CGPointMake(0, 0), CGPointMake(0, size.height * 0.5), 0);
        CGGradientRelease(gGrad);
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(ctx);

        [RBShadeColor(accent, 0.52) setStroke];
        path.lineWidth = 0.8;
        [path stroke];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)settingsTabBarIcon {
    CGSize sz = CGSizeMake(26, 26);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGPoint c = CGPointMake(sz.width * 0.5, sz.height * 0.5);

    UIBezierPath *gear = [UIBezierPath bezierPath];
    NSInteger teeth = 8;
    CGFloat rOuter = 10.5;
    CGFloat rInner = 7.6;
    for (NSInteger i = 0; i < teeth * 2; i++) {
        CGFloat a0 = (M_PI * i) / teeth;
        CGFloat a1 = (M_PI * (i + 0.35)) / teeth;
        CGFloat a2 = (M_PI * (i + 0.65)) / teeth;
        if (i % 2 == 0) {
            CGPoint p0 = CGPointMake(c.x + rInner * cosf(a0), c.y + rInner * sinf(a0));
            CGPoint p1 = CGPointMake(c.x + rOuter * cosf(a1), c.y + rOuter * sinf(a1));
            CGPoint p2 = CGPointMake(c.x + rOuter * cosf(a2), c.y + rOuter * sinf(a2));
            if (i == 0) [gear moveToPoint:p0]; else [gear addLineToPoint:p0];
            [gear addLineToPoint:p1];
            [gear addLineToPoint:p2];
        } else {
            CGPoint p0 = CGPointMake(c.x + rInner * cosf(a0), c.y + rInner * sinf(a0));
            [gear addLineToPoint:p0];
        }
    }
    [gear closePath];

    CGContextSaveGState(ctx);
    [[UIColor blackColor] setFill];
    [gear fill];

    // Hollow center
    CGContextSetBlendMode(ctx, kCGBlendModeClear);
    [[UIBezierPath bezierPathWithArcCenter:c radius:3.6 startAngle:0 endAngle:(CGFloat)(M_PI * 2.0) clockwise:YES] fill];
    CGContextRestoreGState(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)colorSwatchImageForAccent:(RBAccentColor)accent diameter:(CGFloat)diameter {
    CGSize sz = CGSizeMake(diameter, diameter);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
    CGRect r = CGRectMake(1.0, 1.0, diameter - 2.0, diameter - 2.0);
    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:r];
    [[RBThemeManager colorForAccent:accent] setFill];
    [circle fill];
    [[UIColor colorWithWhite:0.0 alpha:0.25] setStroke];
    circle.lineWidth = 1.0;
    [circle stroke];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)appIconPlaceholder {
    NSString *key = [NSString stringWithFormat:@"icon_ph_%ld", (long)self.accentColor];
    UIImage *cached = self.textureCache[key];
    if (cached) return cached;

    CGSize sz = CGSizeMake(64, 64);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    UIColor *top = RBShadeColor([self accentUIColor], 1.25);
    UIColor *bot = RBShadeColor([self accentUIColor], 0.65);
    CGFloat r1, g1, b1, a1, r2, g2, b2, a2;
    [top getRed:&r1 green:&g1 blue:&b1 alpha:&a1];
    [bot getRed:&r2 green:&g2 blue:&b2 alpha:&a2];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat colors[] = {r1, g1, b1, 1.0, r2, g2, b2, 1.0};
    CGFloat locs[] = {0.0, 1.0};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, colors, locs, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, sz.height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Draw "RB" monogram
    NSDictionary *attrs = @{
        NSFontAttributeName: [UIFont boldSystemFontOfSize:26.0],
        NSForegroundColorAttributeName: [UIColor whiteColor]
    };
    NSString *txt = @"RB";
    CGSize tsz = [txt sizeWithAttributes:attrs];
    [txt drawAtPoint:CGPointMake((sz.width - tsz.width) * 0.5, (sz.height - tsz.height) * 0.5)
      withAttributes:attrs];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (img) self.textureCache[key] = img;
    return img;
}

- (UIImage *)gradientBarImageWithTop:(UIColor *)top bottom:(UIColor *)bottom height:(CGFloat)height highlight:(BOOL)highlight {
    CGSize sz = CGSizeMake(4, height);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat r1, g1, b1, a1, r2, g2, b2, a2;
    [top getRed:&r1 green:&g1 blue:&b1 alpha:&a1];
    [bottom getRed:&r2 green:&g2 blue:&b2 alpha:&a2];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat colors[] = {r1, g1, b1, 1.0, r2, g2, b2, 1.0};
    CGFloat locs[] = {0.0, 1.0};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, colors, locs, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    if (highlight) {
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.25);
        CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, 1.0));
        CGContextSetRGBFillColor(ctx, 0.0, 0.0, 0.0, 0.35);
        CGContextFillRect(ctx, CGRectMake(0, height - 1.0, sz.width, 1.0));
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

#pragma mark - UIKit Styling Helpers

- (void)applyToNavigationBar:(UINavigationBar *)navBar {
    if (!navBar) return;
    UIColor *accent = [self accentUIColor];

    if (self.designStyle == RBDesignStyleIOS6Skeuo) {
        UIImage *bg = [self gradientBarImageWithTop:RBShadeColor(accent, 1.24)
                                             bottom:RBShadeColor(accent, 0.72)
                                             height:44.0
                                          highlight:YES];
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
        UIImage *bg = [self gradientBarImageWithTop:[UIColor colorWithRed:0.24 green:0.25 blue:0.28 alpha:1.0]
                                             bottom:[UIColor colorWithRed:0.10 green:0.11 blue:0.13 alpha:1.0]
                                             height:44.0
                                          highlight:YES];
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
        // Classic iOS 7-10 flat light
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
        UIImage *bg = [self gradientBarImageWithTop:[UIColor colorWithRed:0.22 green:0.23 blue:0.25 alpha:1.0]
                                             bottom:[UIColor colorWithRed:0.06 green:0.06 blue:0.07 alpha:1.0]
                                             height:49.0
                                          highlight:YES];
        tabBar.backgroundImage = bg;
        tabBar.tintColor = RBShadeColor(accent, 1.35);
        if ([tabBar respondsToSelector:@selector(setBarTintColor:)]) {
            tabBar.barTintColor = [UIColor colorWithWhite:0.10 alpha:1.0];
        }
        if ([tabBar respondsToSelector:@selector(setUnselectedItemTintColor:)]) {
            tabBar.unselectedItemTintColor = [UIColor colorWithWhite:0.65 alpha:1.0];
        }
    } else if (self.designStyle == RBDesignStyleDarkMetal) {
        UIImage *bg = [self gradientBarImageWithTop:[UIColor colorWithRed:0.20 green:0.21 blue:0.24 alpha:1.0]
                                             bottom:[UIColor colorWithRed:0.08 green:0.09 blue:0.10 alpha:1.0]
                                             height:49.0
                                          highlight:YES];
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
    if (tex) {
        tableView.backgroundColor = [UIColor colorWithPatternImage:tex];
        UIView *bgView = [[UIView alloc] initWithFrame:tableView.bounds];
        bgView.backgroundColor = [UIColor colorWithPatternImage:tex];
        tableView.backgroundView = bgView;
    } else {
        UIColor *solid = (self.designStyle == RBDesignStyleDarkMetal)
            ? [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:1.0]
            : [UIColor colorWithWhite:0.94 alpha:1.0];
        tableView.backgroundColor = solid;
        tableView.backgroundView = nil;
    }
    tableView.separatorColor = [self separatorColor];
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
    UIColor *accent = [self accentUIColor];
    if (self.designStyle == RBDesignStyleIOS6Skeuo) {
        seg.tintColor = [UIColor whiteColor];
    } else if (self.designStyle == RBDesignStyleDarkMetal) {
        seg.tintColor = RBShadeColor(accent, 1.30);
    } else {
        seg.tintColor = accent;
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
        lbl.textColor = [UIColor colorWithRed:0.24 green:0.28 blue:0.34 alpha:1.0];
        lbl.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.75];
        lbl.shadowOffset = CGSizeMake(0, 1);
    }
    [v addSubview:lbl];
    return v;
}

@end
