#import "RBAppCell.h"
#import <QuartzCore/QuartzCore.h>

@implementation RBAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.iconView = [[UIImageView alloc] initWithFrame:CGRectMake(14, 10, 56, 56)];
        self.iconView.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1.0];
        self.iconView.contentMode = UIViewContentModeScaleAspectFill;
        self.iconView.layer.cornerRadius = 12.0;
        self.iconView.layer.masksToBounds = YES;
        self.iconView.layer.borderWidth = 0.5;
        self.iconView.layer.borderColor = [UIColor colorWithWhite:0.78 alpha:1.0].CGColor;
        [self.contentView addSubview:self.iconView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
        self.titleLabel.textColor = [UIColor blackColor];
        [self.contentView addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.subtitleLabel.font = [UIFont systemFontOfSize:12.5];
        self.subtitleLabel.textColor = [UIColor grayColor];
        [self.contentView addSubview:self.subtitleLabel];

        UIColor *iosBlue = [UIColor colorWithRed:0.0 green:0.48 blue:1.0 alpha:1.0];
        self.badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.badgeLabel.text = @"ВЕРСИИ";
        self.badgeLabel.font = [UIFont boldSystemFontOfSize:11.5];
        self.badgeLabel.textAlignment = NSTextAlignmentCenter;
        self.badgeLabel.textColor = iosBlue;
        self.badgeLabel.layer.cornerRadius = 4.0;
        self.badgeLabel.layer.borderWidth = 1.0;
        self.badgeLabel.layer.borderColor = iosBlue.CGColor;
        [self.contentView addSubview:self.badgeLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat textX = 82.0;
    CGFloat textW = w - textX - 90.0;

    self.iconView.frame = CGRectMake(14, 10, 56, 56);
    self.badgeLabel.frame = CGRectMake(w - 80, 24, 66, 28);
    self.titleLabel.frame = CGRectMake(textX, 17, textW, 20);
    self.subtitleLabel.frame = CGRectMake(textX, 39, textW, 18);
}

@end
