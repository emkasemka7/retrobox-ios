#import "RotaryDialView.h"
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static NSString *const kRotaryAssetsDir = @"/Library/Application Support/RotaryLock";
// Measured finger-stop angle in UIKit coordinates (0 deg = 3 o'clock, +90 deg = 6 o'clock)
// Positioned over the lower-right sector between hole 1 (-46.5) and hole 0 (63.7).
static const CGFloat kFingerStopAngleDeg = 32.0;
// Trigger threshold: 58% of travel toward the stop OR within 18 degrees of the stop.
static const CGFloat kTriggerFraction = 0.50;
static const CGFloat kTriggerNearStopDeg = 30.0;
// Generous radial band (fraction of dial radius) accepted as a finger-hole touch.
static const CGFloat kMinHoleRadiusRatio = 0.36;
static const CGFloat kMaxHoleRadiusRatio = 0.98;

@interface RotaryDialView ()
@property (nonatomic, strong) UIImageView *numbersImageView;
@property (nonatomic, strong) UIImageView *wheelImageView;
@property (nonatomic, strong) UIImageView *stopperImageView;
@property (nonatomic, strong) UIView *fallbackNumbersView;
@property (nonatomic, strong) UIView *fallbackWheelView;
@property (nonatomic, strong) UIView *fallbackStopperView;
@property (nonatomic, assign) BOOL usingImageAssets;

@property (nonatomic, assign) BOOL isDragging;
@property (nonatomic, assign) NSInteger activeDigitIndex; // 0..9 corresponding to "1".."9","0"
@property (nonatomic, assign) CGFloat startTouchAngle;
@property (nonatomic, assign) CGFloat lastTouchAngle;
@property (nonatomic, assign) CGFloat currentRotation;
@property (nonatomic, assign) CGFloat maxRotationForActiveDigit;
@property (nonatomic, assign) BOOL didFireClickForActive;

@property (nonatomic, strong) NSMutableArray *disabledScrollViews;
@property (nonatomic, strong) NSMutableArray *disabledScrollStates;
@property (nonatomic, strong) NSMutableArray *disabledPanGestures;
@end

@implementation RotaryDialView

// Standard UIKit screen angles (degrees, 0 = 3 o'clock, clockwise positive)
// measured directly from the 10 transparent holes in dial_wheel.png.
+ (const CGFloat *)digitAnglesDegrees {
    static const CGFloat kAngles[10] = {
        -46.5,   // 1
        -75.6,   // 2
        -104.7,  // 3
        -133.7,  // 4
        -162.0,  // 5
        170.2,   // 6
        143.2,   // 7
        116.5,   // 8
        90.1,    // 9
        63.7     // 0
    };
    return kAngles;
}

+ (NSArray *)digitStrings {
    return @[@"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"0"];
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
        self.userInteractionEnabled = YES;
        self.multipleTouchEnabled = NO;
        self.exclusiveTouch = YES;
        self.soundEnabled = YES;
        self.hapticEnabled = NO;
        self.activeDigitIndex = -1;
        self.disabledScrollViews = [[NSMutableArray alloc] init];
        self.disabledScrollStates = [[NSMutableArray alloc] init];
        self.disabledPanGestures = [[NSMutableArray alloc] init];

        [self setupLayers];
    }
    return self;
}

- (void)dealloc {
    [self restoreEnclosingScrolling];
}

- (void)willMoveToSuperview:(UIView *)newSuperview {
    if (!newSuperview) {
        [self restoreEnclosingScrolling];
    }
    [super willMoveToSuperview:newSuperview];
}

