#import "RBFAppPickerViewController.h"
#import "../RBFConfigManager.h"
#import <CommonCrypto/CommonDigest.h>
#import <objc/runtime.h>

@interface RBFAppPickerViewController () <UIAlertViewDelegate>
@property (nonatomic, strong) NSArray *apps;
@property (nonatomic, strong) NSMutableSet *blockedSet;
@property (nonatomic, strong) NSString *pendingUnblockBundleID;
@end

@implementation RBFAppPickerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Выбрать приложения";
    [self reloadBlockedSet];
    [self loadInstalledApps];
}

- (NSMutableDictionary *)readPrefsDict {
    NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:kRBFPrefsPath];
    return [disk isKindOfClass:[NSDictionary class]] ? [disk mutableCopy] : [NSMutableDictionary dictionary];
}

- (void)reloadBlockedSet {
    NSDictionary *dict = [self readPrefsDict];
    self.blockedSet = [NSMutableSet set];
    id arr = dict[@"blockedBundleIDs"];
    if ([arr isKindOfClass:[NSArray class]]) {
        for (id b in arr) {
            if ([b isKindOfClass:[NSString class]] && [(NSString *)b length] > 0) {
                [self.blockedSet addObject:b];
            }
        }
    }
}

- (void)saveBlockedSetAndNotify {
    NSMutableDictionary *dict = [self readPrefsDict];
    NSArray *sorted = [[self.blockedSet allObjects] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    dict[@"blockedBundleIDs"] = sorted;
    dict[@"blockedBundleIDsText"] = [sorted componentsJoinedByString:@", "];
    [dict writeToFile:kRBFPrefsPath atomically:YES];
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kRBFReloadNotification,
        NULL,
        NULL,
        true
    );
}

- (void)loadInstalledApps {
    NSMutableArray *list = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];

    Class wsCls = NSClassFromString(@"LSApplicationWorkspace");
    if (wsCls && [wsCls respondsToSelector:@selector(defaultWorkspace)]) {
        id ws = [wsCls performSelector:@selector(defaultWorkspace)];
        if (ws && [ws respondsToSelector:@selector(allInstalledApplications)]) {
            NSArray *installed = [ws performSelector:@selector(allInstalledApplications)];
            if ([installed isKindOfClass:[NSArray class]]) {
                for (id proxy in installed) {
                    NSString *bid = nil;
                    if ([proxy respondsToSelector:@selector(applicationIdentifier)]) {
                        bid = [proxy performSelector:@selector(applicationIdentifier)];
                    }
                    if (![bid isKindOfClass:[NSString class]] || bid.length == 0) continue;
                    if ([bid isEqualToString:@"com.apple.springboard"] || [bid isEqualToString:@"com.apple.Preferences"]) {
                        continue;
                    }
                    if ([seen containsObject:bid]) continue;
                    [seen addObject:bid];

                    NSString *name = nil;
                    if ([proxy respondsToSelector:@selector(localizedName)]) {
                        name = [proxy performSelector:@selector(localizedName)];
                    }
                    if (![name isKindOfClass:[NSString class]] || name.length == 0) {
                        if ([proxy respondsToSelector:@selector(itemName)]) {
                            name = [proxy performSelector:@selector(itemName)];
                        }
                    }
                    if (![name isKindOfClass:[NSString class]] || name.length == 0) {
                        name = bid;
                    }
                    [list addObject:@{@"name": name, @"bundleID": bid}];
                }
            }
        }
    }

    if (list.count == 0) {
        [list addObject:@{@"name": @"Cydia", @"bundleID": @"com.saurik.Cydia"}];
        [list addObject:@{@"name": @"Filza", @"bundleID": @"com.tigisoftware.Filza"}];
    }

    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
    self.apps = list;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.apps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"RBFAppCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
    }
    NSDictionary *entry = self.apps[indexPath.row];
    NSString *bid = entry[@"bundleID"];
    cell.textLabel.text = entry[@"name"];
    cell.detailTextLabel.text = bid;
    cell.accessoryType = [self.blockedSet containsObject:bid]
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *entry = self.apps[indexPath.row];
    NSString *bid = entry[@"bundleID"];
    if ([self.blockedSet containsObject:bid]) {
        NSDictionary *dict = [self readPrefsDict];
        NSString *pinHash = [dict[@"pinHash"] isKindOfClass:[NSString class]] ? dict[@"pinHash"] : nil;
        if (pinHash.length == CC_SHA256_DIGEST_LENGTH * 2) {
            self.pendingUnblockBundleID = bid;
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Снять блокировку"
                                                            message:@"Введите родительский PIN (4 цифры):"
                                                           delegate:self
                                                  cancelButtonTitle:@"Отмена"
                                                  otherButtonTitles:@"OK", nil];
            alert.alertViewStyle = UIAlertViewStyleSecureTextInput;
            alert.tag = 2001;
            UITextField *tf = [alert textFieldAtIndex:0];
            if (tf) tf.keyboardType = UIKeyboardTypeNumberPad;
            [alert show];
            return;
        }
        [self.blockedSet removeObject:bid];
        [self saveBlockedSetAndNotify];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    } else {
        [self.blockedSet addObject:bid];
        [self saveBlockedSetAndNotify];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag != 2001) return;
    NSString *bid = self.pendingUnblockBundleID;
    self.pendingUnblockBundleID = nil;
    if (buttonIndex != 1 || !bid) return;

    NSString *pin = [alertView textFieldAtIndex:0].text ?: @"";
    NSDictionary *dict = [self readPrefsDict];
    NSString *storedHash = [dict[@"pinHash"] isKindOfClass:[NSString class]] ? dict[@"pinHash"] : nil;
    NSString *candidate = [RBFConfigManager sha256Hex:pin];
    if (storedHash && candidate && [candidate isEqualToString:storedHash]) {
        [self.blockedSet removeObject:bid];
        [self saveBlockedSetAndNotify];
        [self.tableView reloadData];
    } else {
        UIAlertView *err = [[UIAlertView alloc] initWithTitle:@"Неверный PIN"
                                                      message:@"Блокировка приложения не снята."
                                                     delegate:nil
                                            cancelButtonTitle:@"OK"
                                            otherButtonTitles:nil];
        [err show];
    }
}

@end
