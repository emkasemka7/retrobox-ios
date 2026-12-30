#import "RBAppDetailViewController.h"
#import "RBArchiveClient.h"
#import "RBDownloadManager.h"
#import "RBInstaller.h"
#import "RBThemeManager.h"
#import "RBStoreData.h"
#import <QuartzCore/QuartzCore.h>

@interface RBAppDetailViewController () <UIAlertViewDelegate>
@property (nonatomic, strong) NSDictionary *appInfo;
@property (nonatomic, strong) NSArray *versions;
@property (nonatomic, strong) NSDictionary *recommendedVersion;
@property (nonatomic, strong) NSArray *singleReleases;
@property (nonatomic, strong) NSArray *collectionMatches;
@property (nonatomic, assign) BOOL isLoading;
@property (nonatomic, strong) NSString *installedBundleId;
@property (nonatomic, strong) NSDictionary *pendingDownloadVersion;

@property (nonatomic, strong) UIView *headerContainer;
@property (nonatomic, strong) UIImageView *headerIcon;
@property (nonatomic, strong) UIImageView *headerGloss;
@property (nonatomic, strong) UILabel *headerTitle;
@property (nonatomic, strong) UILabel *headerDev;
@property (nonatomic, strong) UIButton *heroButton;
@property (nonatomic, strong) UILabel *heroSubtitle;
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
[self updateFavoriteButton];
    NSString *bid = nil;
    if ([RBInstaller isAppInstalledWithName:self.appInfo[@"name"] bundleIdOut:&bid]) {
        self.installedBundleId = bid;
    }
    [self setupHeader];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyTheme];
    [self loadData];
}

- (void)updateFavoriteButton {
    NSString *name = self.appInfo[@"name"];
    BOOL fav = [RBStoreData isFavoriteApp:name];
    UIBarButtonItem *item = [[UIBarButtonItem alloc]
        initWithTitle:(fav ? @"★" : @"☆")
                style:UIBarButtonItemStylePlain
               target:self
               action:@selector(toggleFavoriteTap)];
    self.navigationItem.rightBarButtonItem = item;
}

- (void)toggleFavoriteTap {
    NSString *name = self.appInfo[@"name"];
    if (name.length == 0) return;
    [RBStoreData toggleFavoriteApp:name];
    [self updateFavoriteButton];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.tableView.bounds.size.width;
    if (w > 0 && self.headerContainer && fabs(self.headerContainer.frame.size.width - w) > 0.5) {
        CGRect hf = self.headerContainer.frame;
        hf.size.width = w;
        self.headerContainer.frame = hf;
        self.headerTitle.frame = CGRectMake(100, 18, MAX(80.0, w - 114), 24);
        self.headerDev.frame = CGRectMake(100, 44, MAX(80.0, w - 114), 18);
        self.heroButton.frame = CGRectMake(16, 98, MAX(120.0, w - 32), 34);
        self.heroSubtitle.frame = CGRectMake(16, 134, MAX(120.0, w - 32), 16);
        self.tableView.tableHeaderView = self.headerContainer;
    }
}