- (void)suppressEnclosingScrolling {
    [self restoreEnclosingScrolling];
    UIView *v = self.superview;
    while (v) {
        if ([v isKindOfClass:[UIScrollView class]]) {
            UIScrollView *sv = (UIScrollView *)v;
            [self.disabledScrollViews addObject:sv];
            [self.disabledScrollStates addObject:@(sv.scrollEnabled)];
            sv.scrollEnabled = NO;
        }
        NSArray *gestures = [v.gestureRecognizers copy];
        for (UIGestureRecognizer *gr in gestures) {
            if ([gr isKindOfClass:[UIPanGestureRecognizer class]] && gr.enabled) {
                gr.enabled = NO;
                [self.disabledPanGestures addObject:gr];
            }
        }
        v = v.superview;
    }
}

- (void)restoreEnclosingScrolling {
    NSUInteger count = self.disabledScrollViews.count;
    for (NSUInteger i = 0; i < count; i++) {
        UIScrollView *sv = self.disabledScrollViews[i];
        BOOL orig = (i < self.disabledScrollStates.count) ? [self.disabledScrollStates[i] boolValue] : YES;
        sv.scrollEnabled = orig;
    }
    [self.disabledScrollViews removeAllObjects];
    [self.disabledScrollStates removeAllObjects];

    for (UIGestureRecognizer *gr in self.disabledPanGestures) {
        gr.enabled = YES;
    }
    [self.disabledPanGestures removeAllObjects];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if ([gestureRecognizer isKindOfClass:[UIPanGestureRecognizer class]]) {
        return NO;
    }
    return YES;
}

- (void)setupLayers {
    NSString *numbersPath = [kRotaryAssetsDir stringByAppendingPathComponent:@"dial_numbers.png"];
    NSString *wheelPath   = [kRotaryAssetsDir stringByAppendingPathComponent:@"dial_wheel.png"];
    NSString *stopperPath = [kRotaryAssetsDir stringByAppendingPathComponent:@"dial_stopper.png"];

    UIImage *numbersImg = [UIImage imageWithContentsOfFile:numbersPath];
    UIImage *wheelImg   = [UIImage imageWithContentsOfFile:wheelPath];
    UIImage *stopperImg = [UIImage imageWithContentsOfFile:stopperPath];

    if (numbersImg && wheelImg) {
        self.usingImageAssets = YES;

        // Bottom layer: static molded white numbers baseplate (1-0)
        self.numbersImageView = [[UIImageView alloc] initWithImage:numbersImg];
        self.numbersImageView.contentMode = UIViewContentModeScaleAspectFit;
        self.numbersImageView.userInteractionEnabled = NO;
        [self addSubview:self.numbersImageView];

        // Middle layer: brushed-metal rotating wheel with 10 transparent holes
        self.wheelImageView = [[UIImageView alloc] initWithImage:wheelImg];
        self.wheelImageView.contentMode = UIViewContentModeScaleAspectFit;
        self.wheelImageView.userInteractionEnabled = NO;
        [self addSubview:self.wheelImageView];

        // Top layer: static metal finger stop bracket
        if (stopperImg) {
            self.stopperImageView = [[UIImageView alloc] initWithImage:stopperImg];
            self.stopperImageView.contentMode = UIViewContentModeScaleAspectFit;
            self.stopperImageView.userInteractionEnabled = NO;
            [self addSubview:self.stopperImageView];
        } else {
            self.fallbackStopperView = [self createProgrammaticStopperView];
            [self addSubview:self.fallbackStopperView];
        }
    } else {
        self.usingImageAssets = NO;
        [self buildProgrammaticFallback];
    }
}

- (UIView *)createProgrammaticStopperView {
    UIView *stop = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 72, 18)];
    stop.userInteractionEnabled = NO;
    stop.backgroundColor = [UIColor colorWithWhite:0.78 alpha:0.95];
    stop.layer.cornerRadius = 6.0;
    stop.layer.borderWidth = 1.5;
    stop.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:0.9].CGColor;
    stop.layer.shadowColor = [UIColor blackColor].CGColor;
    stop.layer.shadowOpacity = 0.45;
    stop.layer.shadowOffset = CGSizeMake(0.0, 2.0);
    stop.layer.shadowRadius = 3.0;
    return stop;
}

