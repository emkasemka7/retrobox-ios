#import "RotaryDialView.h"
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static NSString *const kRotaryAssetsDir = @"/Library/Application Support/RotaryLock";
// Measured finger-stop angle in UIKit coordinates (0 deg = 3 o'clock, +90 deg = 6 o'clock)
static const CGFloat kFingerStopAngleDeg = 26.0;
// Trigger threshold: user must rotate at least 65% of the travel toward the finger stop
static const CGFloat kTriggerFraction = 0.65;
// Minimum radial band (fraction of dial radius) accepted as a hole touch
static const CGFloat kMinHoleRadiusRatio = 0.44;
static const CGFloat kMaxHoleRadiusRatio = 0.92;

@interface RotaryDialView ()
@property (nonatomic, strong) UIImageView *numbersImageView;
@property (nonatomic, strong) UIImageView *wheelImageView;
@property (nonatomic, strong) UIView *fallbackNumbersView;
@property (nonatomic, strong) UIView *fallbackWheelView;
@property (nonatomic, assign) BOOL usingImageAssets;

@property (nonatomic, assign) BOOL isDragging;
@property (nonatomic, assign) NSInteger activeDigitIndex; // 0..9 corresponding to "1".."9","0"
@property (nonatomic, assign) CGFloat startTouchAngle;
@property (nonatomic, assign) CGFloat currentRotation;
@property (nonatomic, assign) CGFloat maxRotationForActiveDigit;
@property (nonatomic, assign) BOOL didFireClickForActive;
@end

@implementation RotaryDialView

// Standard UIKit screen angles (degrees, 0 = 3 o'clock, clockwise positive)
// measured directly from the 10 transparent holes in dial_wheel.png.
+ (const CGFloat *)digitAnglesDegrees {
    static const CGFloat kAngles[10] = {
        -47.9,   // 1
        -76.1,   // 2
        -104.1,  // 3
        -132.2,  // 4
        -160.1,  // 5
        172.3,   // 6
        144.8,   // 7
        117.4,   // 8
        90.1,    // 9
        62.7     // 0
    };
    return kAngles;
}

+ (NSArray *)digitStrings {
    static NSArray *digits = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        digits = @[@"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"0"];
    });
    return digits;
}

+ (CGFloat)clockwiseDeltaFromAngle:(CGFloat)startRad toAngle:(CGFloat)endRad {
    CGFloat delta = endRad - startRad;
    while (delta < 0.0) delta += (CGFloat)(2.0 * M_PI);
    while (delta >= (CGFloat)(2.0 * M_PI)) delta -= (CGFloat)(2.0 * M_PI);
    return delta;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.multipleTouchEnabled = NO;
        self.exclusiveTouch = YES;
        self.soundEnabled = YES;
        self.hapticEnabled = NO;
        self.activeDigitIndex = -1;

        [self setupLayers];
    }
    return self;
}

- (void)setupLayers {
    NSString *wheelPath = [kRotaryAssetsDir stringByAppendingPathComponent:@"dial_wheel.png"];
    NSString *numbersPath = [kRotaryAssetsDir stringByAppendingPathComponent:@"dial_numbers.png"];
    UIImage *wheelImg = [UIImage imageWithContentsOfFile:wheelPath];
    UIImage *numbersImg = [UIImage imageWithContentsOfFile:numbersPath];

    if (wheelImg && numbersImg) {
        self.usingImageAssets = YES;

        self.numbersImageView = [[UIImageView alloc] initWithImage:numbersImg];
        self.numbersImageView.contentMode = UIViewContentModeScaleAspectFit;
        self.numbersImageView.userInteractionEnabled = NO;
        [self addSubview:self.numbersImageView];

        self.wheelImageView = [[UIImageView alloc] initWithImage:wheelImg];
        self.wheelImageView.contentMode = UIViewContentModeScaleAspectFit;
        self.wheelImageView.userInteractionEnabled = NO;
        [self addSubview:self.wheelImageView];
    } else {
        self.usingImageAssets = NO;
        [self buildProgrammaticFallback];
    }
}

