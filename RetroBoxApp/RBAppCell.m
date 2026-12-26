#import "RBAppCell.h"
#import "RBThemeManager.h"
#import <QuartzCore/QuartzCore.h>

@implementation RBAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.iconShadowView = [[UIView alloc] initWithFrame:CGRectZero];
        self.iconShadowView.backgroundColor = [UIColor clearColor];
        self.iconShadowView.layer.shadowColor = [UIColor blackColor].CGColor;
        self.iconShadowView.layer.shadowOffset = CGSizeMake(0, 2);
        self.iconShadowView.layer.shadowRadius = 2.5;
        self.iconShadowView.layer.shadowOpacity = 0.35;
        [self.contentView addSubview:self.iconShadowView];

        self.iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.iconView.backgroundColor = [UIColor colorWithWhite:0.90 alpha:1.0];
        self.iconView.contentMode = UIViewContentModeScaleAspectFill;
        self.iconView.layer.masksToBounds = YES;
        self.iconView.layer.borderWidth = 0.5;
        self.iconView.layer.borderColor = [UIColor colorWithWhite:0.65 alpha:0.7].CGColor;
        [self.iconShadowView addSubview:self.iconView];

        self.glossView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.glossView.backgroundColor = [UIColor clearColor];
        self.glossView.userInteractionEnabled = NO;
        [self.iconView addSubview:self.glossView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.subtitleLabel.font = [UIFont systemFontOfSize:12.5];
        self.subtitleLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:self.subtitleLabel];

        self.badgeBgView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.badgeBgView.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:self.badgeBgView];

        self.badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.badgeLabel.text = @"ВЕРСИИ";
        self.badgeLabel.font = [UIFont boldSystemFontOfSize:10.5];
        self.badgeLabel.textAlignment = NSTextAlignmentCenter;
        self.badgeLabel.backgroundColor = [UIColor clearColor];
        self.badgeLabel.adjustsFontSizeToFitWidth = YES;
        self.badgeLabel.minimumScaleFactor = 0.7;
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
    self.backgroundColor = [tm cellBackgroundColor];
    self.contentView.backgroundColor = [UIColor clearColor];
    self.selectedBackgroundView.backgroundColor = [tm cellSelectedColor];

    self.titleLabel.textColor = [tm primaryTextColor];
    self.subtitleLabel.textColor = [tm secondaryTextColor];

    CGFloat h = [tm appRowHeight];
    CGFloat iconSize = (h <= 64.0) ? 46.0 : 56.0;
    CGFloat radius = [tm cornerRadiusForIconSize:iconSize];
    self.iconView.layer.cornerRadius = radius;

    if (tm.iconShadowEnabled) {
        self.iconShadowView.layer.shadowOpacity = (tm.designStyle == RBDesignStyleDarkMetal) ? 0.65 : 0.32;
        self.iconShadowView.layer.shadowRadius = 2.5;
        self.iconShadowView.layer.shadowOffset = CGSizeMake(0, 2);
    } else {
        self.iconShadowView.layer.shadowOpacity = 0.0;
    }

    if (tm.iconGlossEnabled) {
        self.glossView.hidden = NO;
        self.glossView.image = [tm glossOverlayImageForSize:CGSizeMake(iconSize, iconSize) cornerRadius:radius];
    } else {
        self.glossView.hidden = YES;
        self.glossView.image = nil;
    }

    CGSize badgeSize = CGSizeMake(80.0, 27.0);
    self.badgeBgView.image = [tm badgeBackgroundImageForSize:badgeSize];

    if (tm.buttonStyle == RBButtonStyleOutline) {
        self.badgeLabel.textColor = [tm accentUIColor];
        self.badgeLabel.shadowColor = nil;
    } else {
        self.badgeLabel.textColor = [UIColor whiteColor];
        self.badgeLabel.shadowColor = (tm.buttonStyle == RBButtonStyleGlossyIOS6)
            ? [UIColor colorWithWhite:0.0 alpha:0.45]
            : nil;
        self.badgeLabel.shadowOffset = CGSizeMake(0, -1);
    }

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
    CGFloat textW = badgeX - textX - 8.0;

    self.iconShadowView.frame = CGRectMake(14.0, iconY, iconSize, iconSize);
    self.iconView.frame = self.iconShadowView.bounds;
    self.glossView.frame = self.iconView.bounds;
    if (tm.iconShadowEnabled) {
        self.iconShadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.iconShadowView.bounds
                                                                          cornerRadius:[tm cornerRadiusForIconSize:iconSize]].CGPath;
    } else {
        self.iconShadowView.layer.shadowPath = nil;
    }

    self.badgeBgView.frame = CGRectMake(badgeX, badgeY, badgeW, badgeH);
    self.badgeLabel.frame = CGRectMake(badgeX + 2.0, badgeY, badgeW - 4.0, badgeH);

    self.titleLabel.font = [UIFont boldSystemFontOfSize:(h <= 64.0) ? 14.0 : 15.0];
    self.subtitleLabel.font = [UIFont systemFontOfSize:(h <= 64.0) ? 11.5 : 12.5];
    self.titleLabel.frame = CGRectMake(textX, iconY + (h <= 64.0 ? 5.0 : 8.0), MAX(40.0, textW), 20.0);
    self.subtitleLabel.frame = CGRectMake(textX, iconY + (h <= 64.0 ? 25.0 : 30.0), MAX(40.0, textW), 18.0);
}

@end
