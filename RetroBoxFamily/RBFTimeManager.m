#import "RBFTimeManager.h"
#import "RBFConfigManager.h"
#import "RBFLockOverlayWindow.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

static NSTimeInterval RBFMonotonicSeconds(void) {
    return CACurrentMediaTime();
}

static BOOL RBFCheckDeviceLockedOrScreenOff(void) {
    Class lsCls = objc_getClass("SBLockScreenManager");
    if (lsCls && [lsCls respondsToSelector:@selector(sharedInstance)]) {
        id lsMgr = [lsCls performSelector:@selector(sharedInstance)];
        if (lsMgr && [lsMgr respondsToSelector:@selector(isUILocked)]) {
            BOOL (*msgSendBool)(id, SEL) = (BOOL (*)(id, SEL))objc_msgSend;
            if (msgSendBool(lsMgr, @selector(isUILocked))) {
                return YES;
            }
        }
    }

    Class blCls = objc_getClass("SBBacklightController");
    if (blCls && [blCls respondsToSelector:@selector(sharedInstance)]) {
        id blMgr = [blCls performSelector:@selector(sharedInstance)];
        if (blMgr && [blMgr respondsToSelector:@selector(screenIsOn)]) {
            BOOL (*msgSendBool)(id, SEL) = (BOOL (*)(id, SEL))objc_msgSend;
            if (!msgSendBool(blMgr, @selector(screenIsOn))) {
                return YES;
            }
        }
    }

    return NO;
}

@interface RBFTimeManager ()
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, assign) NSTimeInterval lastTickMono;
@property (nonatomic, assign) NSTimeInterval usedSecondsToday;
@property (nonatomic, assign) NSTimeInterval bonusSeconds;
@property (nonatomic, assign) BOOL warningShown;
@property (nonatomic, assign) BOOL unlockedForToday;
@property (nonatomic, assign) NSInteger lastDayOrdinal;
@property (nonatomic, strong) NSString *currentLockReason;
@end

@implementation RBFTimeManager

+ (instancetype)sharedManager {
    static RBFTimeManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[self alloc] init];
    });
    return inst;
}

+ (BOOL)isDeviceLocked {
    return RBFCheckDeviceLockedOrScreenOff();
}

- (NSInteger)currentDayOrdinal {
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:(NSYearCalendarUnit | NSMonthCalendarUnit | NSDayCalendarUnit) fromDate:[NSDate date]];
    return c.year * 10000 + c.month * 100 + c.day;
}

- (void)startMonitoring {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.timer) return;
        self.lastTickMono = RBFMonotonicSeconds();
        self.lastDayOrdinal = [self currentDayOrdinal];
        self.timer = [NSTimer scheduledTimerWithTimeInterval:15.0
                                                      target:self
                                                    selector:@selector(tick)
                                                    userInfo:nil
                                                     repeats:YES];
    });
}

- (BOOL)isOutsideAllowedSchedule:(RBFConfigManager *)cfg {
    if (!cfg.scheduleEnabled) return NO;
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:NSHourCalendarUnit fromDate:[NSDate date]];
    NSInteger h = c.hour;
    if (cfg.allowedStartHour <= cfg.allowedEndHour) {
        return (h < cfg.allowedStartHour || h >= cfg.allowedEndHour);
    }
    return (h >= cfg.allowedEndHour && h < cfg.allowedStartHour);
}

- (void)tick {
    RBFConfigManager *cfg = [RBFConfigManager sharedManager];
    if (!cfg.isActive) {
        self.currentLockReason = nil;
        [[RBFLockOverlayWindow existingOverlay] dismissLock];
        return;
    }

    // Never count time or show overlay while device is locked or screen is off
    if (RBFCheckDeviceLockedOrScreenOff()) {
        self.lastTickMono = RBFMonotonicSeconds();
        [[RBFLockOverlayWindow existingOverlay] dismissLock];
        return;
    }

    NSInteger day = [self currentDayOrdinal];
    if (day != self.lastDayOrdinal) {
        self.lastDayOrdinal = day;
        self.usedSecondsToday = 0;
        self.bonusSeconds = 0;
        self.warningShown = NO;
        self.unlockedForToday = NO;
    }

    if (self.unlockedForToday) {
        self.currentLockReason = nil;
        [[RBFLockOverlayWindow existingOverlay] dismissLock];
        return;
    }

    // Advance usage strictly by monotonic clock delta (immune to wall-clock jumps)
    NSTimeInterval nowMono = RBFMonotonicSeconds();
    NSTimeInterval delta = nowMono - self.lastTickMono;
    self.lastTickMono = nowMono;
    if (delta > 0 && delta < 120.0) {
        self.usedSecondsToday += delta;
    }

    if ([self isOutsideAllowedSchedule:cfg]) {
        self.currentLockReason = [NSString stringWithFormat:@"Сейчас не время для игр (%ld:00–%ld:00).",
                                  (long)cfg.allowedStartHour, (long)cfg.allowedEndHour];
        [[RBFLockOverlayWindow sharedOverlay] showWithReason:self.currentLockReason];
        return;
    }

    if (cfg.dailyLimitMinutes > 0) {
        NSTimeInterval limitSec = (NSTimeInterval)cfg.dailyLimitMinutes * 60.0 + self.bonusSeconds;
        NSTimeInterval remaining = limitSec - self.usedSecondsToday;
        if (remaining <= 0) {
            self.currentLockReason = @"Дневной лимит экранного времени истёк.";
            [[RBFLockOverlayWindow sharedOverlay] showWithReason:self.currentLockReason];
            return;
        }
        if (remaining <= 300.0 && !self.warningShown) {
            self.warningShown = YES;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIAlertView *w = [[UIAlertView alloc] initWithTitle:@"RetroBox Family"
                                                            message:@"До конца экранного времени осталось 5 минут."
                                                           delegate:nil
                                                  cancelButtonTitle:@"OK"
                                                  otherButtonTitles:nil];
                [w show];
            });
        }
    }

    self.currentLockReason = nil;
    [[RBFLockOverlayWindow existingOverlay] dismissLock];
}

- (BOOL)isCurrentlyLocked {
    return (self.currentLockReason != nil);
}

- (NSString *)lockReason {
    return self.currentLockReason;
}

- (void)grantExtensionMinutes:(NSInteger)minutes {
    self.bonusSeconds += (NSTimeInterval)minutes * 60.0;
    self.warningShown = NO;
    self.currentLockReason = nil;
    [[RBFLockOverlayWindow existingOverlay] dismissLock];
}

- (void)unlockForToday {
    self.unlockedForToday = YES;
    self.currentLockReason = nil;
    [[RBFLockOverlayWindow existingOverlay] dismissLock];
}

@end
