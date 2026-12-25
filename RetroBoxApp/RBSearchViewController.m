#import "RBSearchViewController.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"

@interface RBSearchViewController ()
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSArray *results;
@property (nonatomic, assign) BOOL isSearching;
@end

@implementation RBSearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Поиск";
    self.tableView.rowHeight = 76.0;

    CGFloat w = self.view.bounds.size.width;
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.placeholder = @"Название игры или приложения";
    self.searchBar.delegate = self;
    self.tableView.tableHeaderView = self.searchBar;
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    self.isSearching = YES;
    self.results = @[];
    [self.tableView reloadData];

    [[RBArchiveClient sharedClient] searchArchiveWithQuery:searchBar.text
                                                completion:^(NSArray *items, NSError *error) {
        self.isSearching = NO;
        self.results = items ?: @[];
        [self.tableView reloadData];
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isSearching) {
        return 1;
    }
    return self.results.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isSearching) {
        UITableViewCell *loading = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        loading.textLabel.text = @"Поиск в архиве...";
        loading.textLabel.textColor = [UIColor grayColor];
        return loading;
    }

    static NSString *cid = @"SearchCell";
    RBAppCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[RBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    }

    NSDictionary *doc = self.results[indexPath.row];
    NSString *title = doc[@"title"] ?: doc[@"identifier"];
    NSString *archId = doc[@"identifier"];

    cell.representedName = archId;
    cell.titleLabel.text = title;
    cell.subtitleLabel.text = doc[@"creator"] ?: archId;
    cell.iconView.image = nil;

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
    if (self.isSearching || indexPath.row >= (NSInteger)self.results.count) {
        return;
    }

    NSDictionary *doc = self.results[indexPath.row];
    NSDictionary *info = @{
        @"name": doc[@"title"] ?: doc[@"identifier"],
        @"developer": doc[@"creator"] ?: @"Internet Archive",
        @"archiveId": doc[@"identifier"]
    };
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:info];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
