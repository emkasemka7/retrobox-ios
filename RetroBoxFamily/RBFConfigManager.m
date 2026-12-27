#import "RBFConfigManager.h"
#import <CommonCrypto/CommonDigest.h>

NSString *const kRBFPrefsPath          = @"/var/mobile/Library/Preferences/com.retrobox.family.plist";
NSString *const kRBFReloadNotification = @"com.retrobox.family/reload";

static void RBFReloadCallback(CFNotificationCenterRef center,
                              void *observer,
                              CFStringRef name,
                              const void *object,
                              CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[RBFConfigManager sharedManager] reloadConfig];
    });
}

@interface RBFConfigManager ()
@property (nonatomic, strong) NSString *pinHash;
@property (nonatomic, readwrite) BOOL enabled;
@property (nonatomic, readwrite) NSInteger dailyLimitMinutes;
@property (nonatomic, readwrite) BOOL scheduleEnabled;
@property (nonatomic, readwrite) NSInteger allowedStartHour;
@property (nonatomic, readwrite) NSInteger allowedEndHour;
@property (nonatomic, readwrite) BOOL blockUninstall;
@property (nonatomic, readwrite) BOOL blockDateTime;
@property (nonatomic, readwrite) NSArray *blockedBundleIDs;
@end

@implementation RBFConfigManager

+ (instancetype)sharedManager {
    static RBFConfigManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[self alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self reloadConfig];
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            RBFReloadCallback,
            (__bridge CFStringRef)kRBFReloadNotification,
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
    }
    return self;
}

+ (NSString *)sha256Hex:(NSString *)input {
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

- (void)reloadConfig {
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:kRBFPrefsPath];
    if (![dict isKindOfClass:[NSDictionary class]]) {
        // Fail-safe: completely passive if plist is missing or unreadable
        self.enabled = NO;
        self.pinHash = nil;
        self.dailyLimitMinutes = 0;
        self.scheduleEnabled = NO;
        self.allowedStartHour = 8;
        self.allowedEndHour = 21;
        self.blockUninstall = NO;
        self.blockDateTime = NO;
        self.blockedBundleIDs = @[];
        return;
    }

    self.pinHash = [dict[@"pinHash"] isKindOfClass:[NSString class]] ? dict[@"pinHash"] : nil;
    self.enabled = [dict[@"enabled"] respondsToSelector:@selector(boolValue)] ? [dict[@"enabled"] boolValue] : NO;
    self.dailyLimitMinutes = [dict[@"dailyLimitMinutes"] respondsToSelector:@selector(integerValue)] ? [dict[@"dailyLimitMinutes"] integerValue] : 0;
    self.scheduleEnabled = [dict[@"scheduleEnabled"] respondsToSelector:@selector(boolValue)] ? [dict[@"scheduleEnabled"] boolValue] : NO;
    self.allowedStartHour = [dict[@"allowedStartHour"] respondsToSelector:@selector(integerValue)] ? [dict[@"allowedStartHour"] integerValue] : 8;
    self.allowedEndHour = [dict[@"allowedEndHour"] respondsToSelector:@selector(integerValue)] ? [dict[@"allowedEndHour"] integerValue] : 21;
    self.blockUninstall = [dict[@"blockUninstall"] respondsToSelector:@selector(boolValue)] ? [dict[@"blockUninstall"] boolValue] : YES;
    self.blockDateTime = [dict[@"blockDateTime"] respondsToSelector:@selector(boolValue)] ? [dict[@"blockDateTime"] boolValue] : YES;

    NSMutableArray *blocked = [NSMutableArray arrayWithObjects:@"com.saurik.Cydia", @"com.tigisoftware.Filza", nil];
    id extra = dict[@"blockedBundleIDs"];
    if ([extra isKindOfClass:[NSArray class]]) {
        for (id b in extra) {
            if ([b isKindOfClass:[NSString class]] && [(NSString *)b length] > 0 && ![blocked containsObject:b]) {
                [blocked addObject:b];
            }
        }
    }
    self.blockedBundleIDs = blocked;
}

- (BOOL)hasValidPINHash {
    return (self.pinHash.length == CC_SHA256_DIGEST_LENGTH * 2);
}

- (BOOL)isActive {
    // Fail-safe: never lock user out if disabled or no valid PIN hash configured
    return (self.enabled && [self hasValidPINHash]);
}

- (BOOL)verifyPIN:(NSString *)pin {
    if (![self hasValidPINHash] || pin.length == 0) return NO;
    NSString *candidate = [RBFConfigManager sha256Hex:pin];
    return [candidate isEqualToString:self.pinHash];
}

+ (BOOL)saveConfigDictionary:(NSDictionary *)dict {
    if (!dict) return NO;
    BOOL ok = [dict writeToFile:kRBFPrefsPath atomically:YES];
    if (ok) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            (__bridge CFStringRef)kRBFReloadNotification,
            NULL,
            NULL,
            true
        );
    }
    return ok;
}

@end
