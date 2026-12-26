#import <UIKit/UIKit.h>

@interface RBFLockOverlayWindow : UIWindow

+ (instancetype)sharedOverlay;

- (void)showWithReason:(NSString *)reason;
- (void)dismissLock;
- (BOOL)isShowing;

@end
