#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "RotaryDialView.h"

@interface SBDeviceLockViewWithKeypad : UIView
- (void)phonePad:(id)phonePad appendString:(NSString *)string;
@end

@interface SBUIPasscodeLockViewWithKeypad : UIView
@end

@interface SBLockScreenViewController : UIViewController
@end

@interface RLKeypadBridge : NSObject <RotaryDialViewDelegate>
@property (nonatomic, weak) UIView *passcodeView;
@property (nonatomic, assign) BOOL isLegacyIOS6;
- (void)handleCancelOrDeleteTap:(UIButton *)sender;
- (void)handleToggleModeTap:(UIButton *)sender;
@end

static char kRLDialViewKey;
static char kRLBridgeKey;
static char kRLSetupScheduledKey;
static char kRLCancelButtonKey;
static char kRLToggleButtonKey;
static char kRLUseStandardKeypadKey;

static Ivar RLFindIvar(Class cls, const char *name) {
    Class cur = cls;
    while (cur) {
        Ivar ivar = class_getInstanceVariable(cur, name);
        if (ivar) return ivar;
        cur = class_getSuperclass(cur);
    }
    return NULL;
}

static id RLGetIvarObject(id obj, const char *name) {
    if (!obj || !name) return nil;
    Ivar ivar = RLFindIvar([obj class], name);
    if (!ivar) return nil;
    return object_getIvar(obj, ivar);
}

static BOOL RLIsNumberPadView(UIView *v) {
    if (!v) return NO;
    NSString *cls = NSStringFromClass([v class]) ?: @"";
    if ([cls rangeOfString:@"Button"].location != NSNotFound) {
        return NO;
    }
    if ([cls rangeOfString:@"TPNumberPad"].location != NSNotFound ||
        [cls rangeOfString:@"SBUIPasscodeLockNumberPad"].location != NSNotFound ||
        [cls rangeOfString:@"NumberPad"].location != NSNotFound ||
        [cls rangeOfString:@"TPPhonePad"].location != NSNotFound ||
        [cls rangeOfString:@"PhonePad"].location != NSNotFound) {
        return YES;
    }
    return NO;
}

static BOOL RLIsBackdropOrBlurView(UIView *v) {
    if (!v) return NO;
    NSString *cls = NSStringFromClass([v class]) ?: @"";
    return ([cls rangeOfString:@"_UIBackdropView"].location != NSNotFound ||
            [cls rangeOfString:@"UIVisualEffectView"].location != NSNotFound ||
            [cls rangeOfString:@"SBWallpaperEffectView"].location != NSNotFound ||
            [cls rangeOfString:@"BlurView"].location != NSNotFound);
}

static BOOL RLIsProtectedControl(UIView *v, UIView *pv) {
    if (!v || !pv) return NO;
    id entry = RLGetIvarObject(pv, "_entryField");
    id status = RLGetIvarObject(pv, "_statusTitleView");
    id cancel = RLGetIvarObject(pv, "_cancelButton");
    id emerg = RLGetIvarObject(pv, "_emergencyCallButton");
    id customCancel = objc_getAssociatedObject(pv, &kRLCancelButtonKey);
    id toggleBtn = objc_getAssociatedObject(pv, &kRLToggleButtonKey);
    id dial = objc_getAssociatedObject(pv, &kRLDialViewKey);
    return (v == entry || v == status || v == cancel || v == emerg || v == customCancel || v == toggleBtn || v == dial);
}

static UIView *RLFindNumberPadInHierarchy(UIView *root) {
    if (!root) return nil;
    id pad = RLGetIvarObject(root, "_numberPad");
    if ([pad isKindOfClass:[UIView class]]) {
        return (UIView *)pad;
    }
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub || [sub isKindOfClass:[RotaryDialView class]]) continue;
        if (RLIsNumberPadView(sub)) {
            return sub;
        }
        UIView *nested = RLFindNumberPadInHierarchy(sub);
        if (nested) return nested;
    }
    return nil;
}

