#import <UIKit/UIKit.h>

@interface RBAppCell : UITableViewCell

@property (nonatomic, strong) UIView *iconShadowView;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UIImageView *glossView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *badgeBgView;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, copy) NSString *representedName;

- (void)applyCurrentTheme;
- (void)setBadgeText:(NSString *)text;

@end
