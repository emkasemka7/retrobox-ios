#import "RBAppCell.h"
#import "RBThemeManager.h"
#import <QuartzCore/QuartzCore.h>

@implementation RBAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.opaque = YES;
        self.iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.iconView.opaque = YES;
        self.iconView.backgroundColor = [UIColor colorWithRed:0.90 green:0.91 blue:0.93 alpha:1.0];
        self.iconView.contentMode = UIViewContentModeScaleAspectFill;
        self.iconView.layer.masksToBounds = YES;
        self.iconView.layer.borderWidth = 0.5;
        self.iconView.layer.borderColor = [UIColor colorWithWhite:0.70 alpha:1.0].CGColor;
        [self.contentView addSubview:self.iconView];

        self.glossView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.glossView.userInteractionEnabled = NO;
        [self.iconView addSubview:self.glossView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
        self.titleLabel.opaque = YES;
        [self.contentView addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.subtitleLabel.font = [UIFont systemFontOfSize:12.5];
        self.subtitleLabel.opaque = YES;
        [self.contentView addSubview:self.subtitleLabel];

        self.badgeBgView = [[UIImageView alloc] initWithFrame:CGRectZero];
        [self.contentView addSubview:self.badgeBgView];

        self.badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.badgeLabel.text = @"ВЕРСИИ";
        self.badgeLabel.font = [UIFont boldSystemFontOfSize:10.5];
        self.badgeLabel.textAlignment = NSTextAlignmentCenter;
        self.badgeLabel.backgroundColor = [UIColor clearColor];
        self.badgeLabel.textColor = [UIColor whiteColor];
        [self.contentView addSubview:self.badgeLabel];

        self.selectedBackgroundView = [[UIView alloc] init];
        [self applyCurrentTheme];
    }
    return self;
}

- (void)setBadgeText:(NSString *)text {
    self.badgeLabel.text = text ?: @"ВЕРСИИ";
    [self setNeedsLayout];
}

- (void)applyCurrentTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    self.appliedThemeVersion = tm.themeVersion;
    UIColor *bg = [tm cellBackgroundColor];
    self.backgroundColor = bg;
    self.contentView.backgroundColor = bg;
    self.titleLabel.backgroundColor = bg;
    self.subtitleLabel.backgroundColor = bg;
    self.selectedBackgroundView.backgroundColor = [tm cellSelectedColor];
    self.titleLabel.textColor = [tm primaryTextColor];
    self.subtitleLabel.textColor = [tm secondaryTextColor];

    CGFloat h = [tm appRowHeight];
    CGFloat iconSize = (h <= 64.0) ? 46.0 : 56.0;
    self.iconView.layer.cornerRadius = [tm cornerRadiusForIconSize:iconSize];

    if (tm.iconGlossEnabled) {
        self.glossView.hidden = NO;
        self.glossView.image = [tm glossOverlayImage];
    } else {
        self.glossView.hidden = YES;
    }

    self.badgeBgView.image = [tm versionsButtonImage];
    self.badgeLabel.textColor = [UIColor whiteColor];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    RBThemeManager *tm = [RBThemeManager sharedManager];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat h = self.contentView.bounds.size.height;
    if (h <= 0) h = [tm appRowHeight];
    CGFloat iconSize = (h <= 64.0) ? 46.0 : 56.0;
    CGFloat iconY = floorf((h - iconSize) * 0.5);
    CGFloat textX = 14.0 + iconSize + 12.0;
    CGFloat badgeW = ([self.badgeLabel.text isEqualToString:@"КОЛЛЕКЦИЯ"]) ? 84.0 : 68.0;
    CGFloat badgeH = 27.0;
    CGFloat badgeX = w - badgeW - 12.0;
    CGFloat badgeY = floorf((h - badgeH) * 0.5);

    self.iconView.frame = CGRectMake(14.0, iconY, iconSize, iconSize);
    self.glossView.frame = self.iconView.bounds;
    self.badgeBgView.frame = CGRectMake(badgeX, badgeY, badgeW, badgeH);
    self.badgeLabel.frame = CGRectMake(badgeX + 2.0, badgeY, badgeW - 4.0, badgeH);
    self.titleLabel.frame = CGRectMake(textX, iconY + (h <= 64.0 ? 5.0 : 8.0), MAX(40.0, badgeX - textX - 8.0), 20.0);
    self.subtitleLabel.frame = CGRectMake(textX, iconY + (h <= 64.0 ? 25.0 : 30.0), MAX(40.0, badgeX - textX - 8.0), 18.0);
}

