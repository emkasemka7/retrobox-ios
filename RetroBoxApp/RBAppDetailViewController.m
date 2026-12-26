#import "RBAppDetailViewController.h"
#import "RBArchiveClient.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"
#import <QuartzCore/QuartzCore.h>

@interface RBAppDetailViewController ()
@property (nonatomic, strong) NSDictionary *appInfo;
@property (nonatomic, strong) NSArray *versions;
@property (nonatomic, strong) NSArray *singleReleases;
@property (nonatomic, strong) NSArray *collectionMatches;
@property (nonatomic, assign) BOOL isLoading;
@property (nonatomic, strong) UIView *headerContainer;
@property (nonatomic, strong) UIImageView *headerIcon;
@property (nonatomic, strong) UIImageView *headerGloss;
@property (nonatomic, strong) UILabel *headerTitle;
@property (nonatomic, strong) UILabel *headerDev;
@end

@implementation RBAppDetailViewController

- (instancetype)initWithAppInfo:(NSDictionary *)info {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _appInfo = info;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.appInfo[@"name"] ?: @"Приложение";
    [self setupHeader];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyTheme];
    [self loadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupHeader {
    CGFloat w = self.view.bounds.size.width;
    self.headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 108)];
    self.headerContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerContainer.backgroundColor = [UIColor clearColor];

    self.headerIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16, 16, 74, 74)];
    self.headerIcon.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    self.headerIcon.contentMode = UIViewContentModeScaleAspectFill;
    self.headerIcon.layer.masksToBounds = YES;
    self.headerIcon.layer.borderWidth = 0.5;
    self.headerIcon.layer.borderColor = [UIColor colorWithWhite:0.70 alpha:0.8].CGColor;
    self.headerIcon.image = [[RBThemeManager sharedManager] appIconPlaceholder];
    [self.headerContainer addSubview:self.headerIcon];

    self.headerGloss = [[UIImageView alloc] initWithFrame:self.headerIcon.bounds];
    self.headerGloss.userInteractionEnabled = NO;
    [self.headerIcon addSubview:self.headerGloss];

    self.headerTitle = [[UILabel alloc] initWithFrame:CGRectMake(104, 22, w - 120, 26)];
    self.headerTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerTitle.font = [UIFont boldSystemFontOfSize:18.0];
    self.headerTitle.backgroundColor = [UIColor clearColor];
    self.headerTitle.text = self.appInfo[@"name"] ?: @"";
    [self.headerContainer addSubview:self.headerTitle];

    self.headerDev = [[UILabel alloc] initWithFrame:CGRectMake(104, 50, w - 120, 20)];
    self.headerDev.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerDev.font = [UIFont systemFontOfSize:13.5];
    self.headerDev.backgroundColor = [UIColor clearColor];
    self.headerDev.text = self.appInfo[@"developer"] ?: @"Архив iOS";
    [self.headerContainer addSubview:self.headerDev];

    self.tableView.tableHeaderView = self.headerContainer;

    NSString *iconQuery = self.appInfo[@"itunesQuery"] ?: self.appInfo[@"name"];
    [[RBArchiveClient sharedClient] fetchIconForAppName:iconQuery
                                              archiveId:self.appInfo[@"archiveId"]
                                             completion:^(UIImage *image) {
        if (image) {
            self.headerIcon.image = image;
        }
    }];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];

    CGFloat r = [tm cornerRadiusForIconSize:74.0];
    self.headerIcon.layer.cornerRadius = r;
    if (tm.iconGlossEnabled) {
        self.headerGloss.hidden = NO;
        self.headerGloss.image = [tm glossOverlayImageForSize:CGSizeMake(74, 74) cornerRadius:r];
    } else {
        self.headerGloss.hidden = YES;
        self.headerGloss.image = nil;
    }

    if ([tm isDarkStyle]) {
        self.headerTitle.textColor = [UIColor colorWithWhite:0.96 alpha:1.0];
        self.headerDev.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    } else {
        self.headerTitle.textColor = [tm primaryTextColor];
        self.headerDev.textColor = [tm secondaryTextColor];
    }
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (NSString *)parseVersionFromFilename:(NSString *)filename {
    if (!filename) return nil;
    NSRegularExpression *rx = [NSRegularExpression regularExpressionWithPattern:@"(?:^|[^0-9])v?(\\d+(?:\\.\\d+){1,3})(?:[^0-9]|$)"
                                                                        options:NSRegularExpressionCaseInsensitive
                                                                          error:nil];
    NSTextCheckingResult *m = [rx firstMatchInString:filename options:0 range:NSMakeRange(0, filename.length)];
    if (m && m.numberOfRanges > 1) {
        return [filename substringWithRange:[m rangeAtIndex:1]];
    }
    return nil;
}

