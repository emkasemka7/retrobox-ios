#import "RBAppDelegate.h"
#import "RBStoreData.h"
#import "RBThemeManager.h"
#import "RBFeaturedViewController.h"
#import "RBSearchViewController.h"
#import "RBTweaksViewController.h"
#import "RBDownloadsViewController.h"
#import "RBSettingsViewController.h"

@interface RBAppDelegate ()
@property (nonatomic, strong) UITabBarController *tabController;
@property (nonatomic, strong) UINavigationController *featuredNav;
@property (nonatomic, strong) UINavigationController *searchNav;
@property (nonatomic, strong) UINavigationController *tweaksNav;
@property (nonatomic, strong) UINavigationController *dlNav;
@property (nonatomic, strong) UINavigationController *settingsNav;
@end

@implementation RBAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    RBFeaturedViewController *featuredVC = [[RBFeaturedViewController alloc] initWithStyle:UITableViewStylePlain];
    self.featuredNav = [[UINavigationController alloc] initWithRootViewController:featuredVC];
    self.featuredNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Подборки"
                                                                image:[[[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemFeatured tag:0] image]
                                                                  tag:0];
    self.featuredNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemFeatured tag:0];

    RBSearchViewController *searchVC = [[RBSearchViewController alloc] initWithStyle:UITableViewStylePlain];
    self.searchNav = [[UINavigationController alloc] initWithRootViewController:searchVC];
    self.searchNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemSearch tag:1];

    RBTweaksViewController *tweaksVC = [[RBTweaksViewController alloc] initWithStyle:UITableViewStyleGrouped];
    self.tweaksNav = [[UINavigationController alloc] initWithRootViewController:tweaksVC];
    self.tweaksNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Твики"
                                                              image:[[RBThemeManager sharedManager] tweaksTabBarIcon]
                                                                tag:2];

    RBDownloadsViewController *dlVC = [[RBDownloadsViewController alloc] initWithStyle:UITableViewStyleGrouped];
    self.dlNav = [[UINavigationController alloc] initWithRootViewController:dlVC];
    self.dlNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemDownloads tag:3];

    RBSettingsViewController *settingsVC = [[RBSettingsViewController alloc] initWithStyle:UITableViewStyleGrouped];
    self.settingsNav = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    self.settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Настройки"
                                                                image:[[RBThemeManager sharedManager] settingsTabBarIcon]
                                                                  tag:4];

    self.tabController = [[UITabBarController alloc] init];
    [self updateTabsForChildMode];
    [self applyThemeToBars];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyThemeToBars)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateTabsForChildMode)
                                                 name:RBChildModeDidChangeNotification
                                               object:nil];

    self.window.rootViewController = self.tabController;
    [self.window makeKeyAndVisible];

    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"RB_BETA_UNLOCKED"]) {
        [self promptBetaCode];
    }
    return YES;
}

- (void)updateTabsForChildMode {
    if ([RBThemeManager sharedManager].childModeEnabled) {
        self.tabController.viewControllers = @[self.featuredNav, self.dlNav, self.settingsNav];
    } else {
        self.tabController.viewControllers = @[self.featuredNav, self.searchNav, self.tweaksNav, self.dlNav, self.settingsNav];
    }
    for (UINavigationController *nav in self.tabController.viewControllers) {
        [nav.topViewController.view setNeedsLayout];
    }
}

- (void)applyThemeToBars {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTabBar:self.tabController.tabBar];
    for (UINavigationController *nav in @[self.featuredNav, self.searchNav, self.tweaksNav, self.dlNav, self.settingsNav]) {
        [tm applyToNavigationBar:nav.navigationBar];
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)promptBetaCode {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"RetroBox Beta"
                                                    message:@"Введите код бета-доступа (например, RETRO-BETA-26):"
                                                   delegate:self
                                          cancelButtonTitle:nil
                                          otherButtonTitles:@"Войти", nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    NSString *code = [alertView textFieldAtIndex:0].text;
    if ([RBStoreData isValidBetaCode:code]) {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"RB_BETA_UNLOCKED"];
        [[NSUserDefaults standardUserDefaults] synchronize];
    } else {
        [self promptBetaCode];
    }
}

@end