- (void)setupHeader {
    CGFloat w = self.view.bounds.size.width;
    self.headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 152)];
    self.headerContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerContainer.backgroundColor = [UIColor clearColor];

    self.headerIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16, 14, 72, 72)];
    self.headerIcon.backgroundColor = [UIColor colorWithWhite:0.90 alpha:1.0];
    self.headerIcon.contentMode = UIViewContentModeScaleAspectFill;
    self.headerIcon.layer.masksToBounds = YES;
    self.headerIcon.image = [[RBThemeManager sharedManager] appIconPlaceholder];
    [self.headerContainer addSubview:self.headerIcon];

    self.headerGloss = [[UIImageView alloc] initWithFrame:self.headerIcon.bounds];
    self.headerGloss.userInteractionEnabled = NO;
    [self.headerIcon addSubview:self.headerGloss];

    self.headerTitle = [[UILabel alloc] initWithFrame:CGRectMake(100, 18, w - 114, 24)];
    self.headerTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerTitle.font = [UIFont boldSystemFontOfSize:17.5];
    self.headerTitle.backgroundColor = [UIColor clearColor];
    self.headerTitle.text = self.appInfo[@"name"] ?: @"";
    [self.headerContainer addSubview:self.headerTitle];

    self.headerDev = [[UILabel alloc] initWithFrame:CGRectMake(100, 44, w - 114, 18)];
    self.headerDev.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerDev.font = [UIFont systemFontOfSize:13.0];
    self.headerDev.backgroundColor = [UIColor clearColor];
    self.headerDev.text = self.appInfo[@"developer"] ?: @"RetroBox";
    [self.headerContainer addSubview:self.headerDev];

    self.heroButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.heroButton.frame = CGRectMake(16, 98, w - 32, 34);
    self.heroButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.heroButton.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    [self.heroButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.heroButton addTarget:self action:@selector(heroButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.headerContainer addSubview:self.heroButton];

    self.heroSubtitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 134, w - 32, 16)];
    self.heroSubtitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.heroSubtitle.font = [UIFont systemFontOfSize:11.0];
    self.heroSubtitle.textAlignment = NSTextAlignmentCenter;
    self.heroSubtitle.backgroundColor = [UIColor clearColor];
    [self.headerContainer addSubview:self.heroSubtitle];

    self.tableView.tableHeaderView = self.headerContainer;
    [self updateHeroButton];

    NSString *iconQuery = self.appInfo[@"itunesQuery"] ?: self.appInfo[@"name"];
    [[RBArchiveClient sharedClient] fetchIconForAppName:iconQuery
                                              archiveId:self.appInfo[@"archiveId"]
                                             completion:^(UIImage *image) {
        if (image) self.headerIcon.image = image;
    }];
}

- (void)updateHeroButton {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    if (self.installedBundleId.length > 0) {
        [self.heroButton setTitle:@"Открыть" forState:UIControlStateNormal];
        [self.heroButton setBackgroundImage:[tm openButtonImage] forState:UIControlStateNormal];
        self.heroButton.enabled = YES;
        self.heroSubtitle.text = @"Установлено на устройстве";
    } else if (self.recommendedVersion) {
        [self.heroButton setTitle:@"Установить" forState:UIControlStateNormal];
        [self.heroButton setBackgroundImage:[tm installButtonImage] forState:UIControlStateNormal];
        self.heroButton.enabled = YES;
        NSString *v = self.recommendedVersion[@"parsedVersion"] ?: self.recommendedVersion[@"v"] ?: @"1.0";
        NSString *sz = self.recommendedVersion[@"size"] ?: @"";
        self.heroSubtitle.text = [NSString stringWithFormat:@"Рекомендуемая версия %@ • %@ • Подходит для вашей iOS", v, sz];
    } else {
        [self.heroButton setTitle:(self.isLoading ? @"Подбор версии..." : @"Выбрать версию") forState:UIControlStateNormal];
        [self.heroButton setBackgroundImage:[tm versionsButtonImage] forState:UIControlStateNormal];
        self.heroButton.enabled = NO;
        self.heroSubtitle.text = @"";
    }
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    self.headerIcon.layer.cornerRadius = [tm cornerRadiusForIconSize:72.0];
    if (tm.iconGlossEnabled) {
        self.headerGloss.hidden = NO;
        self.headerGloss.image = [tm glossOverlayImage];
    } else {
        self.headerGloss.hidden = YES;
    }
    self.headerTitle.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.96 alpha:1.0] : [tm primaryTextColor];
    self.headerDev.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.78 alpha:1.0] : [tm secondaryTextColor];
    self.heroSubtitle.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.82 alpha:1.0] : [tm secondaryTextColor];
    [self updateHeroButton];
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
    if (m && m.numberOfRanges > 1) return [filename substringWithRange:[m rangeAtIndex:1]];
    return nil;
}

