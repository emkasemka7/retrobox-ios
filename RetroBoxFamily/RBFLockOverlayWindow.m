#import "RBFLockOverlayWindow.h"
#import "RBFConfigManager.h"
#import "RBFTimeManager.h"
#import <QuartzCore/QuartzCore.h>

@interface RBFLockOverlayViewController : UIViewController
@end

@implementation RBFLockOverlayViewController
- (BOOL)shouldAutorotate {
    return NO;
}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskPortrait;
}
@end

@interface RBFLockOverlayWindow ()
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *reasonLabel;
@property (nonatomic, strong) UILabel *pinDisplay;
@property (nonatomic, strong) NSMutableString *enteredPIN;
@property (nonatomic, strong) UIView *keypadContainer;
@property (nonatomic, strong) UIView *optionsContainer;
@property (nonatomic, assign) BOOL showing;
@end

@implementation RBFLockOverlayWindow

static RBFLockOverlayWindow *gSharedOverlay = nil;

+ (instancetype)sharedOverlay {
    if (!gSharedOverlay) {
        gSharedOverlay = [[self alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    }
    return gSharedOverlay;
}

+ (instancetype)existingOverlay {
    return gSharedOverlay;
}

+ (BOOL)isCurrentlyShowing {
    return (gSharedOverlay != nil && gSharedOverlay.showing && !gSharedOverlay.hidden);
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.windowLevel = UIWindowLevelAlert - 1.0;
        self.backgroundColor = [UIColor colorWithRed:0.10 green:0.12 blue:0.16 alpha:0.96];
        self.hidden = YES;
        self.userInteractionEnabled = NO;
        self.enteredPIN = [NSMutableString string];

        RBFLockOverlayViewController *vc = [[RBFLockOverlayViewController alloc] init];
        vc.view.backgroundColor = [UIColor clearColor];
        vc.view.frame = self.bounds;
        vc.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.rootViewController = vc;

        CGFloat w = frame.size.width;
        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 44, w - 40, 34)];
        self.titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.font = [UIFont boldSystemFontOfSize:24.0];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.text = @"RetroBox Family";
        [vc.view addSubview:self.titleLabel];

        self.reasonLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 84, w - 48, 46)];
        self.reasonLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.reasonLabel.textAlignment = NSTextAlignmentCenter;
        self.reasonLabel.numberOfLines = 2;
        self.reasonLabel.font = [UIFont systemFontOfSize:15.0];
        self.reasonLabel.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
        self.reasonLabel.backgroundColor = [UIColor clearColor];
        [vc.view addSubview:self.reasonLabel];

        self.pinDisplay = [[UILabel alloc] initWithFrame:CGRectMake(40, 138, w - 80, 36)];
        self.pinDisplay.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.pinDisplay.textAlignment = NSTextAlignmentCenter;
        self.pinDisplay.font = [UIFont boldSystemFontOfSize:26.0];
        self.pinDisplay.textColor = [UIColor whiteColor];
        self.pinDisplay.backgroundColor = [UIColor clearColor];
        self.pinDisplay.text = @"○ ○ ○ ○";
        [vc.view addSubview:self.pinDisplay];

        [self buildKeypadInView:vc.view];
        [self buildOptionsPanelInView:vc.view];
    }
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.showing || self.hidden || !self.userInteractionEnabled) {
        return nil;
    }
    return [super hitTest:point withEvent:event];
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.showing || self.hidden || !self.userInteractionEnabled) {
        return NO;
    }
    return [super pointInside:point withEvent:event];
}

