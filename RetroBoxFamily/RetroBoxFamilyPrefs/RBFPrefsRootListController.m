#import "RBFPrefsRootListController.h"
#import "RBFAppPickerViewController.h"
#import "../RBFConfigManager.h"
#import <CommonCrypto/CommonDigest.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>

static NSString *RBFSHA256Hex(NSString *input) {
    if (!input || input.length == 0) return nil;
    const char *cstr = [input UTF8String];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(cstr, (CC_LONG)strlen(cstr), digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return hex;
}

static BOOL RBFIsValidFourDigitPIN(NSString *pin) {
    if (!pin || pin.length != 4) return NO;
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    NSCharacterSet *inputSet = [NSCharacterSet characterSetWithCharactersInString:pin];
    return [digits isSupersetOfSet:inputSet];
}

static NSArray *RBFParseBundleIDsText(NSString *text) {
    if (![text isKindOfClass:[NSString class]] || text.length == 0) {
        return @[];
    }
    NSCharacterSet *separators = [NSCharacterSet characterSetWithCharactersInString:@",\n\r"];
    NSArray *parts = [text componentsSeparatedByCharactersInSet:separators];
    NSMutableArray *result = [NSMutableArray array];
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    for (NSString *raw in parts) {
        NSString *trimmed = [raw stringByTrimmingCharactersInSet:ws];
        if (trimmed.length > 0 && ![result containsObject:trimmed]) {
            [result addObject:trimmed];
        }
    }
    return result;
}

@interface RBFPrefsRootListController () <UIAlertViewDelegate>
@property (nonatomic, strong) NSMutableDictionary *prefs;
@end

@implementation RBFPrefsRootListController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self loadPrefsFromDisk];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self loadPrefsFromDisk];
    [self reloadSpecifiers];
}

- (void)openAppPicker {
    RBFAppPickerViewController *picker = [[RBFAppPickerViewController alloc] initWithStyle:UITableViewStyleGrouped];
    [self.navigationController pushViewController:picker animated:YES];
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)loadPrefsFromDisk {
    NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:kRBFPrefsPath];
    if ([disk isKindOfClass:[NSDictionary class]]) {
        self.prefs = [disk mutableCopy];
    } else {
        self.prefs = [NSMutableDictionary dictionary];
    }
    if (!self.prefs[@"blockedBundleIDsText"] && [self.prefs[@"blockedBundleIDs"] isKindOfClass:[NSArray class]]) {
        self.prefs[@"blockedBundleIDsText"] = [(NSArray *)self.prefs[@"blockedBundleIDs"] componentsJoinedByString:@", "];
    }
}

- (void)savePrefsAndNotify {
    [self.view endEditing:YES];
    NSString *rawText = [self.prefs[@"blockedBundleIDsText"] isKindOfClass:[NSString class]]
        ? self.prefs[@"blockedBundleIDsText"]
        : @"";
    self.prefs[@"blockedBundleIDs"] = RBFParseBundleIDsText(rawText);

    // Never persist any plaintext PIN field if somehow injected
    [self.prefs removeObjectForKey:@"pin"];
    [self.prefs removeObjectForKey:@"pinCode"];

    [self.prefs writeToFile:kRBFPrefsPath atomically:YES];
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kRBFReloadNotification,
        NULL,
        NULL,
        true
    );
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    if (!self.prefs) {
        [self loadPrefsFromDisk];
    }
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return nil;
    id value = self.prefs[key];
    if (value != nil) {
        return value;
    }
    return [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    if (!self.prefs) {
        [self loadPrefsFromDisk];
    }
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return;

    if ([key isEqualToString:@"dailyLimitMinutes"]) {
        NSInteger mins = [value integerValue];
        if (mins < 0) mins = 0;
        self.prefs[key] = @(mins);
    } else if ([key isEqualToString:@"allowedStartHour"] || [key isEqualToString:@"allowedEndHour"]) {
        NSInteger hour = [value integerValue];
        if (hour < 0) hour = 0;
        if (hour > 23) hour = 23;
        self.prefs[key] = @(hour);
    } else if ([key isEqualToString:@"blockedBundleIDsText"]) {
        NSString *text = [value isKindOfClass:[NSString class]] ? value : @"";
        self.prefs[key] = text;
        self.prefs[@"blockedBundleIDs"] = RBFParseBundleIDsText(text);
    } else if (value) {
        self.prefs[key] = value;
    } else {
        [self.prefs removeObjectForKey:key];
    }

    [self savePrefsAndNotify];
}

- (void)setParentalPIN {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Родительский PIN"
                                                    message:@"Введите новый 4-значный PIN-код:"
                                                   delegate:self
                                          cancelButtonTitle:@"Отмена"
                                          otherButtonTitles:@"Сохранить", nil];
    alert.alertViewStyle = UIAlertViewStyleSecureTextInput;
    alert.tag = 1001;
    UITextField *tf = [alert textFieldAtIndex:0];
    if (tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.placeholder = @"0000";
    }
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag != 1001 || buttonIndex != 1) {
        return;
    }
    NSString *pin = [alertView textFieldAtIndex:0].text ?: @"";
    if (!RBFIsValidFourDigitPIN(pin)) {
        UIAlertView *err = [[UIAlertView alloc] initWithTitle:@"Неверный PIN"
                                                      message:@"PIN должен состоять ровно из 4 цифр (0–9)."
                                                     delegate:nil
                                            cancelButtonTitle:@"OK"
                                            otherButtonTitles:nil];
        [err show];
        return;
    }

    NSString *hash = RBFSHA256Hex(pin);
    if (hash.length != CC_SHA256_DIGEST_LENGTH * 2) {
        return;
    }
    if (!self.prefs) {
        [self loadPrefsFromDisk];
    }
    self.prefs[@"pinHash"] = hash;
    [self savePrefsAndNotify];

    UIAlertView *ok = [[UIAlertView alloc] initWithTitle:@"PIN сохранён"
                                                 message:@"Хеш SHA-256 успешно записан."
                                                delegate:nil
                                       cancelButtonTitle:@"OK"
                                       otherButtonTitles:nil];
    [ok show];
}

- (void)saveAndReload {
    [self savePrefsAndNotify];
    UIAlertView *ok = [[UIAlertView alloc] initWithTitle:@"RetroBox Family"
                                                 message:@"Настройки сохранены и применены."
                                                delegate:nil
                                       cancelButtonTitle:@"OK"
                                       otherButtonTitles:nil];
    [ok show];
}

@end