- (void)buildProgrammaticFallback {
    self.fallbackNumbersView = [[UIView alloc] initWithFrame:self.bounds];
    self.fallbackNumbersView.userInteractionEnabled = NO;
    self.fallbackNumbersView.backgroundColor = [UIColor colorWithWhite:0.96 alpha:0.94];
    self.fallbackNumbersView.layer.borderWidth = 2.0;
    self.fallbackNumbersView.layer.borderColor = [UIColor colorWithWhite:0.75 alpha:0.85].CGColor;
    [self addSubview:self.fallbackNumbersView];

    NSArray *digits = [RotaryDialView digitStrings];
    for (NSInteger i = 0; i < 10; i++) {
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
        lbl.tag = 500 + i;
        lbl.text = digits[i];
        lbl.textAlignment = NSTextAlignmentCenter;
        lbl.font = [UIFont boldSystemFontOfSize:22.0];
        lbl.textColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        lbl.backgroundColor = [UIColor clearColor];
        [self.fallbackNumbersView addSubview:lbl];
    }

    self.fallbackWheelView = [[UIView alloc] initWithFrame:self.bounds];
    self.fallbackWheelView.userInteractionEnabled = NO;
    self.fallbackWheelView.backgroundColor = [UIColor colorWithWhite:0.76 alpha:0.32];
    self.fallbackWheelView.layer.borderWidth = 4.0;
    self.fallbackWheelView.layer.borderColor = [UIColor colorWithWhite:0.90 alpha:0.90].CGColor;
    [self addSubview:self.fallbackWheelView];

    for (NSInteger i = 0; i < 10; i++) {
        UIView *hole = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 34, 34)];
        hole.tag = 600 + i;
        hole.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.10];
        hole.layer.borderWidth = 2.0;
        hole.layer.borderColor = [UIColor colorWithWhite:0.92 alpha:0.90].CGColor;
        [self.fallbackWheelView addSubview:hole];
    }

    self.fallbackStopperView = [self createProgrammaticStopperView];
    [self addSubview:self.fallbackStopperView];
}

