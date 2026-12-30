#import <UIKit/UIKit.h>

@interface RBAppCell : UITableViewCell

@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UIImageView *glossView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *badgeBgView;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, copy) NSString *representedName;
@property (nonatomic, assign) NSUInteger appliedThemeVersion;

- (void)applyCurrentTheme;
- (void)setBadgeText:(NSString *)text;

@end

@interface RBAppGridCell : UICollectionViewCell

@property (nonatomic, strong) UIImageView *cardBgView;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UIImageView *glossView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UIImageView *badgeBgView;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, copy) NSString *representedName;
@property (nonatomic, assign) NSUInteger appliedThemeVersion;

- (void)applyThemeIfNeeded;
- (void)setBadgeText:(NSString *)text;
- (void)setBadgeText:(NSString *)text installed:(BOOL)installed;

@end
