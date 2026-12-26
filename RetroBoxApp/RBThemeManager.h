#import <UIKit/UIKit.h>

extern NSString *const RBThemeDidChangeNotification;

typedef NS_ENUM(NSInteger, RBDesignStyle) {
    RBDesignStyleIOS6Skeuo = 0,
    RBDesignStyleIOS7Flat  = 1,
    RBDesignStyleDarkMetal = 2
};

typedef NS_ENUM(NSInteger, RBBackgroundTexture) {
    RBBackgroundTexturePinstripes = 0,
    RBBackgroundTextureLinen      = 1,
    RBBackgroundTextureWood       = 2,
    RBBackgroundTextureWarmPaper  = 3,
    RBBackgroundTextureSolid      = 4
};

typedef NS_ENUM(NSInteger, RBAccentColor) {
    RBAccentColorSteelBlue = 0,
    RBAccentColorAppStore  = 1,
    RBAccentColorCydia     = 2,
    RBAccentColorGraphite  = 3,
    RBAccentColorRuby      = 4,
    RBAccentColorEmerald   = 5
};

typedef NS_ENUM(NSInteger, RBIconShape) {
    RBIconShapeClassic = 0,
    RBIconShapeRounded = 1,
    RBIconShapeSharp   = 2
};

typedef NS_ENUM(NSInteger, RBButtonStyle) {
    RBButtonStyleGlossyIOS6 = 0,
    RBButtonStyleOutline    = 1,
    RBButtonStyleCapsule    = 2
};

@interface RBThemeManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, assign) RBDesignStyle designStyle;
@property (nonatomic, assign) RBBackgroundTexture bgTexture;
@property (nonatomic, assign) RBAccentColor accentColor;
@property (nonatomic, assign) RBIconShape iconShape;
@property (nonatomic, assign) RBButtonStyle buttonStyle;

@property (nonatomic, assign) BOOL iconGlossEnabled;
@property (nonatomic, assign) BOOL iconShadowEnabled;
@property (nonatomic, assign) BOOL compactRowsEnabled;
@property (nonatomic, assign) BOOL strictIOSOnly;

- (void)resetToDefaults;

// Colors & metrics
- (UIColor *)accentUIColor;
- (UIColor *)accentDarkUIColor;
- (UIColor *)primaryTextColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)cellBackgroundColor;
- (UIColor *)cellSelectedColor;
- (UIColor *)separatorColor;
- (BOOL)isDarkStyle;
- (CGFloat)appRowHeight;
- (CGFloat)cornerRadiusForIconSize:(CGFloat)size;

// Display names
+ (NSArray *)designStyleNames;
+ (NSArray *)bgTextureNames;
+ (NSArray *)accentColorNames;
+ (NSArray *)iconShapeNames;
+ (NSArray *)buttonStyleNames;
+ (UIColor *)colorForAccent:(RBAccentColor)accent;

// Procedural CoreGraphics images
- (UIImage *)backgroundTextureImage;
- (UIImage *)glossOverlayImageForSize:(CGSize)size cornerRadius:(CGFloat)radius;
- (UIImage *)badgeBackgroundImageForSize:(CGSize)size;
- (UIImage *)settingsTabBarIcon;
- (UIImage *)colorSwatchImageForAccent:(RBAccentColor)accent diameter:(CGFloat)diameter;
- (UIImage *)appIconPlaceholder;

// UIKit styling helpers
- (void)applyToNavigationBar:(UINavigationBar *)navBar;
- (void)applyToTabBar:(UITabBar *)tabBar;
- (void)applyToTableView:(UITableView *)tableView;
- (void)applyToSearchBar:(UISearchBar *)searchBar;
- (void)applyToSegmentedControl:(UISegmentedControl *)seg;
- (UIView *)sectionHeaderViewWithTitle:(NSString *)title tableWidth:(CGFloat)width;

@end