- (void)buildProgrammaticFallback {
    self.fallbackNumbersView = [[UIView alloc] initWithFrame:self.bounds];
    self.fallbackNumbersView.userInteractionEnabled = NO;
    self.fallbackNumbersView.backgroundColor = [UIColor clearColor];
    [self addSubview:self.fallbackNumbersView];

    NSArray *digits = [RotaryDialView digitStrings];
    for (NSInteger i = 0; i < 10; i++) {
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
        lbl.tag = 500 + i;
        lbl.text = digits[i];
        lbl.textAlignment = NSTextAlignmentCenter;
        lbl.font = [UIFont boldSystemFontOfSize:22.0];
        lbl.textColor = [UIColor whiteColor];
        lbl.backgroundColor = [UIColor clearColor];
        [self.fallbackNumbersView addSubview:lbl];
    }

    self.fallbackWheelView = [[UIView alloc] initWithFrame:self.bounds];
    self.fallbackWheelView.userInteractionEnabled = NO;
    self.fallbackWheelView.backgroundColor = [UIColor colorWithWhite:0.78 alpha:0.28];
    self.fallbackWheelView.layer.borderWidth = 4.0;
    self.fallbackWheelView.layer.borderColor = [UIColor colorWithWhite:0.92 alpha:0.85].CGColor;
    [self addSubview:self.fallbackWheelView];

    for (NSInteger i = 0; i < 10; i++) {
        UIView *hole = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 34, 34)];
        hole.tag = 600 + i;
        hole.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.18];
        hole.layer.borderWidth = 2.0;
        hole.layer.borderColor = [UIColor colorWithWhite:0.95 alpha:0.85].CGColor;
        [self.fallbackWheelView addSubview:hole];
    }
}

- (UIView *)rotatingView {
    return self.usingImageAssets ? self.wheelImageView : self.fallbackWheelView;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat side = floorf(MIN(w, h) * 0.80);
    if (side < 120.0) side = MIN(w, h);
    CGRect dialRect = CGRectMake(floorf((w - side) * 0.5), floorf((h - side) * 0.5), side, side);

    if (self.usingImageAssets) {
        CGAffineTransform saved = self.wheelImageView.transform;
        self.wheelImageView.transform = CGAffineTransformIdentity;
        self.numbersImageView.frame = dialRect;
        self.wheelImageView.frame = dialRect;
        self.wheelImageView.transform = saved;
    } else {
        CGAffineTransform saved = self.fallbackWheelView.transform;
        self.fallbackWheelView.transform = CGAffineTransformIdentity;
        self.fallbackNumbersView.frame = dialRect;
        self.fallbackWheelView.frame = dialRect;
        self.fallbackWheelView.layer.cornerRadius = side * 0.5;

        const CGFloat *angles = [RotaryDialView digitAnglesDegrees];
        CGFloat cx = side * 0.5;
        CGFloat cy = side * 0.5;
        CGFloat ringR = side * 0.34;
        CGFloat holeSize = side * 0.145;

        for (NSInteger i = 0; i < 10; i++) {
            CGFloat rad = angles[i] * (CGFloat)(M_PI / 180.0);
            CGFloat px = cx + cosf(rad) * ringR;
            CGFloat py = cy + sinf(rad) * ringR;
            UILabel *lbl = (UILabel *)[self.fallbackNumbersView viewWithTag:500 + i];
            lbl.frame = CGRectMake(px - 16.0, py - 16.0, 32.0, 32.0);
            UIView *hole = [self.fallbackWheelView viewWithTag:600 + i];
            hole.frame = CGRectMake(px - holeSize * 0.5, py - holeSize * 0.5, holeSize, holeSize);
            hole.layer.cornerRadius = holeSize * 0.5;
        }
        self.fallbackWheelView.transform = saved;
    }
}

- (CGRect)activeDialFrame {
    UIView *v = self.usingImageAssets ? self.numbersImageView : self.fallbackNumbersView;
    return v ? v.frame : self.bounds;
}

- (NSInteger)digitIndexForPoint:(CGPoint)point {
    CGRect df = [self activeDialFrame];
    CGFloat cx = CGRectGetMidX(df);
    CGFloat cy = CGRectGetMidY(df);
    CGFloat radius = MIN(df.size.width, df.size.height) * 0.5;
    if (radius <= 0.0) return -1;

    CGFloat dx = point.x - cx;
    CGFloat dy = point.y - cy;
    CGFloat distRatio = hypotf(dx, dy) / radius;
    if (distRatio < kMinHoleRadiusRatio || distRatio > kMaxHoleRadiusRatio) {
        return -1;
    }

    CGFloat touchDeg = atan2f(dy, dx) * (CGFloat)(180.0 / M_PI);
    const CGFloat *angles = [RotaryDialView digitAnglesDegrees];
    NSInteger bestIdx = -1;
    CGFloat bestDiff = 18.0;

    for (NSInteger i = 0; i < 10; i++) {
        CGFloat diff = fabsf(touchDeg - angles[i]);
        if (diff > 180.0) diff = 360.0 - diff;
        if (diff < bestDiff) {
            bestDiff = diff;
            bestIdx = i;
        }
    }
    return bestIdx;
}