- (void)loadData {
    self.isLoading = YES;
    [self updateHeroButton];
    [self.tableView reloadData];

    // 1. Direct local catalog versions if provided
    NSArray *localVers = self.appInfo[@"localVersions"];
    if (localVers.count > 0) {
        NSMutableArray *norm = [NSMutableArray array];
        for (NSDictionary *v in localVers) {
            [norm addObject:@{
                @"filename": [NSString stringWithFormat:@"%@ %@", self.appInfo[@"name"] ?: @"App", v[@"v"] ?: @""],
                @"v": v[@"v"] ?: @"1.0",
                @"parsedVersion": v[@"v"] ?: @"1.0",
                @"size": v[@"size"] ?: @"",
                @"ios": v[@"ios"] ?: @"",
                @"download_url": v[@"url"] ?: @""
            }];
        }
        self.versions = norm;
        self.recommendedVersion = [[RBArchiveClient sharedClient] bestVersionForApp:self.appInfo
                                                                           versions:norm
                                                                          deviceIOS:[[UIDevice currentDevice] systemVersion]];
        self.isLoading = NO;
        [self updateHeroButton];
        [self.tableView reloadData];
        return;
    }

    // 2. Direct archiveId versions
    NSString *archiveId = self.appInfo[@"archiveId"];
    if (archiveId.length > 0) {
        [[RBArchiveClient sharedClient] fetchVersionsForIdentifier:archiveId
                                                        completion:^(NSArray *versions, NSError *error) {
            self.isLoading = NO;
            NSMutableArray *enriched = [NSMutableArray array];
            for (NSDictionary *v in (versions ?: @[])) {
                NSMutableDictionary *d = [v mutableCopy];
                NSString *pv = [self parseVersionFromFilename:v[@"filename"]];
                if (pv.length > 0) d[@"parsedVersion"] = pv;
                [enriched addObject:d];
            }
            [enriched sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                NSString *va = a[@"parsedVersion"];
                NSString *vb = b[@"parsedVersion"];
                if (va && vb) return [va compare:vb options:NSNumericSearch];
                return va ? NSOrderedAscending : (vb ? NSOrderedDescending : NSOrderedSame);
            }];
            self.versions = enriched;
            self.recommendedVersion = [[RBArchiveClient sharedClient] bestVersionForApp:self.appInfo
                                                                               versions:enriched
                                                                              deviceIOS:[[UIDevice currentDevice] systemVersion]];
            [self updateHeroButton];
            [self.tableView reloadData];
        }];
        return;
    }

    // 3. Local catalog hit first, then fallback search
    NSArray *hits = [[RBArchiveClient sharedClient] searchLocalCatalogWithQuery:self.appInfo[@"searchQuery"] ?: self.appInfo[@"name"]];
    if (hits.count > 0 && [hits[0][@"versions"] count] > 0) {
        NSMutableArray *norm = [NSMutableArray array];
        for (NSDictionary *v in hits[0][@"versions"]) {
            [norm addObject:@{
                @"filename": [NSString stringWithFormat:@"%@ %@", self.appInfo[@"name"] ?: @"App", v[@"v"] ?: @""],
                @"v": v[@"v"] ?: @"1.0",
                @"parsedVersion": v[@"v"] ?: @"1.0",
                @"size": v[@"size"] ?: @"",
                @"ios": v[@"ios"] ?: @"",
                @"download_url": v[@"url"] ?: @""
            }];
        }
        self.versions = norm;
        self.recommendedVersion = [[RBArchiveClient sharedClient] bestVersionForApp:self.appInfo
                                                                           versions:norm
                                                                          deviceIOS:[[UIDevice currentDevice] systemVersion]];
        self.isLoading = NO;
        [self updateHeroButton];
        [self.tableView reloadData];
        return;
    }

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
        [self updateHeroButton];
        [self.tableView reloadData];
    }];
}

- (void)heroButtonTapped {
    if (self.installedBundleId.length > 0) {
        [RBInstaller openAppWithBundleId:self.installedBundleId];
        return;
    }
    if (self.recommendedVersion) {
        [self requestInstallVersion:self.recommendedVersion];
    }
}