static void RLClearBackdropViews(UIView *root, UIView *pv) {
    if (!root || !pv) return;
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub || RLIsProtectedControl(sub, pv)) continue;
        if (RLIsBackdropOrBlurView(sub)) {
            sub.hidden = YES;
            sub.alpha = 0.0;
            continue;
        }
        if (sub.subviews.count > 0 && !RLIsNumberPadView(sub)) {
            RLClearBackdropViews(sub, pv);
        }
    }
}

static void RLSetStandardKeypadHidden(UIView *root, UIView *pv, BOOL hidden) {
    if (!root || !pv) return;
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub || RLIsProtectedControl(sub, pv)) continue;
        NSString *cls = NSStringFromClass([sub class]) ?: @"";
        if ([cls rangeOfString:@"TPNumberPad"].location != NSNotFound ||
            [cls rangeOfString:@"SBPasscodeNumberPadButton"].location != NSNotFound ||
            [cls rangeOfString:@"TPRevealingRingView"].location != NSNotFound ||
            [cls rangeOfString:@"TPPhonePad"].location != NSNotFound ||
            [cls rangeOfString:@"SBUIPasscodeLockNumberPad"].location != NSNotFound) {
            sub.hidden = hidden;
            sub.alpha = hidden ? 0.0 : 1.0;
            sub.userInteractionEnabled = !hidden;
            continue;
        }
        if ([sub isKindOfClass:[UIButton class]]) {
            NSString *title = [(UIButton *)sub titleForState:UIControlStateNormal] ?: @"";
            if (title.length == 1 && [title rangeOfCharacterFromSet:[NSCharacterSet decimalDigitCharacterSet]].location != NSNotFound) {
                sub.hidden = hidden;
                sub.alpha = hidden ? 0.0 : 1.0;
                sub.userInteractionEnabled = !hidden;
            }
            continue;
        }
        if (sub.subviews.count > 0) {
            RLSetStandardKeypadHidden(sub, pv, hidden);
        }
    }
}

// Map TelephonyUI TPNumberPadCharacter enum to exact digit string.
// IMPORTANT: TPNumberPadCharacter is 0-indexed for 1..9 and 10 for 0!
// (0->"1", 1->"2", 2->"3", 3->"4", 4->"5", 5->"6", 6->"7", 7->"8", 8->"9", 10->"0")
static NSString *RLDigitStringFromTPCharacter(NSInteger ch) {
    switch (ch) {
        case 0:  return @"1";
        case 1:  return @"2";
        case 2:  return @"3";
        case 3:  return @"4";
        case 4:  return @"5";
        case 5:  return @"6";
        case 6:  return @"7";
        case 7:  return @"8";
        case 8:  return @"9";
        case 10: return @"0";
        default: return nil;
    }
}

static BOOL RLButtonMatchesDigit(id btn, NSString *digit) {
    if (!btn || digit.length == 0) return NO;

    // 1. Most reliable on iOS 7-10: stringCharacter returns @"1".."9", @"0" directly.
    SEL strCharSel = NSSelectorFromString(@"stringCharacter");
    if ([btn respondsToSelector:strCharSel]) {
        id sc = ((id (*)(id, SEL))objc_msgSend)(btn, strCharSel);
        if ([sc isKindOfClass:[NSString class]] && [(NSString *)sc isEqualToString:digit]) {
            return YES;
        }
    }

    // 2. Map TPNumberPadCharacter enum properly (0="1", 1="2", ..., 8="9", 10="0").
    SEL charSel = @selector(character);
    if ([btn respondsToSelector:charSel]) {
        NSInteger ch = (NSInteger)((unsigned int (*)(id, SEL))objc_msgSend)(btn, charSel);
        NSString *mapped = RLDigitStringFromTPCharacter(ch);
        if (mapped && [mapped isEqualToString:digit]) {
            return YES;
        }
    }

    // 3. Fallback: UIButton normal title.
    if ([btn isKindOfClass:[UIButton class]]) {
        NSString *t = [(UIButton *)btn titleForState:UIControlStateNormal];
        if (t && [t isEqualToString:digit]) {
            return YES;
        }
    }

    return NO;
}

