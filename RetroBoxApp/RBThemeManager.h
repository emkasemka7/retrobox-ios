#import <UIKit/UIKit.h>

extern NSString *const RBThemeDidChangeNotification;
extern NSString *const RBChildModeDidChangeNotification;

typedef NS_ENUM(NSInteger, RBDesignStyle) {
    RBDesignStyleIOS6Skeuo = 0,
    RBDesignStyleIOS7Flat  = 1,
    RBDesignStyleDarkMetal = 2
};

typedef NS_ENUM(NSInteger, RBBackgroundTexture) {
    RBBackgroundTexturePinstripes = 0,
    RBBackgroundTextureLinen      = 1,
    RBBackgroundTextureWood       = 2,
    RBBackgroundTextureCanvas     = 3,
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

// Monotonic counter incremented on any theme change so cells re-style only when needed
@property (nonatomic, readonly) NSUInteger themeVersion;

// Child Mode ("Детский режим") with 4-digit PIN
@property (nonatomic, readonly) BOOL childModeEnabled;
- (BOOL)hasChildModePIN;
- (BOOL)verifyChildModePIN:(NSString *)pin;
- (void)enableChildModeWithPIN:(NSString *)pin;
- (void)disableChildMode;

- (void)resetToDefaults;

// Colors & metrics
- (UIColor *)accentUIColor;
- (UIColor *)primaryTextColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)cellBackgroundColor;
- (UIColor *)cellSelectedColor;
- (UIColor *)separatorColor;
- (UIColor *)solidBackgroundColor;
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

// Pre-rendered PNG assets (loaded once via imageNamed:, never redrawn on scroll)
- (UIImage *)backgroundTextureImage;
- (UIImage *)glossOverlayImage;
- (UIImage *)cardBackgroundImage;
- (UIImage *)installButtonImage;
- (UIImage *)openButtonImage;
- (UIImage *)versionsButtonImage;
- (UIImage *)settingsTabBarIcon;
- (UIImage *)tweaksTabBarIcon;
- (UIImage *)appIconPlaceholder;

// UIKit styling helpers
- (void)applyToNavigationBar:(UINavigationBar *)navBar;
- (void)applyToTabBar:(UITabBar *)tabBar;
- (void)applyToTableView:(UITableView *)tableView;
- (void)applyToCollectionView:(UICollectionView *)collectionView;
- (void)applyToSearchBar:(UISearchBar *)searchBar;
- (void)applyToSegmentedControl:(UISegmentedControl *)seg;
- (UIView *)sectionHeaderViewWithTitle:(NSString *)title tableWidth:(CGFloat)width;

@end
