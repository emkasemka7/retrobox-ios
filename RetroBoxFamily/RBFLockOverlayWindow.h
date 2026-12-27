#import <UIKit/UIKit.h>

@interface RBFLockOverlayWindow : UIWindow

+ (instancetype)sharedOverlay;
+ (instancetype)existingOverlay;
+ (BOOL)isCurrentlyShowing;

- (void)showWithReason:(NSString *)reason;
- (void)dismissLock;
- (BOOL)isShowing;

@end
