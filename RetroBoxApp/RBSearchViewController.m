#import "RBSearchViewController.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"
#import "RBThemeManager.h"

@interface RBSearchViewController ()
@property (nonatomic, strong) UIView *headerContainer;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UISegmentedControl *filterControl;
@property (nonatomic, strong) NSArray *allResults;
@property (nonatomic, strong) NSArray *filteredResults;
@property (nonatomic, assign) BOOL isSearching;
@end

@implementation RBSearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Поиск";
    self.allResults = @[];
    self.filteredResults = @[];

    CGFloat w = self.view.bounds.size.width;
    self.headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 86)];
    self.headerContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.headerContainer.backgroundColor = [UIColor clearColor];

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.placeholder = @"Название игры или приложения";
    self.searchBar.delegate = self;
    [self.headerContainer addSubview:self.searchBar];

    self.filterControl = [[UISegmentedControl alloc] initWithItems:@[@"Приложения", @"Коллекции", @"Все"]];
    self.filterControl.frame = CGRectMake(12, 50, w - 24, 30);
    self.filterControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.filterControl.selectedSegmentIndex = 2;
    [self.filterControl addTarget:self action:@selector(applyFilter) forControlEvents:UIControlEventValueChanged];
    [self.headerContainer addSubview:self.filterControl];

    self.tableView.tableHeaderView = self.headerContainer;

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
    self.tableView.rowHeight = [tm appRowHeight];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSearchBar:self.searchBar];
    // On light header container, always keep readable accent tint on segmented control
    self.filterControl.tintColor = (tm.designStyle == RBDesignStyleDarkMetal)
        ? [UIColor colorWithWhite:0.85 alpha:1.0]
        : [tm accentUIColor];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (void)applyFilter {
    NSInteger idx = self.filterControl.selectedSegmentIndex;
    if (idx == 2) {
        self.filteredResults = self.allResults;
    } else {
        BOOL wantCollections = (idx == 1);
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *doc in self.allResults) {
            BOOL isCol = [[RBArchiveClient sharedClient] isCollectionItem:doc];
            if (isCol == wantCollections) {
                [out addObject:doc];
            }
        }
        self.filteredResults = out;
    }
    [self.tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    self.isSearching = YES;
    self.allResults = @[];
    self.filteredResults = @[];
    [self.tableView reloadData];

    [[RBArchiveClient sharedClient] searchArchiveWithQuery:searchBar.text
                                                completion:^(NSArray *items, NSError *error) {
        self.isSearching = NO;
        self.allResults = items ?: @[];
        [self applyFilter];
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isSearching) {
        return 1;
    }
    return self.filteredResults.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    if (self.isSearching) {
        UITableViewCell *loading = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        loading.backgroundColor = [tm cellBackgroundColor];
        loading.textLabel.text = @"Поиск в архиве...";
        loading.textLabel.textColor = [tm secondaryTextColor];
        return loading;
    }

    static NSString *cid = @"SearchCell";
    RBAppCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[RBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    }
    [cell applyCurrentTheme];

    NSDictionary *doc = self.filteredResults[indexPath.row];
    NSString *title = doc[@"title"] ?: doc[@"identifier"];
    NSString *archId = doc[@"identifier"];
    BOOL isCol = [[RBArchiveClient sharedClient] isCollectionItem:doc];

    cell.representedName = archId;
    cell.titleLabel.text = title;
    cell.subtitleLabel.text = doc[@"creator"] ?: archId;
    [cell setBadgeText:(isCol ? @"КОЛЛЕКЦИЯ" : @"ВЕРСИИ")];
    cell.iconView.image = [tm appIconPlaceholder];

    [[RBArchiveClient sharedClient] fetchIconForAppName:title
                                              archiveId:archId
                                             completion:^(UIImage *image) {
        if (image && [cell.representedName isEqualToString:archId]) {
            cell.iconView.image = image;
        }
    }];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.isSearching || indexPath.row >= (NSInteger)self.filteredResults.count) {
        return;
    }

    NSDictionary *doc = self.filteredResults[indexPath.row];
    NSDictionary *info = @{
        @"name": doc[@"title"] ?: doc[@"identifier"],
        @"developer": doc[@"creator"] ?: @"Internet Archive",
        @"archiveId": doc[@"identifier"]
    };
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:info];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
