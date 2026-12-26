#import "RBFeaturedViewController.h"
#import "RBStoreData.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"
#import "RBThemeManager.h"

@interface RBFeaturedViewController ()
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) NSArray *collections;
@property (nonatomic, strong) NSArray *flatApps;
@property (nonatomic, strong) NSArray *archivePacks;
@end

@implementation RBFeaturedViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Подборки";
    self.collections = [RBStoreData collections];
    [self buildFlatAppsList];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Коллекции", @"Приложения"]];
    self.modeControl.selectedSegmentIndex = 0;
    [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.modeControl;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyTheme];
    [self loadArchivePacks];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildFlatAppsList {
    NSMutableSet *seen = [NSMutableSet set];
    NSMutableArray *list = [NSMutableArray array];
    for (NSDictionary *col in self.collections) {
        NSArray *apps = col[@"apps"];
        for (NSDictionary *app in apps) {
            NSString *name = app[@"name"] ?: @"";
            NSString *key = [name lowercaseString];
            if (key.length > 0 && ![seen containsObject:key]) {
                [seen addObject:key];
                [list addObject:app];
            }
        }
    }
    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [(a[@"name"] ?: @"") localizedCaseInsensitiveCompare:(b[@"name"] ?: @"")];
    }];
    self.flatApps = list;
}

- (void)loadArchivePacks {
    [[RBArchiveClient sharedClient] searchArchiveWithQuery:@"ios ipa collection"
                                                completion:^(NSArray *items, NSError *error) {
        if (error || !items) return;
        NSMutableArray *packs = [NSMutableArray array];
        for (NSDictionary *doc in items) {
            if ([[RBArchiveClient sharedClient] isCollectionItem:doc]) {
                [packs addObject:doc];
                if (packs.count >= 12) break;
            }
        }
        self.archivePacks = packs;
        if (self.modeControl.selectedSegmentIndex == 0) {
            [self.tableView reloadData];
        }
    }];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    self.tableView.rowHeight = [tm appRowHeight];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSegmentedControl:self.modeControl];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (void)modeChanged {
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.modeControl.selectedSegmentIndex == 1) {
        return 1;
    }
    return self.collections.count + (self.archivePacks.count > 0 ? 1 : 0);
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (self.modeControl.selectedSegmentIndex == 1) {
        return [NSString stringWithFormat:@"Все приложения (%lu)", (unsigned long)self.flatApps.count];
    }
    if (section < (NSInteger)self.collections.count) {
        return self.collections[section][@"title"];
    }
    return @"Крупные архивы и паки iOS";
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
    if (self.modeControl.selectedSegmentIndex == 1) {
        return self.flatApps.count;
    }
    if (section < (NSInteger)self.collections.count) {
        NSArray *apps = self.collections[section][@"apps"];
        return apps.count;
    }
    return self.archivePacks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"RBAppCell";
    RBAppCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[RBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    }
    [cell applyCurrentTheme];

    if (self.modeControl.selectedSegmentIndex == 0 && indexPath.section >= (NSInteger)self.collections.count) {
        NSDictionary *doc = self.archivePacks[indexPath.row];
        NSString *title = doc[@"title"] ?: doc[@"identifier"];
        NSString *archId = doc[@"identifier"];
        cell.representedName = archId;
        cell.titleLabel.text = title;
        cell.subtitleLabel.text = doc[@"creator"] ?: @"Internet Archive";
        [cell setBadgeText:@"КОЛЛЕКЦИЯ"];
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

    NSDictionary *app = (self.modeControl.selectedSegmentIndex == 1)
        ? self.flatApps[indexPath.row]
        : self.collections[indexPath.section][@"apps"][indexPath.row];
    NSString *name = app[@"name"];
    cell.representedName = name;
    cell.titleLabel.text = name;
    cell.subtitleLabel.text = app[@"developer"];
    [cell setBadgeText:@"ВЕРСИИ"];
    cell.iconView.image = [[RBThemeManager sharedManager] appIconPlaceholder];

    NSString *query = app[@"itunesQuery"] ?: name;
    [[RBArchiveClient sharedClient] fetchIconForAppName:query
                                              archiveId:app[@"archiveId"]
                                             completion:^(UIImage *image) {
        if (image && [cell.representedName isEqualToString:name]) {
            cell.iconView.image = image;
        }
    }];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.modeControl.selectedSegmentIndex == 0 && indexPath.section >= (NSInteger)self.collections.count) {
        NSDictionary *doc = self.archivePacks[indexPath.row];
        NSDictionary *info = @{
            @"name": doc[@"title"] ?: doc[@"identifier"],
            @"developer": doc[@"creator"] ?: @"Internet Archive",
            @"archiveId": doc[@"identifier"]
        };
        RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:info];
        [self.navigationController pushViewController:detail animated:YES];
        return;
    }

    NSDictionary *app = (self.modeControl.selectedSegmentIndex == 1)
        ? self.flatApps[indexPath.row]
        : self.collections[indexPath.section][@"apps"][indexPath.row];
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:app];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
