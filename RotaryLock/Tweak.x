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
@end

static char kRLDialViewKey;
static char kRLBridgeKey;
static char kRLSetupScheduledKey;

static Ivar RLFindIvar(Class cls, const char *name) {
    Class cur = cls;
    while (cur) {
        Ivar ivar = class_getInstanceVariable(cur, name);
        if (ivar) return ivar;
        cur = class_getSuperclass(cur);
    }
    return NULL;
}

static UIView *RLGetViewIvar(UIView *owner, const char *name) {
    if (!owner || !name) return nil;
    Ivar ivar = RLFindIvar([owner class], name);
    if (!ivar) return nil;
    id obj = object_getIvar(owner, ivar);
    if ([obj isKindOfClass:[UIView class]]) {
        return (UIView *)obj;
    }
    return nil;
}

static BOOL RLIsProtectedPasscodeSubview(UIView *v,
                                         UIView *entryField,
                                         UIView *statusTitleView,
                                         UIView *cancelButton,
                                         UIView *emergencyButton) {
    if (!v) return YES;
    if ([v isKindOfClass:[RotaryDialView class]]) return YES;
    if ([v isKindOfClass:[UILabel class]]) return YES;
    if (v == entryField || v == statusTitleView || v == cancelButton || v == emergencyButton) return YES;
    return NO;
}