static void RLFeedDigitIOS7To10(UIView *passcodeView, NSString *digit) {
    if (!passcodeView || digit.length == 0) return;

    UIView *pad = RLFindNumberPadInHierarchy(passcodeView);
    NSArray *btns = nil;
    if (pad) {
        if ([pad respondsToSelector:@selector(buttons)]) {
            id obj = ((id (*)(id, SEL))objc_msgSend)(pad, @selector(buttons));
            if ([obj isKindOfClass:[NSArray class]]) btns = (NSArray *)obj;
        }
        if (!btns) {
            id obj = RLGetIvarObject(pad, "_buttons");
            if ([obj isKindOfClass:[NSArray class]]) btns = (NSArray *)obj;
        }
    }

    SEL keyDownSel = @selector(passcodeLockNumberPad:keyDown:);
    if (pad && btns && [passcodeView respondsToSelector:keyDownSel]) {
        for (id btn in btns) {
            if (RLButtonMatchesDigit(btn, digit)) {
                ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyDownSel, pad, btn);
                SEL keyUpSel = @selector(passcodeLockNumberPad:keyUp:);
                if ([passcodeView respondsToSelector:keyUpSel]) {
                    ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyUpSel, pad, btn);
                }
                return;
            }
        }
    }

    // Only use fallbacks if keyDown: wasn't sent (prevents double-entry).
    SEL hitSel = NSSelectorFromString(@"_numberPadButtonHit:");
    if ([passcodeView respondsToSelector:hitSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(passcodeView, hitSel, digit);
        return;
    }

    id field = RLGetIvarObject(passcodeView, "_entryField");
    if (field && [field respondsToSelector:@selector(appendString:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(field, @selector(appendString:), digit);
    }
}

static void RLHandleCancelOrDeleteIOS7To10(UIView *passcodeView) {
    if (!passcodeView) return;
    UIView *pad = RLFindNumberPadInHierarchy(passcodeView);
    id entry = RLGetIvarObject(passcodeView, "_entryField");

    BOOL hasDigits = NO;
    if (entry && [entry respondsToSelector:@selector(stringValue)]) {
        id sv = ((id (*)(id, SEL))objc_msgSend)(entry, @selector(stringValue));
        if ([sv isKindOfClass:[NSString class]] && [(NSString *)sv length] > 0) {
            hasDigits = YES;
        }
    }

    if (hasDigits) {
        SEL backSel = NSSelectorFromString(@"passcodeLockNumberPadBackspaceButtonHit:");
        if ([passcodeView respondsToSelector:backSel]) {
            ((void (*)(id, SEL, id))objc_msgSend)(passcodeView, backSel, pad);
            return;
        }
        if (entry && [entry respondsToSelector:@selector(deleteLastCharacter)]) {
            ((void (*)(id, SEL))objc_msgSend)(entry, @selector(deleteLastCharacter));
            return;
        }
    }

    SEL cancelSel = NSSelectorFromString(@"passcodeLockNumberPadCancelButtonHit:");
    if ([passcodeView respondsToSelector:cancelSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(passcodeView, cancelSel, pad);
        return;
    }
    if (entry && [entry respondsToSelector:@selector(reset)]) {
        ((void (*)(id, SEL))objc_msgSend)(entry, @selector(reset));
    }
}

static void RLFeedDigitIOS6(UIView *lockView, NSString *digit) {
    if (!lockView || digit.length == 0) return;
    if ([lockView respondsToSelector:@selector(phonePad:appendString:)]) {
        ((void (*)(id, SEL, id, id))objc_msgSend)(lockView, @selector(phonePad:appendString:), nil, digit);
    }
}

static void RLApplyKeypadMode(UIView *pv, BOOL animated) {
    if (!pv) return;
    BOOL useStandard = [objc_getAssociatedObject(pv, &kRLUseStandardKeypadKey) boolValue];
    RotaryDialView *dial = objc_getAssociatedObject(pv, &kRLDialViewKey);
    UIButton *cancelBtn = objc_getAssociatedObject(pv, &kRLCancelButtonKey);
    UIButton *toggleBtn = objc_getAssociatedObject(pv, &kRLToggleButtonKey);
    UIView *numberPad = RLFindNumberPadInHierarchy(pv);

    void (^applyBlock)(void) = ^{
        if (useStandard) {
            if (numberPad && numberPad != pv) {
                numberPad.hidden = NO;
                numberPad.alpha = 1.0;
                numberPad.userInteractionEnabled = YES;
            }
            RLSetStandardKeypadHidden(pv, pv, NO);
            if (dial) {
                dial.alpha = 0.0;
                dial.userInteractionEnabled = NO;
            }
            if (cancelBtn) {
                cancelBtn.alpha = 0.0;
                cancelBtn.userInteractionEnabled = NO;
            }
            if (toggleBtn) {
                [toggleBtn setTitle:@"Диск" forState:UIControlStateNormal];
            }
        } else {
            if (numberPad && numberPad != pv) {
                numberPad.hidden = YES;
                numberPad.alpha = 0.0;
                numberPad.userInteractionEnabled = NO;
            }
            RLSetStandardKeypadHidden(pv, pv, YES);
            if (dial) {
                dial.hidden = NO;
                dial.alpha = 1.0;
                dial.userInteractionEnabled = YES;
                [pv bringSubviewToFront:dial];
            }
            if (cancelBtn) {
                cancelBtn.hidden = NO;
                cancelBtn.alpha = 1.0;
                cancelBtn.userInteractionEnabled = YES;
                [pv bringSubviewToFront:cancelBtn];
            }
            if (toggleBtn) {
                [toggleBtn setTitle:@"Клавиатура" forState:UIControlStateNormal];
            }
        }

        if (toggleBtn) {
            toggleBtn.hidden = NO;
            toggleBtn.alpha = 1.0;
            toggleBtn.userInteractionEnabled = YES;
            [pv bringSubviewToFront:toggleBtn];
        }
        UIView *entryField = RLGetIvarObject(pv, "_entryField");
        if ([entryField isKindOfClass:[UIView class]]) {
            entryField.hidden = NO;
            entryField.alpha = 1.0;
            [pv bringSubviewToFront:entryField];
        }
        UIView *statusView = RLGetIvarObject(pv, "_statusTitleView");
        if ([statusView isKindOfClass:[UIView class]]) {
            statusView.hidden = NO;
            statusView.alpha = 1.0;
            [pv bringSubviewToFront:statusView];
        }
        UIView *sysCancel = RLGetIvarObject(pv, "_cancelButton");
        if ([sysCancel isKindOfClass:[UIView class]] && sysCancel.superview == pv) {
            sysCancel.hidden = NO;
            sysCancel.alpha = 1.0;
            [pv bringSubviewToFront:sysCancel];
        }
        UIView *sysEmerg = RLGetIvarObject(pv, "_emergencyCallButton");
        if ([sysEmerg isKindOfClass:[UIView class]] && sysEmerg.superview == pv) {
            sysEmerg.hidden = NO;
            sysEmerg.alpha = 1.0;
            [pv bringSubviewToFront:sysEmerg];
        }
    };

    if (animated) {
        [UIView animateWithDuration:0.22
                         animations:applyBlock
                         completion:^(BOOL finished) {
                             if (useStandard && dial) {
                                 dial.hidden = YES;
                             }
                             if (useStandard && cancelBtn) {
                                 cancelBtn.hidden = YES;
                             }
                         }];
    } else {
        applyBlock();
        if (useStandard && dial) {
            dial.hidden = YES;
        }
        if (useStandard && cancelBtn) {
            cancelBtn.hidden = YES;
        }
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

- (void)handleCancelOrDeleteTap:(UIButton *)sender {
    UIView *pv = self.passcodeView;
    if (!pv) return;
    if (!self.isLegacyIOS6) {
        RLHandleCancelOrDeleteIOS7To10(pv);
    }
}

- (void)handleToggleModeTap:(UIButton *)sender {
    UIView *pv = self.passcodeView;
    if (!pv) return;
    BOOL useStandard = ![objc_getAssociatedObject(pv, &kRLUseStandardKeypadKey) boolValue];
    objc_setAssociatedObject(pv, &kRLUseStandardKeypadKey, @(useStandard), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    RLApplyKeypadMode(pv, YES);
}
@end

static void RLLayoutDialOnPasscodeView(UIView *pv, BOOL isLegacyIOS6) {
    if (!pv) return;
    CGFloat w = pv.bounds.size.width;
    CGFloat h = pv.bounds.size.height;
    if (w < 120.0 || h < 180.0) return;

    pv.backgroundColor = [UIColor clearColor];
    pv.opaque = NO;
    UIView *bgView = RLGetIvarObject(pv, "_backgroundView");
    if ([bgView isKindOfClass:[UIView class]]) {
        bgView.hidden = YES;
        bgView.alpha = 0.0;
    }
    UIView *blurView = RLGetIvarObject(pv, "_blurView");
    if ([blurView isKindOfClass:[UIView class]]) {
        blurView.hidden = YES;
        blurView.alpha = 0.0;
    }
    RLClearBackdropViews(pv, pv);

    RotaryDialView *dial = objc_getAssociatedObject(pv, &kRLDialViewKey);
    RLKeypadBridge *bridge = objc_getAssociatedObject(pv, &kRLBridgeKey);
    if (!dial) {
        dial = [[RotaryDialView alloc] initWithFrame:pv.bounds];
        bridge = [[RLKeypadBridge alloc] init];
        bridge.passcodeView = pv;
        bridge.isLegacyIOS6 = isLegacyIOS6;
        dial.delegate = bridge;
        objc_setAssociatedObject(pv, &kRLDialViewKey, dial, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(pv, &kRLBridgeKey, bridge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [pv addSubview:dial];
    }

    // Bottom-right fallback Cancel/Delete pill button (iOS 7-8 keeps Cancel inside _numberPad).
    UIButton *cancelBtn = objc_getAssociatedObject(pv, &kRLCancelButtonKey);
    if (!cancelBtn && !isLegacyIOS6) {
        cancelBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [cancelBtn setTitle:@"Cancel / ⌫" forState:UIControlStateNormal];
        [cancelBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [cancelBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.55] forState:UIControlStateHighlighted];
        cancelBtn.titleLabel.font = [UIFont systemFontOfSize:16.0];
        cancelBtn.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
        cancelBtn.layer.cornerRadius = 19.0;
        cancelBtn.layer.borderWidth = 1.0;
        cancelBtn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
        [cancelBtn addTarget:bridge action:@selector(handleCancelOrDeleteTap:) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(pv, &kRLCancelButtonKey, cancelBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [pv addSubview:cancelBtn];
    }

    // Bottom-left toggle pill button: "Клавиатура" <-> "Диск".
    UIButton *toggleBtn = objc_getAssociatedObject(pv, &kRLToggleButtonKey);
    if (!toggleBtn) {
        toggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [toggleBtn setTitle:@"Клавиатура" forState:UIControlStateNormal];
        [toggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [toggleBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.55] forState:UIControlStateHighlighted];
        toggleBtn.titleLabel.font = [UIFont systemFontOfSize:16.0];
        toggleBtn.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
        toggleBtn.layer.cornerRadius = 19.0;
        toggleBtn.layer.borderWidth = 1.0;
        toggleBtn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
        [toggleBtn addTarget:bridge action:@selector(handleToggleModeTap:) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(pv, &kRLToggleButtonKey, toggleBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [pv addSubview:toggleBtn];
    }

    // Compute available vertical band between _entryField (dots) and bottom buttons.
    CGFloat topLimit = (h < 420.0) ? 58.0 : ((h >= 740.0) ? 148.0 : ((h >= 650.0) ? 132.0 : 96.0));
    CGFloat bottomReserve = (h < 420.0) ? 54.0 : 72.0;
    CGFloat bottomLimit = h - bottomReserve;

    UIView *entryField = RLGetIvarObject(pv, "_entryField");
    if ([entryField isKindOfClass:[UIView class]] && entryField.superview && entryField.bounds.size.height > 0.0) {
        CGRect ef = [pv convertRect:entryField.bounds fromView:entryField];
        if (CGRectGetMaxY(ef) > 0.0 && CGRectGetMaxY(ef) < h * 0.55) {
            topLimit = CGRectGetMaxY(ef) + 16.0;
        }
    }

    UIView *sysCancel = RLGetIvarObject(pv, "_cancelButton");
    UIView *sysEmerg = RLGetIvarObject(pv, "_emergencyCallButton");
    if ([sysCancel isKindOfClass:[UIView class]] && sysCancel.superview == pv && !sysCancel.hidden && sysCancel.bounds.size.height > 0.0) {
        CGRect cf = [pv convertRect:sysCancel.bounds fromView:sysCancel];
        if (CGRectGetMinY(cf) > h * 0.60) {
            bottomLimit = MIN(bottomLimit, CGRectGetMinY(cf) - 16.0);
        }
    }
    if ([sysEmerg isKindOfClass:[UIView class]] && sysEmerg.superview == pv && !sysEmerg.hidden && sysEmerg.bounds.size.height > 0.0) {
        CGRect em = [pv convertRect:sysEmerg.bounds fromView:sysEmerg];
        if (CGRectGetMinY(em) > h * 0.60) {
            bottomLimit = MIN(bottomLimit, CGRectGetMinY(em) - 16.0);
        }
    }

    CGFloat availH = MAX(140.0, bottomLimit - topLimit);
    CGFloat dialSide = MIN(w * 0.90, availH * 0.94);
    CGFloat dialX = floor((w - dialSide) * 0.5);
    CGFloat dialY = floor(topLimit + (availH - dialSide) * 0.5);

    dial.frame = CGRectMake(dialX, dialY, dialSide, dialSide);
    [dial setNeedsLayout];

    CGFloat btnW = MIN(132.0, floor((w - 56.0) * 0.5));
    CGFloat btnH = 38.0;
    CGFloat btnY = MIN(h - btnH - 18.0, CGRectGetMaxY(dial.frame) + 14.0);
    toggleBtn.frame = CGRectMake(20.0, btnY, btnW, btnH);
    if (cancelBtn) {
        cancelBtn.frame = CGRectMake(w - btnW - 20.0, btnY, btnW, btnH);
    }

    RLApplyKeypadMode(pv, NO);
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

static void RLScanForKeypadViews(UIView *root, Class keypadCls) {
    if (!root || !keypadCls) return;
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub || [sub isKindOfClass:[RotaryDialView class]]) continue;
        if ([sub isKindOfClass:keypadCls]) {
            RLScheduleDeferredLayout(sub, NO);
            continue;
        }
        if (sub.subviews.count > 0) {
            RLScanForKeypadViews(sub, keypadCls);
        }
    }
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

%hook SBUIPasscodeLockViewWithKeypad
- (void)layoutSubviews {
    %orig;
    RLScheduleDeferredLayout(self, NO);
}
- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        RLScheduleDeferredLayout(self, NO);
    }
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if ([gestureRecognizer isKindOfClass:[UIPanGestureRecognizer class]]) {
        RotaryDialView *dial = objc_getAssociatedObject(self, &kRLDialViewKey);
        if (dial && !dial.hidden && dial.userInteractionEnabled) {
            CGPoint pt = [gestureRecognizer locationInView:self];
            if (CGRectContainsPoint(dial.frame, pt)) {
                return NO;
            }
        }
    }
    return %orig;
}
%end

%end

%group IOS7To10LockScreenHooks

%hook SBLockScreenViewController
- (void)viewDidLayoutSubviews {
    %orig;
    Class keypadCls = objc_getClass("SBUIPasscodeLockViewWithKeypad");
    if (keypadCls && self.view) {
        RLScanForKeypadViews(self.view, keypadCls);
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
        Class ios7Cls = objc_getClass("SBUIPasscodeLockViewWithKeypad");
        if (ios7Cls && [ios7Cls instancesRespondToSelector:@selector(layoutSubviews)]) {
            %init(IOS7To10Hooks);
        }
        Class lsCls = objc_getClass("SBLockScreenViewController");
        if (lsCls && [lsCls instancesRespondToSelector:@selector(viewDidLayoutSubviews)]) {
            %init(IOS7To10LockScreenHooks);
        }
    }
}
