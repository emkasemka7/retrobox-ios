#import <Foundation/Foundation.h>

extern NSString *const kRBFPrefsPath;
extern NSString *const kRBFReloadNotification;

@interface RBFConfigManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, readonly) BOOL isActive; // YES only when plist exists, enabled==YES, and valid PIN hash set
@property (nonatomic, readonly) BOOL enabled;
@property (nonatomic, readonly) NSInteger dailyLimitMinutes;
@property (nonatomic, readonly) BOOL scheduleEnabled;
@property (nonatomic, readonly) NSInteger allowedStartHour;
@property (nonatomic, readonly) NSInteger allowedEndHour;
@property (nonatomic, readonly) BOOL blockUninstall;
@property (nonatomic, readonly) BOOL blockDateTime;
@property (nonatomic, readonly) NSArray *blockedBundleIDs;

- (void)reloadConfig;
- (BOOL)hasValidPINHash;
- (BOOL)verifyPIN:(NSString *)pin;
+ (NSString *)sha256Hex:(NSString *)input;
+ (BOOL)saveConfigDictionary:(NSDictionary *)dict;

@end
