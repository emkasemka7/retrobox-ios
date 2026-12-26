#import "RBAppDelegate.h"
#import "RBStoreData.h"
#import "RBFeaturedViewController.h"
#import "RBSearchViewController.h"
#import "RBDownloadsViewController.h"
#import "RBThemeManager.h"
#import "RBSettingsViewController.h"

@interface RBAppDelegate ()
@property (nonatomic, strong) UITabBarController *tabController;
@end

@implementation RBAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    RBFeaturedViewController *featuredVC = [[RBFeaturedViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *featuredNav = [[UINavigationController alloc] initWithRootViewController:featuredVC];
    featuredNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemFeatured tag:0];

    RBSearchViewController *searchVC = [[RBSearchViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *searchNav = [[UINavigationController alloc] initWithRootViewController:searchVC];
    searchNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemSearch tag:1];

    RBDownloadsViewController *dlVC = [[RBDownloadsViewController alloc] initWithStyle:UITableViewStyleGrouped];
    UINavigationController *dlNav = [[UINavigationController alloc] initWithRootViewController:dlVC];
    dlNav.tabBarItem = [[UITabBarItem alloc] initWithTabBarSystemItem:UITabBarSystemItemDownloads tag:2];
    RBSettingsViewController *settingsVC = [[RBSettingsViewController alloc] initWithStyle:UITableViewStyleGrouped];
    UINavigationController *settingsNav = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    UIImage *gearIcon = [[RBThemeManager sharedManager] settingsTabBarIcon];
    settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:gearIcon tag:3];

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[
        featuredNav,
        searchNav,
        dlNav,
        settingsNav
    ];
    self.tabController = tabs;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyThemeToBars)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyThemeToBars];

    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];

    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"RB_BETA_UNLOCKED"]) {
        [self promptBetaCode];
    }

    return YES;
}

- (void)applyThemeToBars {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTabBar:self.tabController.tabBar];
    for (UIViewController *vc in self.tabController.viewControllers) {
        if ([vc isKindOfClass:[UINavigationController class]]) {
            [tm applyToNavigationBar:((UINavigationController *)vc).navigationBar];
        }
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)promptBetaCode {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"RetroBox iOS Beta"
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
