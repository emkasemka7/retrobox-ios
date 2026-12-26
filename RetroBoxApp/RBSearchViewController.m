#import "RBSearchViewController.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"
#import "RBThemeManager.h"

@interface RBSearchViewController ()
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UISegmentedControl *filterControl;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) NSArray *allResults;
@property (nonatomic, strong) NSArray *filteredResults;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation RBSearchViewController

- (instancetype)initWithStyle:(UITableViewStyle)style {
    return [super init];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Поиск";
    self.allResults = @[];
    self.filteredResults = @[];

    CGFloat w = self.view.bounds.size.width;
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.placeholder = @"Поиск игр (напр., гта, fnaf, тока)";
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    self.filterControl = [[UISegmentedControl alloc] initWithItems:@[@"Приложения", @"Коллекции", @"Все"]];
    self.filterControl.frame = CGRectMake(10, 50, w - 20, 30);
    self.filterControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.filterControl.selectedSegmentIndex = 2;
    [self.filterControl addTarget:self action:@selector(applyFilter) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.filterControl];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 8.0;
    layout.minimumLineSpacing = 10.0;
    layout.sectionInset = UIEdgeInsetsMake(8, 10, 12, 10);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 86, w, self.view.bounds.size.height - 86)
                                             collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[RBAppGridCell class] forCellWithReuseIdentifier:@"SearchGridCell"];
    [self.view addSubview:self.collectionView];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 120, w - 40, 30)];
    self.statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.backgroundColor = [UIColor clearColor];
    self.statusLabel.font = [UIFont systemFontOfSize:14.0];
    self.statusLabel.text = @"Введите название игры или приложения";
    [self.view addSubview:self.statusLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    self.view.backgroundColor = [tm solidBackgroundColor];
    [tm applyToCollectionView:self.collectionView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSearchBar:self.searchBar];
    self.filterControl.tintColor = (tm.designStyle == RBDesignStyleDarkMetal)
        ? [UIColor colorWithWhite:0.85 alpha:1.0]
        : [tm accentUIColor];
    self.statusLabel.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.90 alpha:1.0] : [tm secondaryTextColor];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.collectionView reloadData];
}

- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)fromInterfaceOrientation {
    [super didRotateFromInterfaceOrientation:fromInterfaceOrientation];
    [self.collectionView.collectionViewLayout invalidateLayout];
}

- (void)applyFilter {
    NSInteger idx = self.filterControl.selectedSegmentIndex;
    if (idx == 2) {
        self.filteredResults = self.allResults;
    } else {
        BOOL wantCol = (idx == 1);
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *doc in self.allResults) {
            if ([[RBArchiveClient sharedClient] isCollectionItem:doc] == wantCol) {
                [out addObject:doc];
            }
        }
        self.filteredResults = out;
    }
    self.statusLabel.hidden = (self.filteredResults.count > 0);
    if (self.allResults.count > 0 && self.filteredResults.count == 0) {
        self.statusLabel.text = @"Нет результатов в этой категории";
    }
    [self.collectionView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    NSString *q = searchBar.text ?: @"";
    if (q.length == 0) return;

    self.statusLabel.hidden = NO;
    self.statusLabel.text = @"Поиск в RetroBox...";
    self.allResults = @[];
    self.filteredResults = @[];
    [self.collectionView reloadData];

    // 1. Fast local catalog search first
    NSArray *local = [[RBArchiveClient sharedClient] searchLocalCatalogWithQuery:q];
    NSMutableArray *combined = [NSMutableArray array];
    for (NSDictionary *app in local) {
        [combined addObject:@{
            @"title": app[@"name"] ?: @"Приложение",
            @"creator": app[@"dev"] ?: @"RetroBox",
            @"identifier": app[@"id"] ?: app[@"name"],
            @"localVersions": app[@"versions"] ?: @[]
        }];
    }

    // 2. Fallback search strictly on collection:ipaarchive
    [[RBArchiveClient sharedClient] searchArchiveWithQuery:q
                                                completion:^(NSArray *items, NSError *error) {
        for (NSDictionary *doc in (items ?: @[])) {
            [combined addObject:doc];
        }
        self.allResults = combined;
        if (combined.count == 0) {
            self.statusLabel.text = @"Ничего не найдено";
        }
        [self applyFilter];
    }];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.filteredResults.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = collectionView.bounds.size.width;
    BOOL isPad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
    BOOL landscape = (w > collectionView.bounds.size.height);
    NSInteger cols = isPad ? (landscape ? 4 : 3) : (landscape ? 3 : 2);
    CGFloat cw = floorf((w - 20.0 - 8.0 * (cols - 1)) / cols);
    return CGSizeMake(MAX(120.0, cw), 154.0);
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    RBAppGridCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"SearchGridCell" forIndexPath:indexPath];
    [cell applyThemeIfNeeded];

    NSDictionary *doc = self.filteredResults[indexPath.item];
    NSString *title = doc[@"title"] ?: doc[@"identifier"];
    NSString *archId = doc[@"identifier"];
    BOOL isCol = [[RBArchiveClient sharedClient] isCollectionItem:doc];

    cell.representedName = archId;
    cell.titleLabel.text = title;
    cell.subtitleLabel.text = doc[@"creator"] ?: @"RetroBox";
    [cell setBadgeText:(isCol ? @"КОЛЛЕКЦИЯ" : @"ВЕРСИИ")];
    cell.iconView.image = [[RBThemeManager sharedManager] appIconPlaceholder];

    [[RBArchiveClient sharedClient] fetchIconForAppName:title
                                              archiveId:archId
                                             completion:^(UIImage *image) {
        if (image && [cell.representedName isEqualToString:archId]) {
            cell.iconView.image = image;
        }
    }];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *doc = self.filteredResults[indexPath.item];
    NSMutableDictionary *info = [@{
        @"name": doc[@"title"] ?: doc[@"identifier"],
        @"developer": doc[@"creator"] ?: @"RetroBox",
        @"archiveId": doc[@"identifier"] ?: @""
    } mutableCopy];
    if (doc[@"localVersions"]) {
        info[@"localVersions"] = doc[@"localVersions"];
    }
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:info];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
