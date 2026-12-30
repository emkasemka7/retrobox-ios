#import "RBFeaturedViewController.h"
#import "RBStoreData.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"
#import "RBInstaller.h"

@interface RBSectionHeaderView : UICollectionReusableView
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *installAllBtn;
@property (nonatomic, assign) NSInteger sectionIndex;
@end

@implementation RBSectionHeaderView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:13.5];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:self.titleLabel];

        self.installAllBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        self.installAllBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        [self.installAllBtn setTitle:@"Установить всё" forState:UIControlStateNormal];
        [self.installAllBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [self.installAllBtn setBackgroundImage:[[RBThemeManager sharedManager] installButtonImage] forState:UIControlStateNormal];
        [self addSubview:self.installAllBtn];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    BOOL showBtn = !self.installAllBtn.hidden;
    CGFloat bw = showBtn ? 104.0 : 0.0;
    self.installAllBtn.frame = CGRectMake(w - bw - 10.0, 5.0, bw, 24.0);
    self.titleLabel.frame = CGRectMake(12.0, 6.0, w - 24.0 - (showBtn ? bw + 8.0 : 0.0), 22.0);
}
@end

@interface RBFeaturedViewController ()
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UISegmentedControl *filterControl;
@property (nonatomic, strong) NSArray *collections;
@property (nonatomic, strong) NSArray *flatApps;
@property (nonatomic, strong) NSArray *displayCollections;
@property (nonatomic, strong) NSArray *displayFlatApps;
@property (nonatomic, assign) NSInteger pendingInstallSection;
@end

@implementation RBFeaturedViewController

- (instancetype)initWithStyle:(UITableViewStyle)style {
    return [super init];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Подборки";
    self.pendingInstallSection = -1;

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Коллекции", @"Приложения"]];
    self.modeControl.selectedSegmentIndex = 0;
    [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.modeControl;

    CGFloat barH = 36.0;
    self.filterControl = [[UISegmentedControl alloc] initWithItems:@[@"Все", @"Установленные", @"Не уст."]];
    self.filterControl.selectedSegmentIndex = 0;
    self.filterControl.frame = CGRectMake(10.0, 4.0, self.view.bounds.size.width - 20.0, 28.0);
    self.filterControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.filterControl addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.filterControl];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 8.0;
    layout.minimumLineSpacing = 10.0;
    layout.sectionInset = UIEdgeInsetsMake(6, 10, 12, 10);

    CGRect colFrame = self.view.bounds;
    colFrame.origin.y = barH;
    colFrame.size.height -= barH;
    self.collectionView = [[UICollectionView alloc] initWithFrame:colFrame collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[RBAppGridCell class] forCellWithReuseIdentifier:@"GridCell"];
    [self.collectionView registerClass:[RBSectionHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
                   withReuseIdentifier:@"SecHeader"];
    [self.view addSubview:self.collectionView];

    [RBInstaller refreshInstalledAppsCache];
    [self reloadCatalogData];
    [[RBArchiveClient sharedClient] loadCatalogWithForceRefresh:NO completion:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(childModeChanged)
                                                 name:RBChildModeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(favoritesDidChange)
                                                 name:RBFavoritesDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(appDidBecomeActive)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    [self applyTheme];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [RBInstaller refreshInstalledAppsCache];
    [self rebuildDisplayData];
    [self.collectionView reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)appMatchesFilter:(NSDictionary *)app {
    NSInteger f = self.filterControl ? self.filterControl.selectedSegmentIndex : 0;
    if (f == 0) return YES;
    NSString *name = app[@"name"];
    BOOL installed = ([RBInstaller installedBundleIdForAppName:name].length > 0);
    return (f == 1) ? installed : !installed;
}

- (void)rebuildDisplayData {
    NSMutableArray *dispCols = [NSMutableArray array];

    NSArray *favNames = [RBStoreData allFavoriteAppNames];
    if (favNames.count > 0) {
        NSMutableSet *favSet = [NSMutableSet set];
        for (NSString *fn in favNames) {
            if (fn.length > 0) {
                [favSet addObject:[fn lowercaseString]];
            }
        }
        NSMutableArray *favApps = [NSMutableArray array];
        for (NSDictionary *app in self.flatApps) {
            NSString *k = [(app[@"name"] ?: @"") lowercaseString];
            if ([favSet containsObject:k] && [self appMatchesFilter:app]) {
                [favApps addObject:app];
            }
        }
        if (favApps.count > 0) {
            [dispCols addObject:@{@"title": @"Избранное", @"apps": favApps}];
        }
    }

    for (NSDictionary *col in self.collections) {
        NSMutableArray *filtered = [NSMutableArray array];
        for (NSDictionary *app in col[@"apps"]) {
            if ([self appMatchesFilter:app]) {
                [filtered addObject:app];
            }
        }
        if (filtered.count > 0) {
            NSMutableDictionary *copy = [col mutableCopy];
            copy[@"apps"] = filtered;
            [dispCols addObject:copy];
        }
    }
    self.displayCollections = dispCols;

    NSMutableArray *dispFlat = [NSMutableArray array];
    for (NSDictionary *app in self.flatApps) {
        if ([self appMatchesFilter:app]) {
            [dispFlat addObject:app];
        }
    }
    self.displayFlatApps = dispFlat;
}

- (void)reloadCatalogData {
    BOOL child = [RBThemeManager sharedManager].childModeEnabled;
    self.collections = [RBStoreData collectionsForChildMode:child];

    NSMutableSet *seen = [NSMutableSet set];
    NSMutableArray *flat = [NSMutableArray array];
    for (NSDictionary *col in self.collections) {
        for (NSDictionary *app in col[@"apps"]) {
            NSString *k = [(app[@"name"] ?: @"") lowercaseString];
            if (k.length > 0 && ![seen containsObject:k]) {
                [seen addObject:k];
                [flat addObject:app];
            }
        }
    }
    [flat sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [(a[@"name"] ?: @"") localizedCaseInsensitiveCompare:(b[@"name"] ?: @"")];
    }];
    self.flatApps = flat;
    [self rebuildDisplayData];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToCollectionView:self.collectionView];
    self.view.backgroundColor = self.collectionView.backgroundColor;
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSegmentedControl:self.modeControl];
    [tm applyToSegmentedControl:self.filterControl];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.collectionView reloadData];
}

