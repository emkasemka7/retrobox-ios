#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "RotaryDialView.h"

@interface SBDeviceLockViewWithKeypad : UIView
- (void)phonePad:(id)phonePad appendString:(NSString *)string;
@end

@interface SBUIPasscodeLockViewBase : UIView
@end

@interface SBUIPasscodeLockViewSimpleFixedDigitKeypad : SBUIPasscodeLockViewBase
@end

@interface RLKeypadBridge : NSObject <RotaryDialViewDelegate>
@property (nonatomic, weak) UIView *passcodeView;
@property (nonatomic, assign) BOOL isLegacyIOS6;
@end

static char kRLDialViewKey;
static char kRLBridgeKey;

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
    for (UIView *sub in root.subviews) {
        if ([sub isKindOfClass:[RotaryDialView class]]) continue;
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
        if (padIvar) {
            pad = object_getIvar(passcodeView, padIvar);
        }
        if (pad && [pad respondsToSelector:@selector(buttons)]) {
            NSArray *btns = [pad performSelector:@selector(buttons)];
            for (id btn in btns) {
                NSInteger tag = [btn respondsToSelector:@selector(character)]
                    ? ((NSInteger (*)(id, SEL))objc_msgSend)(btn, @selector(character))
                    : -1;
                if (tag == [digit integerValue]) {
                    ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyDownSel, pad, btn);
                    if ([passcodeView respondsToSelector:@selector(passcodeLockNumberPad:keyUp:)]) {
                        ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, @selector(passcodeLockNumberPad:keyUp:), pad, btn);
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

    if ([passcodeView respondsToSelector:@selector(_entryField)]) {
        id field = [passcodeView performSelector:@selector(_entryField)];
        if (field && [field respondsToSelector:@selector(appendString:)]) {
            [field performSelector:@selector(appendString:) withObject:digit];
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
    if (self.isLegacyIOS6) {
        RLFeedDigitIOS6(pv, digit);
    } else {
        RLFeedDigitIOS7To10(pv, digit);
    }
}
@end

static void RLLayoutDialOnPasscodeView(UIView *pv, BOOL isLegacyIOS6) {
    if (!pv) return;
    CGFloat w = pv.bounds.size.width;
    CGFloat h = pv.bounds.size.height;
    if (w < 120.0 || h < 180.0) return;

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

    CGFloat topMargin = (h >= 650.0) ? 140.0 : 108.0;
    CGFloat bottomMargin = (h >= 650.0) ? 90.0 : 62.0;
    CGFloat availH = MAX(140.0, h - topMargin - bottomMargin);
    dial.frame = CGRectMake(0.0, topMargin, w, availH);
    [pv bringSubviewToFront:dial];
    [dial setNeedsLayout];
}

%group IOS6Hooks

%hook SBDeviceLockViewWithKeypad
- (void)layoutSubviews {
    %orig;
    RLLayoutDialOnPasscodeView(self, YES);
}
%end

%end

%group IOS7To10Hooks

%hook SBUIPasscodeLockViewSimpleFixedDigitKeypad
- (void)layoutSubviews {
    %orig;
    RLLayoutDialOnPasscodeView(self, NO);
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
    }
}
