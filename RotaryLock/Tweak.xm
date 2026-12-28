#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "RotaryDialView.h"

@interface SBDeviceLockViewWithKeypad : UIView
- (void)phonePad:(id)phonePad appendString:(NSString *)string;
@end

@interface SBAwayDeviceLockController : NSObject
@end

@interface SBUIPasscodeLockViewBase : UIView
@end

@interface SBUIPasscodeLockViewSimpleFixedDigitKeypad : SBUIPasscodeLockViewBase
@end

@interface SBLockScreenViewController : UIViewController
@end

@interface RLKeypadBridge : NSObject <RotaryDialViewDelegate>
@property (nonatomic, weak) UIView *passcodeView;
@property (nonatomic, assign) BOOL isLegacyIOS6;
@end

static char kRLDialViewKey;
static char kRLBridgeKey;
static char kRLSetupScheduledKey;

static BOOL RLIsDigitOnlyView(UIView *v) {
    if (!v) return NO;
    NSString *cls = NSStringFromClass([v class]) ?: @"";
    if ([cls rangeOfString:@"NumberPad"].location != NSNotFound &&
        [cls rangeOfString:@"Button"].location == NSNotFound) {
        return YES;
    }
    if ([cls rangeOfString:@"PhonePad"].location != NSNotFound) {
        return YES;
    }
    return NO;
}

static void RLHideStandardKeypadButtonsInView(UIView *root) {
    if (!root) return;
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub || [sub isKindOfClass:[RotaryDialView class]]) continue;
        NSString *cls = NSStringFromClass([sub class]) ?: @"";
        if ([cls rangeOfString:@"TPNumberPad"].location != NSNotFound ||
            [cls rangeOfString:@"SBPasscodeNumberPadButton"].location != NSNotFound ||
            [cls rangeOfString:@"TPRevealingRingView"].location != NSNotFound ||
            [cls rangeOfString:@"TPPhonePad"].location != NSNotFound ||
            [cls rangeOfString:@"SBUIPasscodeLockNumberPad"].location != NSNotFound) {
            sub.alpha = 0.0;
            sub.userInteractionEnabled = NO;
            continue;
        }
        if ([sub isKindOfClass:[UIButton class]]) {
            NSString *title = [(UIButton *)sub titleForState:UIControlStateNormal] ?: @"";
            if (title.length == 1 && [title rangeOfCharacterFromSet:[NSCharacterSet decimalDigitCharacterSet]].location != NSNotFound) {
                sub.alpha = 0.0;
                sub.userInteractionEnabled = NO;
            }
            continue;
        }
        if (sub.subviews.count > 0 && !RLIsDigitOnlyView(sub)) {
            RLHideStandardKeypadButtonsInView(sub);
        }
    }
}

static void RLFeedDigitIOS7To10(UIView *passcodeView, NSString *digit) {
    if (!passcodeView || digit.length == 0) return;

    SEL keyDownSel = @selector(passcodeLockNumberPad:keyDown:);
    if ([passcodeView respondsToSelector:keyDownSel]) {
        id pad = nil;
        Ivar padIvar = class_getInstanceVariable([passcodeView class], "_numberPad");
        if (!padIvar) {
            Class sup = class_getSuperclass([passcodeView class]);
            while (sup && !padIvar) {
                padIvar = class_getInstanceVariable(sup, "_numberPad");
                sup = class_getSuperclass(sup);
            }
        }
        if (padIvar) {
            pad = object_getIvar(passcodeView, padIvar);
        }

        NSArray *btns = nil;
        if (pad) {
            if ([pad respondsToSelector:@selector(buttons)]) {
                btns = ((id (*)(id, SEL))objc_msgSend)(pad, @selector(buttons));
            } else {
                Ivar btnsIvar = class_getInstanceVariable([pad class], "_buttons");
                if (btnsIvar) {
                    btns = object_getIvar(pad, btnsIvar);
                }
            }
        }

        if (pad && [btns isKindOfClass:[NSArray class]]) {
            NSInteger target = [digit integerValue];
            for (id btn in btns) {
                if (!btn || ![btn respondsToSelector:@selector(character)]) continue;
                NSInteger tag = ((NSInteger (*)(id, SEL))objc_msgSend)(btn, @selector(character));
                if (tag == target) {
                    ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyDownSel, pad, btn);
                    SEL keyUpSel = @selector(passcodeLockNumberPad:keyUp:);
                    if ([passcodeView respondsToSelector:keyUpSel]) {
                        ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyUpSel, pad, btn);
                    }
                    return;
                }
            }
        }
    }

    SEL hitSel = NSSelectorFromString(@"_numberPadButtonHit:");
    if ([passcodeView respondsToSelector:hitSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(passcodeView, hitSel, digit);
        return;
    }

    SEL entrySel = NSSelectorFromString(@"_entryField");
    if ([passcodeView respondsToSelector:entrySel]) {
        id field = ((id (*)(id, SEL))objc_msgSend)(passcodeView, entrySel);
        if (field && [field respondsToSelector:@selector(appendString:)]) {
            ((void (*)(id, SEL, id))objc_msgSend)(field, @selector(appendString:), digit);
            return;
        }
    }
}