- (void)childModeChanged {
    [self reloadCatalogData];
    [self.collectionView reloadData];
}

- (void)favoritesDidChange {
    [self rebuildDisplayData];
    [self.collectionView reloadData];
}

- (void)appDidBecomeActive {
    [RBInstaller refreshInstalledAppsCache];
    [self rebuildDisplayData];
    [self.collectionView reloadData];
}

- (void)filterChanged {
    [self rebuildDisplayData];
    [self.collectionView reloadData];
}

- (void)modeChanged {
    [self.collectionView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation duration:(NSTimeInterval)duration {
    [super willAnimateRotationToInterfaceOrientation:toInterfaceOrientation duration:duration];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)fromInterfaceOrientation {
    [super didRotateFromInterfaceOrientation:fromInterfaceOrientation];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)installAllTap:(UIButton *)btn {
    NSInteger sec = btn.tag;
    if (sec < 0 || sec >= (NSInteger)self.displayCollections.count) return;
    self.pendingInstallSection = sec;
    NSDictionary *col = self.displayCollections[sec];
    NSArray *apps = col[@"apps"];
    UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Установить всё"
                                                message:[NSString stringWithFormat:@"Добавить %lu игр(ы) из подборки «%@» в очередь загрузки?", (unsigned long)apps.count, col[@"title"]]
                                               delegate:self
                                      cancelButtonTitle:@"Отмена"
                                      otherButtonTitles:@"Добавить", nil];
    [a show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex != 1 || self.pendingInstallSection < 0 || self.pendingInstallSection >= (NSInteger)self.displayCollections.count) {
        return;
    }
    NSArray *apps = self.displayCollections[self.pendingInstallSection][@"apps"];
    NSMutableArray *batch = [NSMutableArray array];
    for (NSDictionary *app in apps) {
        NSArray *hits = [[RBArchiveClient sharedClient] searchLocalCatalogWithQuery:app[@"searchQuery"] ?: app[@"name"]];
        if (hits.count > 0) {
            NSArray *vers = hits[0][@"versions"];
            NSDictionary *best = [[RBArchiveClient sharedClient] bestVersionForApp:app
                                                                          versions:vers
                                                                         deviceIOS:[[UIDevice currentDevice] systemVersion]];
            if (best[@"url"]) {
                [batch addObject:@{@"title": app[@"name"] ?: @"Приложение", @"url": best[@"url"]}];
            }
        }
    }
    if (batch.count > 0) {
        [[RBDownloadManager sharedManager] enqueueBatchItems:batch];
        self.tabBarController.selectedIndex = ([RBThemeManager sharedManager].childModeEnabled) ? 1 : 3;
    } else {
        UIAlertView *info = [[UIAlertView alloc] initWithTitle:@"Каталог обновляется"
                                                       message:@"Попробуйте снова через несколько секунд или откройте игру для выбора версии."
                                                      delegate:nil
                                             cancelButtonTitle:@"OK"
                                             otherButtonTitles:nil];
        [info show];
    }
}

#pragma mark - UICollectionView

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return (self.modeControl.selectedSegmentIndex == 1) ? 1 : self.displayCollections.count;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (self.modeControl.selectedSegmentIndex == 1) {
        return self.displayFlatApps.count;
    }
    NSArray *apps = self.displayCollections[section][@"apps"];
    return apps.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = collectionView.bounds.size.width;
    BOOL isPad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
    BOOL landscape = (w > collectionView.bounds.size.height);
    NSInteger cols = isPad ? (landscape ? 4 : 3) : (landscape ? 3 : 2);
    CGFloat spacing = 8.0;
    CGFloat insets = 20.0;
    CGFloat cw = floorf((w - insets - spacing * (cols - 1)) / cols);
    return CGSizeMake(MAX(120.0, cw), 166.0);
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
referenceSizeForHeaderInSection:(NSInteger)section {
    return CGSizeMake(collectionView.bounds.size.width, 34.0);
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)indexPath {
    RBSectionHeaderView *hdr = [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                                                  withReuseIdentifier:@"SecHeader"
                                                                         forIndexPath:indexPath];
    RBThemeManager *tm = [RBThemeManager sharedManager];
    BOOL flat = (self.modeControl.selectedSegmentIndex == 1);
    hdr.titleLabel.text = flat
        ? [NSString stringWithFormat:@"Все приложения (%lu)", (unsigned long)self.displayFlatApps.count]
        : self.displayCollections[indexPath.section][@"title"];
    hdr.titleLabel.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.95 alpha:1.0] : [UIColor colorWithWhite:0.20 alpha:1.0];
    hdr.installAllBtn.hidden = flat;
    hdr.installAllBtn.tag = indexPath.section;
    [hdr.installAllBtn removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
    [hdr.installAllBtn addTarget:self action:@selector(installAllTap:) forControlEvents:UIControlEventTouchUpInside];
    return hdr;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    RBAppGridCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"GridCell" forIndexPath:indexPath];
    [cell applyThemeIfNeeded];

    BOOL flat = (self.modeControl.selectedSegmentIndex == 1);
    NSDictionary *col = flat ? nil : self.displayCollections[indexPath.section];
    NSDictionary *app = flat
        ? self.displayFlatApps[indexPath.item]
        : col[@"apps"][indexPath.item];
    NSString *name = app[@"name"];
    cell.representedName = name;
    cell.titleLabel.text = name;
    cell.subtitleLabel.text = app[@"developer"];
    BOOL installed = ([RBInstaller installedBundleIdForAppName:name].length > 0);
    [cell setBadgeText:(installed ? @"ОТКРЫТЬ" : @"ВЕРСИИ") installed:installed];

    NSMutableArray *tags = [NSMutableArray array];
    if ([RBStoreData isFavoriteApp:name]) {
        [tags addObject:@"★"];
    }
    NSArray *hits = [[RBArchiveClient sharedClient] searchLocalCatalogWithQuery:(app[@"searchQuery"] ?: name)];
    if (hits.count > 0) {
        NSArray *vers = hits[0][@"versions"];
        NSDictionary *best = [[RBArchiveClient sharedClient] bestVersionForApp:app
                                                                      versions:vers
                                                                     deviceIOS:[[UIDevice currentDevice] systemVersion]];
        if (best) {
            NSString *sz = best[@"size"];
            if ([sz length] > 0) {
                [tags addObject:sz];
            }
            [tags addObject:@"iOS ✓"];
        }
    }
    if (col && [col[@"safeForKids"] boolValue]) {
        [tags addObject:@"Офлайн"];
    }
    NSString *haystack = [NSString stringWithFormat:@"%@ %@", name ?: @"", app[@"itunesQuery"] ?: @""];
    if ([haystack rangeOfString:@" HD" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [haystack rangeOfString:@"iPad" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        [tags addObject:@"iPad"];
    }
    cell.metaLabel.text = [tags componentsJoinedByString:@" • "];

    cell.iconView.image = [[RBThemeManager sharedManager] appIconPlaceholder];

    [[RBArchiveClient sharedClient] fetchIconForAppName:(app[@"itunesQuery"] ?: name)
                                              archiveId:nil
                                             completion:^(UIImage *image) {
        if (image && [cell.representedName isEqualToString:name]) {
            cell.iconView.image = image;
        }
    }];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *app = (self.modeControl.selectedSegmentIndex == 1)
        ? self.displayFlatApps[indexPath.item]
        : self.displayCollections[indexPath.section][@"apps"][indexPath.item];
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:app];
    [self.navigationController pushViewController:detail animated:YES];
}

@end

#import "RBAppDetailViewController.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"

@interface RBSectionHeaderView : UICollectionReusableView
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *installAllBtn;
@property (nonatomic, assign) NSInteger sectionIndex;
@end

@implementation RBSectionHeaderView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:13.5];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:self.titleLabel];

        self.installAllBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        self.installAllBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        [self.installAllBtn setTitle:@"Установить всё" forState:UIControlStateNormal];
        [self.installAllBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [self.installAllBtn setBackgroundImage:[[RBThemeManager sharedManager] installButtonImage] forState:UIControlStateNormal];
        [self addSubview:self.installAllBtn];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    BOOL showBtn = !self.installAllBtn.hidden;
    CGFloat bw = showBtn ? 104.0 : 0.0;
    self.installAllBtn.frame = CGRectMake(w - bw - 10.0, 5.0, bw, 24.0);
    self.titleLabel.frame = CGRectMake(12.0, 6.0, w - 24.0 - (showBtn ? bw + 8.0 : 0.0), 22.0);
}
@end