static void RLHideBackdropViewsInHierarchy(UIView *root,
                                           UIView *entryField,
                                           UIView *statusTitleView,
                                           UIView *cancelButton,
                                           UIView *emergencyButton) {
    if (!root) return;
    NSArray *subs = [root.subviews copy];
    for (UIView *sub in subs) {
        if (!sub) continue;
        if (RLIsProtectedPasscodeSubview(sub, entryField, statusTitleView, cancelButton, emergencyButton)) {
            continue;
        }
        NSString *cls = NSStringFromClass([sub class]) ?: @"";
        if ([cls rangeOfString:@"_UIBackdropView"].location != NSNotFound ||
            [cls rangeOfString:@"UIVisualEffectView"].location != NSNotFound ||
            [cls rangeOfString:@"SBWallpaperEffectView"].location != NSNotFound ||
            [cls rangeOfString:@"BlurView"].location != NSNotFound) {
            sub.hidden = YES;
            sub.alpha = 0.0;
            continue;
        }
        if (sub.subviews.count > 0) {
            RLHideBackdropViewsInHierarchy(sub, entryField, statusTitleView, cancelButton, emergencyButton);
        }
    }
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

static UIView *RLFindNumberPadInHierarchy(UIView *root) {
    if (!root) return nil;
    UIView *pad = RLGetViewIvar(root, "_numberPad");
    if (pad) return pad;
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
            sub.hidden = YES;
            sub.alpha = 0.0;
            sub.userInteractionEnabled = NO;
            continue;
        }
        if ([sub isKindOfClass:[UIButton class]]) {
            NSString *title = [(UIButton *)sub titleForState:UIControlStateNormal] ?: @"";
            if (title.length == 1 && [title rangeOfCharacterFromSet:[NSCharacterSet decimalDigitCharacterSet]].location != NSNotFound) {
                sub.hidden = YES;
                sub.alpha = 0.0;
                sub.userInteractionEnabled = NO;
            }
            continue;
        }
        if (sub.subviews.count > 0) {
            RLHideStandardKeypadButtonsInView(sub);
        }
    }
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
            Ivar btnsIvar = RLFindIvar([pad class], "_buttons");
            if (btnsIvar) {
                id obj = object_getIvar(pad, btnsIvar);
                if ([obj isKindOfClass:[NSArray class]]) btns = (NSArray *)obj;
            }
        }
    }

    SEL keyDownSel = @selector(passcodeLockNumberPad:keyDown:);
    if (pad && btns && [passcodeView respondsToSelector:keyDownSel]) {
        NSInteger target = [digit integerValue];
        for (id btn in btns) {
            if (!btn) continue;
            BOOL matched = NO;
            if ([btn respondsToSelector:@selector(character)]) {
                NSInteger tag = ((NSInteger (*)(id, SEL))objc_msgSend)(btn, @selector(character));
                if (tag == target) matched = YES;
            }
            if (!matched && [btn isKindOfClass:[UIButton class]]) {
                NSString *t = [(UIButton *)btn titleForState:UIControlStateNormal];
                if (t && [t isEqualToString:digit]) matched = YES;
            }
            if (matched) {
                ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyDownSel, pad, btn);
                SEL keyUpSel = @selector(passcodeLockNumberPad:keyUp:);
                if ([passcodeView respondsToSelector:keyUpSel]) {
                    ((void (*)(id, SEL, id, id))objc_msgSend)(passcodeView, keyUpSel, pad, btn);
                }
                return;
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

    pv.backgroundColor = [UIColor clearColor];
    pv.opaque = NO;

    UIView *bgView = RLGetViewIvar(pv, "_backgroundView");
    if (bgView) {
        bgView.hidden = YES;
        bgView.alpha = 0.0;
    }
    UIView *blurView = RLGetViewIvar(pv, "_blurView");
    if (blurView) {
        blurView.hidden = YES;
        blurView.alpha = 0.0;
    }

    UIView *entryField = RLGetViewIvar(pv, "_entryField");
    UIView *statusTitleView = RLGetViewIvar(pv, "_statusTitleView");
    UIView *cancelButton = RLGetViewIvar(pv, "_cancelButton");
    UIView *emergencyButton = RLGetViewIvar(pv, "_emergencyCallButton");

    RLHideBackdropViewsInHierarchy(pv, entryField, statusTitleView, cancelButton, emergencyButton);

    UIView *numberPad = RLFindNumberPadInHierarchy(pv);
    if (numberPad && numberPad != pv) {
        numberPad.hidden = YES;
        numberPad.alpha = 0.0;
        numberPad.userInteractionEnabled = NO;
    }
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

    // Size the rotary dial to fill available vertical space between _entryField (+16pt)
    // and bottom Cancel/Emergency buttons (-16pt), falling back to safe ratios if not found.
    BOOL hasTop = NO;
    CGFloat topY = 0.0;
    if (entryField && entryField.superview && !entryField.hidden && entryField.bounds.size.height > 0.0) {
        CGRect entryInPV = [pv convertRect:entryField.bounds fromView:entryField];
        if (!CGRectIsEmpty(entryInPV) && CGRectGetMaxY(entryInPV) > 0.0 && CGRectGetMaxY(entryInPV) < h * 0.65) {
            topY = CGRectGetMaxY(entryInPV) + 16.0;
            hasTop = YES;
        }
    }
    if (!hasTop) {
        if (h < 420.0) {
            topY = 58.0;
        } else if (h >= 740.0) {
            topY = 152.0;
        } else if (h >= 650.0) {
            topY = 138.0;
        } else {
            topY = 104.0;
        }
    }

    BOOL hasBottom = NO;
    CGFloat bottomY = h;
    if (cancelButton && cancelButton.superview && !cancelButton.hidden && cancelButton.bounds.size.height > 0.0) {
        CGRect btnInPV = [pv convertRect:cancelButton.bounds fromView:cancelButton];
        CGFloat minY = CGRectGetMinY(btnInPV);
        if (!CGRectIsEmpty(btnInPV) && minY > h * 0.5 && minY <= h) {
            bottomY = MIN(bottomY, minY - 16.0);
            hasBottom = YES;
        }
    }
    if (emergencyButton && emergencyButton.superview && !emergencyButton.hidden && emergencyButton.bounds.size.height > 0.0) {
        CGRect btnInPV = [pv convertRect:emergencyButton.bounds fromView:emergencyButton];
        CGFloat minY = CGRectGetMinY(btnInPV);
        if (!CGRectIsEmpty(btnInPV) && minY > h * 0.5 && minY <= h) {
            bottomY = MIN(bottomY, minY - 16.0);
            hasBottom = YES;
        }
    }
    if (!hasBottom) {
        if (h < 420.0) {
            bottomY = h - 38.0;
        } else if (h >= 740.0) {
            bottomY = h - 96.0;
        } else if (h >= 650.0) {
            bottomY = h - 88.0;
        } else {
            bottomY = h - 60.0;
        }
    }

    CGFloat availH = MAX(140.0, bottomY - topY);
    CGFloat dialSide = MIN(w * 0.90, availH * 0.95);
    CGFloat dialX = floor((w - dialSide) * 0.5);
    CGFloat dialY = floor(topY + (availH - dialSide) * 0.5);

    dial.frame = CGRectMake(dialX, dialY, dialSide, dialSide);
    dial.hidden = NO;
    dial.alpha = 1.0;
    dial.userInteractionEnabled = YES;
    [pv bringSubviewToFront:dial];
    [dial setNeedsLayout];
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
        if (dial && !dial.hidden) {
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
