#import <Foundation/Foundation.h>

@interface RBFTimeManager : NSObject

+ (instancetype)sharedManager;
+ (BOOL)isDeviceLocked;

- (void)startMonitoring;
- (void)tick;
- (BOOL)isCurrentlyLocked;
- (NSString *)lockReason;
- (void)grantExtensionMinutes:(NSInteger)minutes;
- (void)unlockForToday;

@end
