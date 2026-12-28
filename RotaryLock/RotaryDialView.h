#import <UIKit/UIKit.h>

@class RotaryDialView;

@protocol RotaryDialViewDelegate <NSObject>
- (void)rotaryDialView:(RotaryDialView *)dialView didSelectDigit:(NSString *)digit;
@end

@interface RotaryDialView : UIView

@property (nonatomic, weak) id<RotaryDialViewDelegate> delegate;
@property (nonatomic, assign) BOOL soundEnabled;
@property (nonatomic, assign) BOOL hapticEnabled;

- (void)resetDialAnimated:(BOOL)animated;

@end