- (void)requestInstallVersion:(NSDictionary *)ver {
    NSString *url = ver[@"download_url"] ?: ver[@"url"];
    if (url.length == 0) return;

    if (![[RBArchiveClient sharedClient] isAppSyncInstalled]) {
        self.pendingDownloadVersion = ver;
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Нужен AppSync Unified"
                                                    message:@"AppSync Unified не найден. Без него неподписанные .ipa могут не установиться."
                                                   delegate:self
                                          cancelButtonTitle:@"Отмена"
                                          otherButtonTitles:@"Открыть Твики", @"Всё равно скачать", nil];
        [a show];
        return;
    }
    [self enqueueVersion:ver];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 1) {
        if (![RBThemeManager sharedManager].childModeEnabled) {
            self.tabBarController.selectedIndex = 2;
        }
    } else if (buttonIndex == 2 && self.pendingDownloadVersion) {
        [self enqueueVersion:self.pendingDownloadVersion];
    }
    self.pendingDownloadVersion = nil;
}

- (void)enqueueVersion:(NSDictionary *)ver {
    NSString *url = ver[@"download_url"] ?: ver[@"url"];
    NSString *title = self.appInfo[@"name"] ?: ver[@"filename"];
    [[RBDownloadManager sharedManager] enqueueDownloadWithTitle:title urlString:url isDeb:NO];
    self.tabBarController.selectedIndex = [RBThemeManager sharedManager].childModeEnabled ? 1 : 3;
}

- (NSArray *)activeSearchSections {
    NSMutableArray *secs = [NSMutableArray array];
    if (self.singleReleases.count > 0) [secs addObject:@{@"title": @"Версии приложения", @"items": self.singleReleases}];
    if (self.collectionMatches.count > 0) [secs addObject:@{@"title": @"В составе коллекций", @"items": self.collectionMatches}];
    return secs;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.versions.count > 0 || self.appInfo[@"archiveId"] || self.isLoading) return 1;
    return MAX(1, (NSInteger)[self activeSearchSections].count);
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (self.versions.count > 0 || self.appInfo[@"archiveId"]) return @"Другие версии";
    if (self.isLoading) return @"Подбор версий";
    NSArray *secs = [self activeSearchSections];
    if (section < (NSInteger)secs.count) return secs[section][@"title"];
    return @"Найденные сборки";
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 30.0; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[RBThemeManager sharedManager] sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                                           tableWidth:tableView.bounds.size.width];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isLoading) return 1;
    if (self.versions.count > 0) return self.versions.count;
    if (self.appInfo[@"archiveId"]) return 1;
    NSArray *secs = [self activeSearchSections];
    return (secs.count == 0) ? 1 : [secs[section][@"items"] count];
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
        cell.textLabel.text = @"Подбор доступных версий...";
        cell.detailTextLabel.text = nil;
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    if (self.versions.count > 0) {
        NSDictionary *ver = self.versions[indexPath.row];
        NSString *pv = ver[@"parsedVersion"] ?: ver[@"v"] ?: @"1.0";
        cell.textLabel.text = [NSString stringWithFormat:@"Версия %@", pv];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • Нажмите для установки", ver[@"size"] ?: @""];
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    if (self.appInfo[@"archiveId"]) {
        cell.textLabel.text = @"Совместимые .ipa версии не найдены";
        cell.detailTextLabel.text = nil;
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
    cell.textLabel.text = doc[@"title"] ?: @"Сборка";
    cell.detailTextLabel.text = @"Нажмите для просмотра версий";
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.isLoading) return;
    if (self.versions.count > 0) {
        [self requestInstallVersion:self.versions[indexPath.row]];
        return;
    }
    NSArray *secs = [self activeSearchSections];
    if (secs.count == 0) return;
    NSDictionary *doc = secs[indexPath.section][@"items"][indexPath.row];
    NSDictionary *nextInfo = @{
        @"name": doc[@"title"] ?: @"Приложение",
        @"developer": doc[@"creator"] ?: @"RetroBox",
        @"itunesQuery": self.appInfo[@"itunesQuery"] ?: (doc[@"title"] ?: @""),
        @"archiveId": doc[@"identifier"] ?: @""
    };
    RBAppDetailViewController *vc = [[RBAppDetailViewController alloc] initWithAppInfo:nextInfo];
    [self.navigationController pushViewController:vc animated:YES];
}

@end