- (void)loadData {
    self.isLoading = YES;
    [self.tableView reloadData];

    NSString *archiveId = self.appInfo[@"archiveId"];
    if (archiveId.length > 0) {
        [[RBArchiveClient sharedClient] fetchVersionsForIdentifier:archiveId
                                                        completion:^(NSArray *versions, NSError *error) {
            self.isLoading = NO;
            NSMutableArray *enriched = [NSMutableArray array];
            for (NSDictionary *v in (versions ?: @[])) {
                NSMutableDictionary *d = [v mutableCopy];
                NSString *parsed = [self parseVersionFromFilename:v[@"filename"]];
                if (parsed.length > 0) {
                    d[@"parsedVersion"] = parsed;
                }
                [enriched addObject:d];
            }
            [enriched sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                NSString *va = a[@"parsedVersion"];
                NSString *vb = b[@"parsedVersion"];
                if (va && vb) {
                    return [va compare:vb options:NSNumericSearch];
                }
                if (va) return NSOrderedAscending;
                if (vb) return NSOrderedDescending;
                return [(a[@"filename"] ?: @"") localizedCaseInsensitiveCompare:(b[@"filename"] ?: @"")];
            }];
            self.versions = enriched;
            [self.tableView reloadData];
        }];
    } else {
        NSString *query = self.appInfo[@"searchQuery"] ?: self.appInfo[@"name"];
        [[RBArchiveClient sharedClient] searchArchiveWithQuery:query
                                                    completion:^(NSArray *items, NSError *error) {
            self.isLoading = NO;
            NSMutableArray *singles = [NSMutableArray array];
            NSMutableArray *cols = [NSMutableArray array];
            for (NSDictionary *doc in (items ?: @[])) {
                if ([[RBArchiveClient sharedClient] isCollectionItem:doc]) {
                    [cols addObject:doc];
                } else {
                    [singles addObject:doc];
                }
            }
            self.singleReleases = singles;
            self.collectionMatches = cols;
            [self.tableView reloadData];
        }];
    }
}

- (NSArray *)activeSearchSections {
    NSMutableArray *secs = [NSMutableArray array];
    if (self.singleReleases.count > 0) {
        [secs addObject:@{@"title": @"Версии приложения", @"items": self.singleReleases}];
    }
    if (self.collectionMatches.count > 0) {
        [secs addObject:@{@"title": @"В составе коллекций", @"items": self.collectionMatches}];
    }
    return secs;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.appInfo[@"archiveId"] || self.isLoading) {
        return 1;
    }
    NSArray *secs = [self activeSearchSections];
    return MAX(1, (NSInteger)secs.count);
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (self.appInfo[@"archiveId"]) {
        return @"Доступные версии (.ipa)";
    }
    if (self.isLoading) {
        return @"Поиск сборок";
    }
    NSArray *secs = [self activeSearchSections];
    if (section < (NSInteger)secs.count) {
        return secs[section][@"title"];
    }
    return @"Найденные сборки";
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return [self sectionTitleForSection:section];
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 30.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[RBThemeManager sharedManager] sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                                           tableWidth:tableView.bounds.size.width];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isLoading) {
        return 1;
    }
    if (self.appInfo[@"archiveId"]) {
        return MAX(1, (NSInteger)self.versions.count);
    }
    NSArray *secs = [self activeSearchSections];
    if (secs.count == 0) {
        return 1;
    }
    NSArray *items = secs[section][@"items"];
    return items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    static NSString *cid = @"VerCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.selectedBackgroundView = [[UIView alloc] init];
    }
    cell.backgroundColor = [tm cellBackgroundColor];
    cell.selectedBackgroundView.backgroundColor = [tm cellSelectedColor];
    cell.textLabel.textColor = [tm primaryTextColor];
    cell.detailTextLabel.textColor = [tm secondaryTextColor];
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];

    if (self.isLoading) {
        cell.textLabel.text = @"Загрузка списка версий...";
        cell.detailTextLabel.text = nil;
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    if (self.appInfo[@"archiveId"]) {
        if (self.versions.count == 0) {
            cell.textLabel.text = @"IPA-файлы в этом элементе не найдены";
            cell.detailTextLabel.text = nil;
            cell.accessoryType = UITableViewCellAccessoryNone;
            return cell;
        }
        NSDictionary *ver = self.versions[indexPath.row];
        NSString *pv = ver[@"parsedVersion"];
        cell.textLabel.text = pv ? [NSString stringWithFormat:@"Версия %@ — %@", pv, ver[@"filename"]] : ver[@"filename"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"Скачать .ipa • %@", ver[@"size"]];
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    NSArray *secs = [self activeSearchSections];
    if (secs.count == 0) {
        cell.textLabel.text = @"Сборки не найдены";
        cell.detailTextLabel.text = @"Попробуйте поискать во вкладке «Поиск»";
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    NSDictionary *doc = secs[indexPath.section][@"items"][indexPath.row];
    cell.textLabel.text = doc[@"title"] ?: doc[@"identifier"];
    cell.detailTextLabel.text = doc[@"identifier"];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.isLoading) {
        return;
    }

    if (self.appInfo[@"archiveId"]) {
        if (indexPath.row >= (NSInteger)self.versions.count) {
            return;
        }
        NSDictionary *ver = self.versions[indexPath.row];
        [[RBDownloadManager sharedManager] startDownloadWithTitle:ver[@"filename"]
                                                        urlString:ver[@"download_url"]];
        self.tabBarController.selectedIndex = 2;
        return;
    }

    NSArray *secs = [self activeSearchSections];
    if (secs.count == 0) {
        return;
    }
    NSDictionary *doc = secs[indexPath.section][@"items"][indexPath.row];
    NSDictionary *nextInfo = @{
        @"name": doc[@"title"] ?: doc[@"identifier"],
        @"developer": doc[@"creator"] ?: @"Internet Archive",
        @"itunesQuery": self.appInfo[@"itunesQuery"] ?: (doc[@"title"] ?: @""),
        @"archiveId": doc[@"identifier"]
    };
    RBAppDetailViewController *vc = [[RBAppDetailViewController alloc] initWithAppInfo:nextInfo];
    [self.navigationController pushViewController:vc animated:YES];
}

@end