static void RLFeedDigitIOS6(UIView *lockView, NSString *digit) {
    if (!lockView || digit.length == 0) return;
    if ([lockView respondsToSelector:@selector(phonePad:appendString:)]) {
        ((void (*)(id, SEL, id, id))objc_msgSend)(lockView, @selector(phonePad:appendString:), nil, digit);
    }
}

@implementation RLKeypadBridge
- (void)rotaryDialView:(RotaryDialView *)dialView didSelectDigit:(NSString *)digit {
    UIView *pv = self.passcodeView;
    if (!pv || digit.length == 0) return;
    @try {
        if (self.isLegacyIOS6) {
            RLFeedDigitIOS6(pv, digit);
        } else {
            RLFeedDigitIOS7To10(pv, digit);
        }
    } @catch (NSException *ex) {
        // Guard against unexpected private selector mismatches across iOS versions.
    }
}
@end

static void RLLayoutDialOnPasscodeView(UIView *pv, BOOL isLegacyIOS6) {
    if (!pv) return;
    CGFloat w = pv.bounds.size.width;
    CGFloat h = pv.bounds.size.height;
    if (w < 120.0 || h < 180.0) return;

    @try {
        RLHideStandardKeypadButtonsInView(pv);

        RotaryDialView *dial = objc_getAssociatedObject(pv, &kRLDialViewKey);
        if (!dial) {
            dial = [[RotaryDialView alloc] initWithFrame:pv.bounds];
            RLKeypadBridge *bridge = [[RLKeypadBridge alloc] init];
            bridge.passcodeView = pv;
            bridge.isLegacyIOS6 = isLegacyIOS6;
            dial.delegate = bridge;
            objc_setAssociatedObject(pv, &kRLDialViewKey, dial, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(pv, &kRLBridgeKey, bridge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [pv addSubview:dial];
        }

        // Responsive margins for iPhone 3.5"/4"/4.7"/5.5" and iPad / iPad mini (portrait & landscape)
        CGFloat topMargin;
        CGFloat bottomMargin;
        if (h < 420.0) {
            // Compact landscape phone
            topMargin = 58.0;
            bottomMargin = 38.0;
        } else if (h >= 740.0) {
            // iPad portrait or tall display
            topMargin = 152.0;
            bottomMargin = 96.0;
        } else if (h >= 650.0) {
            // iPhone 4.7"/5.5" portrait or iPad landscape
            topMargin = 138.0;
            bottomMargin = 88.0;
        } else {
            // iPhone 3.5"/4" portrait
            topMargin = 104.0;
            bottomMargin = 60.0;
        }

        CGFloat availH = MAX(140.0, h - topMargin - bottomMargin);
        dial.frame = CGRectMake(0.0, topMargin, w, availH);
        [pv bringSubviewToFront:dial];
        [dial setNeedsLayout];
    } @catch (NSException *ex) {
        // Never allow layout exceptions to crash SpringBoard into Safe Mode.
    }
}

static void RLScheduleDeferredLayout(UIView *pv, BOOL isLegacyIOS6) {
    if (!pv) return;
    NSNumber *pending = objc_getAssociatedObject(pv, &kRLSetupScheduledKey);
    if ([pending boolValue]) {
        return;
    }
    objc_setAssociatedObject(pv, &kRLSetupScheduledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakPV = pv;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *strongPV = weakPV;
        if (!strongPV) return;
        objc_setAssociatedObject(strongPV, &kRLSetupScheduledKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        RLLayoutDialOnPasscodeView(strongPV, isLegacyIOS6);
    });
}

%group IOS6Hooks

%hook SBDeviceLockViewWithKeypad
- (void)layoutSubviews {
    %orig;
    RLScheduleDeferredLayout(self, YES);
}
%end

%end

%group IOS7To10Hooks

%hook SBUIPasscodeLockViewSimpleFixedDigitKeypad
- (void)layoutSubviews {
    %orig;
    RLScheduleDeferredLayout(self, NO);
}
%end

%end

%group IOS7To10LockScreenHooks

%hook SBLockScreenViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIView *root = self.view;
    if (!root) return;
    for (UIView *sub in root.subviews) {
        if (!sub) continue;
        NSString *cls = NSStringFromClass([sub class]) ?: @"";
        if ([cls rangeOfString:@"SBUIPasscodeLockViewSimpleFixedDigitKeypad"].location != NSNotFound) {
            RLScheduleDeferredLayout(sub, NO);
        }
    }
}
%end

%end

%ctor {
    @autoreleasepool {
        NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
        if (![bid isEqualToString:@"com.apple.springboard"]) {
            return;
        }
        Class ios6Cls = objc_getClass("SBDeviceLockViewWithKeypad");
        if (ios6Cls && [ios6Cls instancesRespondToSelector:@selector(layoutSubviews)]) {
            %init(IOS6Hooks);
        }
        Class ios7Cls = objc_getClass("SBUIPasscodeLockViewSimpleFixedDigitKeypad");
        if (ios7Cls && [ios7Cls instancesRespondToSelector:@selector(layoutSubviews)]) {
            %init(IOS7To10Hooks);
        }
        Class lsCls = objc_getClass("SBLockScreenViewController");
        if (lsCls && [lsCls instancesRespondToSelector:@selector(viewDidLayoutSubviews)]) {
            %init(IOS7To10LockScreenHooks);
        }
    }
}