@interface RBFeaturedViewController ()
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) NSArray *collections;
@property (nonatomic, strong) NSArray *flatApps;
@property (nonatomic, assign) NSInteger pendingInstallSection;
@end

@implementation RBFeaturedViewController

- (instancetype)initWithStyle:(UITableViewStyle)style {
    return [super init];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Подборки";
    self.pendingInstallSection = -1;

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Коллекции", @"Приложения"]];
    self.modeControl.selectedSegmentIndex = 0;
    [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.modeControl;

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 8.0;
    layout.minimumLineSpacing = 10.0;
    layout.sectionInset = UIEdgeInsetsMake(6, 10, 12, 10);

    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[RBAppGridCell class] forCellWithReuseIdentifier:@"GridCell"];
    [self.collectionView registerClass:[RBSectionHeaderView class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
                   withReuseIdentifier:@"SecHeader"];
    [self.view addSubview:self.collectionView];

    [self reloadCatalogData];
    [[RBArchiveClient sharedClient] loadCatalogWithForceRefresh:NO completion:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(childModeChanged)
                                                 name:RBChildModeDidChangeNotification
                                               object:nil];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)reloadCatalogData {
    BOOL child = [RBThemeManager sharedManager].childModeEnabled;
    self.collections = [RBStoreData collectionsForChildMode:child];

    NSMutableSet *seen = [NSMutableSet set];
    NSMutableArray *flat = [NSMutableArray array];
    for (NSDictionary *col in self.collections) {
        for (NSDictionary *app in col[@"apps"]) {
            NSString *k = [(app[@"name"] ?: @"") lowercaseString];
            if (k.length > 0 && ![seen containsObject:k]) {
                [seen addObject:k];
                [flat addObject:app];
            }
        }
    }
    [flat sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [(a[@"name"] ?: @"") localizedCaseInsensitiveCompare:(b[@"name"] ?: @"")];
    }];
    self.flatApps = flat;
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToCollectionView:self.collectionView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSegmentedControl:self.modeControl];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.collectionView reloadData];
}