- (CGFloat)touchAngleAtPoint:(CGPoint)point {
    CGRect df = [self activeDialFrame];
    return atan2f(point.y - CGRectGetMidY(df), point.x - CGRectGetMidX(df));
}

- (void)playClickFeedback {
    if (self.soundEnabled) {
        AudioServicesPlaySystemSound(1104);
    }
    if (self.hapticEnabled) {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
    }
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    UITouch *touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self];
    NSInteger idx = [self digitIndexForPoint:pt];
    if (idx < 0) return;

    [[self rotatingView].layer removeAllAnimations];
    self.isDragging = YES;
    self.activeDigitIndex = idx;
    self.didFireClickForActive = NO;
    self.startTouchAngle = [self touchAngleAtPoint:pt];
    self.currentRotation = 0.0;

    const CGFloat *angles = [RotaryDialView digitAnglesDegrees];
    CGFloat holeRad = angles[idx] * (CGFloat)(M_PI / 180.0);
    CGFloat stopRad = kFingerStopAngleDeg * (CGFloat)(M_PI / 180.0);
    self.maxRotationForActiveDigit = [RotaryDialView clockwiseDeltaFromAngle:holeRad toAngle:stopRad];
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
    if (!self.isDragging || self.activeDigitIndex < 0) return;
    UITouch *touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self];
    CGFloat ang = [self touchAngleAtPoint:pt];

    CGFloat cw = [RotaryDialView clockwiseDeltaFromAngle:self.startTouchAngle toAngle:ang];
    if (cw > (CGFloat)(M_PI * 1.65)) {
        cw = 0.0;
    }
    if (cw > self.maxRotationForActiveDigit) {
        cw = self.maxRotationForActiveDigit;
        if (!self.didFireClickForActive) {
            self.didFireClickForActive = YES;
            if (self.soundEnabled) AudioServicesPlaySystemSound(1104);
        }
    }

    self.currentRotation = cw;
    [self rotatingView].transform = CGAffineTransformMakeRotation(cw);
}

- (void)finishDragShouldSelect:(BOOL)allowSelect {
    if (!self.isDragging) return;
    NSInteger idx = self.activeDigitIndex;
    CGFloat rot = self.currentRotation;
    CGFloat maxRot = self.maxRotationForActiveDigit;

    self.isDragging = NO;
    self.activeDigitIndex = -1;
    self.currentRotation = 0.0;

    if (allowSelect && idx >= 0 && idx < 10 && maxRot > 0.0 && rot >= (maxRot * kTriggerFraction)) {
        NSString *digit = [RotaryDialView digitStrings][idx];
        [self playClickFeedback];
        if ([self.delegate respondsToSelector:@selector(rotaryDialView:didSelectDigit:)]) {
            [self.delegate rotaryDialView:self didSelectDigit:digit];
        }
    }

    [self resetDialAnimated:YES];
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    [self finishDragShouldSelect:YES];
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    [self finishDragShouldSelect:NO];
}

- (void)resetDialAnimated:(BOOL)animated {
    UIView *wheel = [self rotatingView];
    if (!animated) {
        wheel.transform = CGAffineTransformIdentity;
        return;
    }

    if ([UIView respondsToSelector:@selector(animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:)]) {
        [UIView animateWithDuration:0.55
                              delay:0.0
             usingSpringWithDamping:0.68
              initialSpringVelocity:0.8
                            options:UIViewAnimationOptionBeginFromCurrentState
                         animations:^{
                             wheel.transform = CGAffineTransformIdentity;
                         }
                         completion:nil];
    } else {
        [UIView animateWithDuration:0.42
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                         animations:^{
                             wheel.transform = CGAffineTransformIdentity;
                         }
                         completion:nil];
    }
}

@end