- (void)buildKeypadInView:(UIView *)container {
    CGFloat w = container.bounds.size.width;
    CGFloat kw = 240.0;
    self.keypadContainer = [[UIView alloc] initWithFrame:CGRectMake((w - kw) * 0.5, 190, kw, 250)];
    self.keypadContainer.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [container addSubview:self.keypadContainer];

    NSArray *keys = @[@"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"C", @"0", @"⌫"];
    for (NSInteger i = 0; i < (NSInteger)keys.count; i++) {
        NSInteger r = i / 3;
        NSInteger c = i % 3;
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(c * 84.0, r * 62.0, 72.0, 52.0);
        btn.backgroundColor = [UIColor colorWithWhite:0.24 alpha:1.0];
        btn.layer.cornerRadius = 8.0;
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:20.0];
        [btn setTitle:keys[i] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(keyTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.keypadContainer addSubview:btn];
    }
}

- (void)buildOptionsPanelInView:(UIView *)container {
    CGFloat w = container.bounds.size.width;
    CGFloat ow = 260.0;
    self.optionsContainer = [[UIView alloc] initWithFrame:CGRectMake((w - ow) * 0.5, 200, ow, 180)];
    self.optionsContainer.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.optionsContainer.hidden = YES;
    [container addSubview:self.optionsContainer];

    NSArray *titles = @[@"+15 мин", @"+30 мин", @"Разблокировать на сегодня"];
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(0, i * 56.0, ow, 44.0);
        btn.tag = 100 + i;
        btn.layer.cornerRadius = 8.0;
        btn.backgroundColor = (i == 2)
            ? [UIColor colorWithRed:0.16 green:0.56 blue:0.30 alpha:1.0]
            : [UIColor colorWithRed:0.20 green:0.46 blue:0.78 alpha:1.0];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
        [btn setTitle:titles[i] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(optionTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.optionsContainer addSubview:btn];
    }
}

- (void)updatePinDots {
    NSMutableString *s = [NSMutableString string];
    for (NSInteger i = 0; i < 4; i++) {
        [s appendString:(i < (NSInteger)self.enteredPIN.length ? @"● " : @"○ ")];
    }
    self.pinDisplay.text = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

- (void)keyTapped:(UIButton *)btn {
    NSString *k = [btn titleForState:UIControlStateNormal];
    if ([k isEqualToString:@"C"]) {
        [self.enteredPIN setString:@""];
    } else if ([k isEqualToString:@"⌫"]) {
        if (self.enteredPIN.length > 0) {
            [self.enteredPIN deleteCharactersInRange:NSMakeRange(self.enteredPIN.length - 1, 1)];
        }
    } else if (self.enteredPIN.length < 4) {
        [self.enteredPIN appendString:k];
    }
    [self updatePinDots];

    if (self.enteredPIN.length == 4) {
        if ([[RBFConfigManager sharedManager] verifyPIN:self.enteredPIN]) {
            self.keypadContainer.hidden = YES;
            self.optionsContainer.hidden = NO;
            self.reasonLabel.text = @"PIN принят. Выберите действие:";
        } else {
            [self.enteredPIN setString:@""];
            [self updatePinDots];
            self.reasonLabel.text = @"Неверный PIN-код. Попробуйте снова.";
        }
    }
}

- (void)optionTapped:(UIButton *)btn {
    if (btn.tag == 100) {
        [[RBFTimeManager sharedManager] grantExtensionMinutes:15];
    } else if (btn.tag == 101) {
        [[RBFTimeManager sharedManager] grantExtensionMinutes:30];
    } else if (btn.tag == 102) {
        [[RBFTimeManager sharedManager] unlockForToday];
    }
}

- (void)showWithReason:(NSString *)reason {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![RBFConfigManager sharedManager].isActive || [RBFTimeManager isDeviceLocked]) {
            [self dismissLock];
            return;
        }
        CGRect bounds = [[UIScreen mainScreen] bounds];
        self.frame = bounds;
        self.rootViewController.view.frame = bounds;
        self.keypadContainer.frame = CGRectMake((bounds.size.width - 240.0) * 0.5, 190, 240.0, 250);
        self.optionsContainer.frame = CGRectMake((bounds.size.width - 260.0) * 0.5, 200, 260.0, 180);
        self.reasonLabel.text = reason ?: @"Время использования истекло.";
        [self.enteredPIN setString:@""];
        [self updatePinDots];
        self.keypadContainer.hidden = NO;
        self.optionsContainer.hidden = YES;
        self.userInteractionEnabled = YES;
        self.hidden = NO;
        self.showing = YES;
        [self makeKeyAndVisible];
    });
}

- (void)dismissLock {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.showing = NO;
        self.userInteractionEnabled = NO;
        self.hidden = YES;
        [self resignKeyWindow];
    });
}

- (BOOL)isShowing {
    return (self.showing && !self.hidden);
}

@end