@end

@implementation RBAppGridCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.opaque = YES;
        self.cardBgView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        self.cardBgView.opaque = NO;
        [self.contentView addSubview:self.cardBgView];

        self.iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.iconView.opaque = YES;
        self.iconView.backgroundColor = [UIColor colorWithRed:0.90 green:0.91 blue:0.93 alpha:1.0];
        self.iconView.contentMode = UIViewContentModeScaleAspectFill;
        self.iconView.layer.masksToBounds = YES;
        [self.contentView addSubview:self.iconView];

        self.glossView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.glossView.userInteractionEnabled = NO;
        [self.iconView addSubview:self.glossView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.numberOfLines = 1;
        self.titleLabel.opaque = YES;
        [self.contentView addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.subtitleLabel.font = [UIFont systemFontOfSize:11.0];
        self.subtitleLabel.textAlignment = NSTextAlignmentCenter;
        self.subtitleLabel.numberOfLines = 1;
        self.subtitleLabel.opaque = YES;
        [self.contentView addSubview:self.subtitleLabel];
        self.metaLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.metaLabel.font = [UIFont systemFontOfSize:9.5];
        self.metaLabel.textAlignment = NSTextAlignmentCenter;
        self.metaLabel.numberOfLines = 1;
        self.metaLabel.opaque = YES;
        self.metaLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.contentView addSubview:self.metaLabel];
        
        self.badgeBgView = [[UIImageView alloc] initWithFrame:CGRectZero];
        [self.contentView addSubview:self.badgeBgView];

        self.badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.badgeLabel.font = [UIFont boldSystemFontOfSize:10.0];
        self.badgeLabel.textAlignment = NSTextAlignmentCenter;
        self.badgeLabel.textColor = [UIColor whiteColor];
        self.badgeLabel.backgroundColor = [UIColor clearColor];
        self.badgeLabel.text = @"ВЕРСИИ";
        [self.contentView addSubview:self.badgeLabel];

        [self applyThemeIfNeeded];
    }
    return self;
}

- (void)setBadgeText:(NSString *)text {
    [self setBadgeText:text installed:NO];
}

- (void)setBadgeText:(NSString *)text installed:(BOOL)installed {
    self.badgeLabel.text = text ?: @"ВЕРСИИ";
    RBThemeManager *tm = [RBThemeManager sharedManager];
    self.badgeBgView.image = installed ? [tm openButtonImage] : [tm versionsButtonImage];
}

- (void)applyThemeIfNeeded {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    if (self.appliedThemeVersion == tm.themeVersion) return;
    self.appliedThemeVersion = tm.themeVersion;

    UIColor *bg = [tm cellBackgroundColor];
    self.cardBgView.image = [tm cardBackgroundImage];
    self.titleLabel.backgroundColor = bg;
    self.subtitleLabel.backgroundColor = bg;
    self.titleLabel.textColor = [tm primaryTextColor];
    self.subtitleLabel.textColor = [tm secondaryTextColor];
    self.metaLabel.backgroundColor = bg;
    self.metaLabel.textColor = [tm accentUIColor];
    self.badgeBgView.image = [tm versionsButtonImage];
    self.iconView.layer.cornerRadius = [tm cornerRadiusForIconSize:60.0];
    if (tm.iconGlossEnabled) {
        self.glossView.hidden = NO;
        self.glossView.image = [tm glossOverlayImage];
    } else {
        self.glossView.hidden = YES;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat h = self.contentView.bounds.size.height;
    self.cardBgView.frame = self.contentView.bounds;

    CGFloat iconSz = MIN(60.0, w - 34.0);
    self.iconView.frame = CGRectMake(floorf((w - iconSz) * 0.5), 12.0, iconSz, iconSz);
    self.glossView.frame = self.iconView.bounds;

    self.titleLabel.frame = CGRectMake(10.0, 12.0 + iconSz + 5.0, w - 20.0, 17.0);
    self.subtitleLabel.frame = CGRectMake(10.0, 12.0 + iconSz + 22.0, w - 20.0, 14.0);
    self.metaLabel.frame = CGRectMake(6.0, 12.0 + iconSz + 37.0, w - 12.0, 14.0);

    CGFloat bw = MIN(88.0, w - 24.0);
    CGFloat bh = 24.0;
    self.badgeBgView.frame = CGRectMake(floorf((w - bw) * 0.5), h - bh - 10.0, bw, bh);
    self.badgeLabel.frame = self.badgeBgView.frame;
}

@end