- (void)childModeChanged {
    [self reloadCatalogData];
    [self.collectionView reloadData];
}

- (void)modeChanged {
    [self.collectionView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation duration:(NSTimeInterval)duration {
    [super willAnimateRotationToInterfaceOrientation:toInterfaceOrientation duration:duration];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)fromInterfaceOrientation {
    [super didRotateFromInterfaceOrientation:fromInterfaceOrientation];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)installAllTap:(UIButton *)btn {
    NSInteger sec = btn.tag;
    if (sec < 0 || sec >= (NSInteger)self.collections.count) return;
    self.pendingInstallSection = sec;
    NSDictionary *col = self.collections[sec];
    NSArray *apps = col[@"apps"];
    UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Установить всё"
                                                message:[NSString stringWithFormat:@"Добавить %lu игр(ы) из подборки «%@» в очередь загрузки?", (unsigned long)apps.count, col[@"title"]]
                                               delegate:self
                                      cancelButtonTitle:@"Отмена"
                                      otherButtonTitles:@"Добавить", nil];
    [a show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex != 1 || self.pendingInstallSection < 0 || self.pendingInstallSection >= (NSInteger)self.collections.count) {
        return;
    }
    NSArray *apps = self.collections[self.pendingInstallSection][@"apps"];
    NSMutableArray *batch = [NSMutableArray array];
    for (NSDictionary *app in apps) {
        NSArray *hits = [[RBArchiveClient sharedClient] searchLocalCatalogWithQuery:app[@"searchQuery"] ?: app[@"name"]];
        if (hits.count > 0) {
            NSArray *vers = hits[0][@"versions"];
            NSDictionary *best = [[RBArchiveClient sharedClient] bestVersionForApp:app
                                                                          versions:vers
                                                                         deviceIOS:[[UIDevice currentDevice] systemVersion]];
            if (best[@"url"]) {
                [batch addObject:@{@"title": app[@"name"] ?: @"Приложение", @"url": best[@"url"]}];
            }
        }
    }
    if (batch.count > 0) {
        [[RBDownloadManager sharedManager] enqueueBatchItems:batch];
        self.tabBarController.selectedIndex = ([RBThemeManager sharedManager].childModeEnabled) ? 1 : 3;
    } else {
        UIAlertView *info = [[UIAlertView alloc] initWithTitle:@"Каталог обновляется"
                                                       message:@"Попробуйте снова через несколько секунд или откройте игру для выбора версии."
                                                      delegate:nil
                                             cancelButtonTitle:@"OK"
                                             otherButtonTitles:nil];
        [info show];
    }
}

#pragma mark - UICollectionView

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return (self.modeControl.selectedSegmentIndex == 1) ? 1 : self.collections.count;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (self.modeControl.selectedSegmentIndex == 1) {
        return self.flatApps.count;
    }
    NSArray *apps = self.collections[section][@"apps"];
    return apps.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = collectionView.bounds.size.width;
    BOOL isPad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
    BOOL landscape = (w > collectionView.bounds.size.height);
    NSInteger cols = isPad ? (landscape ? 4 : 3) : (landscape ? 3 : 2);
    CGFloat spacing = 8.0;
    CGFloat insets = 20.0;
    CGFloat cw = floorf((w - insets - spacing * (cols - 1)) / cols);
    return CGSizeMake(MAX(120.0, cw), 154.0);
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
referenceSizeForHeaderInSection:(NSInteger)section {
    return CGSizeMake(collectionView.bounds.size.width, 34.0);
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)indexPath {
    RBSectionHeaderView *hdr = [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                                                  withReuseIdentifier:@"SecHeader"
                                                                         forIndexPath:indexPath];
    RBThemeManager *tm = [RBThemeManager sharedManager];
    BOOL flat = (self.modeControl.selectedSegmentIndex == 1);
    hdr.titleLabel.text = flat
        ? [NSString stringWithFormat:@"Все приложения (%lu)", (unsigned long)self.flatApps.count]
        : self.collections[indexPath.section][@"title"];
    hdr.titleLabel.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.95 alpha:1.0] : [UIColor colorWithWhite:0.20 alpha:1.0];
    hdr.installAllBtn.hidden = flat;
    hdr.installAllBtn.tag = indexPath.section;
    [hdr.installAllBtn removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
    [hdr.installAllBtn addTarget:self action:@selector(installAllTap:) forControlEvents:UIControlEventTouchUpInside];
    return hdr;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    RBAppGridCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"GridCell" forIndexPath:indexPath];
    [cell applyThemeIfNeeded];

    NSDictionary *app = (self.modeControl.selectedSegmentIndex == 1)
        ? self.flatApps[indexPath.item]
        : self.collections[indexPath.section][@"apps"][indexPath.item];
    NSString *name = app[@"name"];
    cell.representedName = name;
    cell.titleLabel.text = name;
    cell.subtitleLabel.text = app[@"developer"];
    [cell setBadgeText:@"ВЕРСИИ"];
    cell.iconView.image = [[RBThemeManager sharedManager] appIconPlaceholder];

    [[RBArchiveClient sharedClient] fetchIconForAppName:(app[@"itunesQuery"] ?: name)
                                              archiveId:nil
                                             completion:^(UIImage *image) {
        if (image && [cell.representedName isEqualToString:name]) {
            cell.iconView.image = image;
        }
    }];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *app = (self.modeControl.selectedSegmentIndex == 1)
        ? self.flatApps[indexPath.item]
        : self.collections[indexPath.section][@"apps"][indexPath.item];
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:app];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