- (UIView *)rotatingView {
    return self.usingImageAssets ? self.wheelImageView : self.fallbackWheelView;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    // Fill 96% of the allocated dial frame (avoiding double-shrinking).
    CGFloat side = floor(MIN(w, h) * 0.96);
    if (side < 120.0) {
        side = MIN(w, h);
    }
    CGRect dialRect = CGRectMake(floor((w - side) * 0.5), floor((h - side) * 0.5), side, side);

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
        self.fallbackNumbersView.layer.cornerRadius = side * 0.5;
        self.fallbackWheelView.frame = dialRect;
        self.fallbackWheelView.layer.cornerRadius = side * 0.5;

        const CGFloat *angles = [RotaryDialView digitAnglesDegrees];
        CGFloat cx = side * 0.5;
        CGFloat cy = side * 0.5;
        CGFloat ringR = side * 0.34;
        CGFloat holeSize = side * 0.145;

        for (NSInteger i = 0; i < 10; i++) {
            CGFloat rad = angles[i] * (CGFloat)(M_PI / 180.0);
            CGFloat px = cx + cos(rad) * ringR;
            CGFloat py = cy + sin(rad) * ringR;
            UILabel *lbl = (UILabel *)[self.fallbackNumbersView viewWithTag:500 + i];
            lbl.frame = CGRectMake(px - 16.0, py - 16.0, 32.0, 32.0);
            UIView *hole = [self.fallbackWheelView viewWithTag:600 + i];
            hole.frame = CGRectMake(px - holeSize * 0.5, py - holeSize * 0.5, holeSize, holeSize);
            hole.layer.cornerRadius = holeSize * 0.5;
        }
        self.fallbackWheelView.transform = saved;
    }

    if (self.stopperImageView && self.stopperImageView.image) {
        CGSize imgSize = self.stopperImageView.image.size;
        CGFloat aspect = (imgSize.width > 0.0) ? (imgSize.height / imgSize.width) : 0.75;
        CGFloat stopW = side * 0.35;
        CGFloat stopH = stopW * aspect;
        CGFloat stopX = dialRect.origin.x + side * 0.62;
        CGFloat stopY = dialRect.origin.y + side * 0.45;
        self.stopperImageView.frame = CGRectMake(stopX, stopY, stopW, stopH);
        [self bringSubviewToFront:self.stopperImageView];
    } else if (self.fallbackStopperView) {
        CGFloat stopW = side * 0.28;
        CGFloat stopH = MAX(14.0, side * 0.06);
        CGFloat stopX = dialRect.origin.x + side * 0.66;
        CGFloat stopY = dialRect.origin.y + side * 0.58;
        self.fallbackStopperView.transform = CGAffineTransformIdentity;
        self.fallbackStopperView.frame = CGRectMake(stopX, stopY, stopW, stopH);
        self.fallbackStopperView.transform = CGAffineTransformMakeRotation((CGFloat)(kFingerStopAngleDeg * M_PI / 180.0));
        [self bringSubviewToFront:self.fallbackStopperView];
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
    CGFloat distRatio = hypot(dx, dy) / radius;
    if (distRatio < kMinHoleRadiusRatio || distRatio > kMaxHoleRadiusRatio) {
        return -1;
    }

    CGFloat touchDeg = atan2(dy, dx) * (CGFloat)(180.0 / M_PI);
    const CGFloat *angles = [RotaryDialView digitAnglesDegrees];
    NSInteger bestIdx = -1;
    CGFloat bestDiff = 22.0;

    for (NSInteger i = 0; i < 10; i++) {
        CGFloat diff = fabs((double)(touchDeg - angles[i]));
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
    return atan2(point.y - CGRectGetMidY(df), point.x - CGRectGetMidX(df));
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

    [self suppressEnclosingScrolling];
    [[self rotatingView].layer removeAllAnimations];
    self.isDragging = YES;
    self.activeDigitIndex = idx;
    self.didFireClickForActive = NO;
    self.startTouchAngle = [self touchAngleAtPoint:pt];
    self.lastTouchAngle = self.startTouchAngle;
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

    CGFloat step = ang - self.lastTouchAngle;
    while (step > (CGFloat)M_PI) step -= (CGFloat)(2.0 * M_PI);
    while (step <= (CGFloat)(-M_PI)) step += (CGFloat)(2.0 * M_PI);
    self.lastTouchAngle = ang;

    CGFloat cw = self.currentRotation + step;
    if (cw < 0.0) {
        cw = 0.0;
    }
    if (cw >= self.maxRotationForActiveDigit) {
        cw = self.maxRotationForActiveDigit;
        if (!self.didFireClickForActive) {
            self.didFireClickForActive = YES;
            if (self.soundEnabled) {
                AudioServicesPlaySystemSound(1104);
            }
            if (self.hapticEnabled) {
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
            }
        }
    }

    self.currentRotation = cw;
    [self rotatingView].transform = CGAffineTransformMakeRotation(cw);
}

- (void)finishDragShouldSelect:(BOOL)allowSelect {
    [self restoreEnclosingScrolling];
    if (!self.isDragging) return;
    NSInteger idx = self.activeDigitIndex;
    CGFloat rot = self.currentRotation;
    CGFloat maxRot = self.maxRotationForActiveDigit;

    self.isDragging = NO;
    self.activeDigitIndex = -1;
    self.currentRotation = 0.0;

    CGFloat nearStopRad = (CGFloat)(kTriggerNearStopDeg * M_PI / 180.0);
    BOOL reachedThreshold = (maxRot > 0.0) && (rot >= (maxRot * kTriggerFraction) || (maxRot - rot) <= nearStopRad);
    if (allowSelect && idx >= 0 && idx < 10 && reachedThreshold) {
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
