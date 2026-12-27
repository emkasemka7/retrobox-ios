#import "RBFLockOverlayWindow.h"
#import "RBFConfigManager.h"
#import "RBFTimeManager.h"
#import <QuartzCore/QuartzCore.h>

@interface RBFLockOverlayWindow ()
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
    return (gSharedOverlay != nil && gSharedOverlay.showing);
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.windowLevel = UIWindowLevelAlert + 50.0;
        self.backgroundColor = [UIColor colorWithRed:0.10 green:0.12 blue:0.16 alpha:0.96];
        self.hidden = YES;
        self.enteredPIN = [NSMutableString string];

        CGFloat w = frame.size.width;
        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(20, 60, w - 40, 34)];
        title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        title.textAlignment = NSTextAlignmentCenter;
        title.font = [UIFont boldSystemFontOfSize:24.0];
        title.textColor = [UIColor whiteColor];
        title.backgroundColor = [UIColor clearColor];
        title.text = @"RetroBox Family";
        [self addSubview:title];

        self.reasonLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 100, w - 48, 46)];
        self.reasonLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.reasonLabel.textAlignment = NSTextAlignmentCenter;
        self.reasonLabel.numberOfLines = 2;
        self.reasonLabel.font = [UIFont systemFontOfSize:15.0];
        self.reasonLabel.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
        self.reasonLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:self.reasonLabel];

        self.pinDisplay = [[UILabel alloc] initWithFrame:CGRectMake(40, 156, w - 80, 36)];
        self.pinDisplay.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.pinDisplay.textAlignment = NSTextAlignmentCenter;
        self.pinDisplay.font = [UIFont boldSystemFontOfSize:26.0];
        self.pinDisplay.textColor = [UIColor whiteColor];
        self.pinDisplay.backgroundColor = [UIColor clearColor];
        self.pinDisplay.text = @"○ ○ ○ ○";
        [self addSubview:self.pinDisplay];

        [self buildKeypad];
        [self buildOptionsPanel];
    }
    return self;
}

- (void)buildKeypad {
    CGFloat w = self.bounds.size.width;
    CGFloat kw = 240.0;
    self.keypadContainer = [[UIView alloc] initWithFrame:CGRectMake((w - kw) * 0.5, 208, kw, 250)];
    self.keypadContainer.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [self addSubview:self.keypadContainer];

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

- (void)buildOptionsPanel {
    CGFloat w = self.bounds.size.width;
    CGFloat ow = 260.0;
    self.optionsContainer = [[UIView alloc] initWithFrame:CGRectMake((w - ow) * 0.5, 218, ow, 180)];
    self.optionsContainer.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.optionsContainer.hidden = YES;
    [self addSubview:self.optionsContainer];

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
        self.frame = [[UIScreen mainScreen] bounds];
        self.reasonLabel.text = reason ?: @"Время использования истекло.";
        [self.enteredPIN setString:@""];
        [self updatePinDots];
        self.keypadContainer.hidden = NO;
        self.optionsContainer.hidden = YES;
        self.hidden = NO;
        self.showing = YES;
        [self makeKeyAndVisible];
    });
}

- (void)dismissLock {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.hidden = YES;
        self.showing = NO;
    });
}

- (BOOL)isShowing {
    return self.showing;
}

@end
