#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "RBFConfigManager.h"
#import "RBFTimeManager.h"
#import "RBFLockOverlayWindow.h"

@interface SBApplicationIcon : NSObject
- (NSString *)applicationBundleID;
@end

@interface PSListController : UIViewController
@end

@interface RBFPINPromptDelegate : NSObject <UIAlertViewDelegate>
@property (nonatomic, copy) void (^completion)(BOOL allowed);
@end

@implementation RBFPINPromptDelegate
- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    BOOL ok = NO;
    if (buttonIndex == 1) {
        NSString *pin = [alertView textFieldAtIndex:0].text ?: @"";
        ok = [[RBFConfigManager sharedManager] verifyPIN:pin];
    }
    if (self.completion) self.completion(ok);
}
@end

static RBFPINPromptDelegate *gActivePINDelegate = nil;

static void RBFAskPIN(NSString *title, NSString *msg, void (^done)(BOOL allowed)) {
    dispatch_async(dispatch_get_main_queue(), ^{
        gActivePINDelegate = [[RBFPINPromptDelegate alloc] init];
        gActivePINDelegate.completion = ^(BOOL ok) {
            if (done) done(ok);
            gActivePINDelegate = nil;
        };
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:title
                                                    message:msg
                                                   delegate:gActivePINDelegate
                                          cancelButtonTitle:@"Отмена"
                                          otherButtonTitles:@"OK", nil];
        a.alertViewStyle = UIAlertViewStyleSecureTextInput;
        UITextField *tf = [a textFieldAtIndex:0];
        if (tf) tf.keyboardType = UIKeyboardTypeNumberPad;
        [a show];
    });
}

static BOOL RBFIsRestrictedBundle(NSString *bid) {
    if (!bid || bid.length == 0) return NO;
    RBFConfigManager *cfg = [RBFConfigManager sharedManager];
    if (!cfg.isActive) return NO;
    return [cfg.blockedBundleIDs containsObject:bid];
}

%group SBLaunchHooks

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[RBFConfigManager sharedManager] reloadConfig];
        [[RBFTimeManager sharedManager] startMonitoring];
    });
}
%end

%end

%group SBMenuHooks

%hook SpringBoard
- (BOOL)_handleMenuButtonEvent {
    if ([RBFConfigManager sharedManager].isActive && [RBFLockOverlayWindow isCurrentlyShowing] && ![RBFTimeManager isDeviceLocked]) {
        return YES; // Swallow Home button while locked
    }
    return %orig;
}
%end

%end

%group SBIconUninstallHooks

%hook SBIconController
- (void)uninstallIcon:(id)icon animate:(BOOL)animate {
    RBFConfigManager *cfg = [RBFConfigManager sharedManager];
    if (cfg.isActive && cfg.blockUninstall) {
        RBFAskPIN(@"Защита от удаления", @"Введите родительский PIN для удаления приложения:", ^(BOOL allowed) {
            if (allowed) %orig;
        });
        return;
    }
    %orig;
}
%end

%end

%group SBAppLaunchHooks

%hook SBApplicationIcon
- (void)launchFromLocation:(int)location {
    NSString *bid = [self respondsToSelector:@selector(applicationBundleID)]
        ? [self performSelector:@selector(applicationBundleID)]
        : nil;
    if (RBFIsRestrictedBundle(bid)) {
        RBFAskPIN(@"Доступ ограничен", @"Введите родительский PIN для запуска:", ^(BOOL allowed) {
            if (allowed) %orig;
        });
        return;
    }
    %orig;
}
%end

%end

%group PreferencesHooks

%hook PSListController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    RBFConfigManager *cfg = [RBFConfigManager sharedManager];
    if (!cfg.isActive) return;

    NSString *clsName = NSStringFromClass([self class]) ?: @"";
    BOOL isDateTime = (cfg.blockDateTime &&
        ([clsName rangeOfString:@"DateTime"].location != NSNotFound ||
         [clsName rangeOfString:@"TimeZone"].location != NSNotFound));
    BOOL isOwnPrefs = ([clsName isEqualToString:@"RBFPrefsRootListController"]);

    if (isDateTime || isOwnPrefs) {
        NSString *msg = isDateTime
            ? @"Настройки даты и времени защищены родительским контролем."
            : @"Введите PIN для открытия настроек RetroBox Family.";
        RBFAskPIN(@"RetroBox Family", msg, ^(BOOL allowed) {
            if (!allowed && [self respondsToSelector:@selector(navigationController)]) {
                UINavigationController *nav = [self performSelector:@selector(navigationController)];
                [nav popViewControllerAnimated:YES];
            }
        });
    }
}
%end

%end

%ctor {
    @autoreleasepool {
        NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
        if ([bid isEqualToString:@"com.apple.springboard"]) {
            Class sbCls = objc_getClass("SpringBoard");
            if (sbCls && [sbCls instancesRespondToSelector:@selector(applicationDidFinishLaunching:)]) {
                %init(SBLaunchHooks);
            }
            if (sbCls && [sbCls instancesRespondToSelector:@selector(_handleMenuButtonEvent)]) {
                %init(SBMenuHooks);
            }
            Class iconCtrlCls = objc_getClass("SBIconController");
            if (iconCtrlCls && [iconCtrlCls instancesRespondToSelector:@selector(uninstallIcon:animate:)]) {
                %init(SBIconUninstallHooks);
            }
            Class appIconCls = objc_getClass("SBApplicationIcon");
            if (appIconCls && [appIconCls instancesRespondToSelector:@selector(launchFromLocation:)]) {
                %init(SBAppLaunchHooks);
            }
        } else if ([bid isEqualToString:@"com.apple.Preferences"]) {
            Class psCls = objc_getClass("PSListController");
            if (psCls && [psCls instancesRespondToSelector:@selector(viewWillAppear:)]) {
                %init(PreferencesHooks);
            }
        }
    }
}
