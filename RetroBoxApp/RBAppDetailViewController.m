#import "RBAppDetailViewController.h"
#import "RBArchiveClient.h"
#import "RBDownloadManager.h"
#import <QuartzCore/QuartzCore.h>

@interface RBAppDetailViewController ()
@property (nonatomic, strong) NSDictionary *appInfo;
@property (nonatomic, strong) NSArray *versions;
@property (nonatomic, strong) NSArray *archiveMatches;
@property (nonatomic, assign) BOOL isLoading;
@property (nonatomic, strong) UIImageView *headerIcon;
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
    [self loadData];
}

- (void)setupHeader {
    CGFloat w = self.view.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 106)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    self.headerIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16, 16, 74, 74)];
    self.headerIcon.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    self.headerIcon.contentMode = UIViewContentModeScaleAspectFill;
    self.headerIcon.layer.cornerRadius = 16.0;
    self.headerIcon.layer.masksToBounds = YES;
    self.headerIcon.layer.borderWidth = 0.5;
    self.headerIcon.layer.borderColor = [UIColor colorWithWhite:0.75 alpha:1.0].CGColor;
    [header addSubview:self.headerIcon];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(104, 22, w - 120, 26)];
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    title.font = [UIFont boldSystemFontOfSize:18.0];
    title.text = self.appInfo[@"name"] ?: @"";
    [header addSubview:title];

    UILabel *dev = [[UILabel alloc] initWithFrame:CGRectMake(104, 50, w - 120, 20)];
    dev.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    dev.font = [UIFont systemFontOfSize:13.5];
    dev.textColor = [UIColor grayColor];
    dev.text = self.appInfo[@"developer"] ?: @"Архив iOS";
    [header addSubview:dev];

    self.tableView.tableHeaderView = header;

    NSString *iconQuery = self.appInfo[@"itunesQuery"] ?: self.appInfo[@"name"];
    [[RBArchiveClient sharedClient] fetchIconForAppName:iconQuery
                                              archiveId:self.appInfo[@"archiveId"]
                                             completion:^(UIImage *image) {
        if (image) {
            self.headerIcon.image = image;
        }
    }];
}

- (void)loadData {
    self.isLoading = YES;
    [self.tableView reloadData];

    NSString *archiveId = self.appInfo[@"archiveId"];
    if (archiveId.length > 0) {
        [[RBArchiveClient sharedClient] fetchVersionsForIdentifier:archiveId
                                                        completion:^(NSArray *versions, NSError *error) {
            self.isLoading = NO;
            self.versions = versions ?: @[];
            [self.tableView reloadData];
        }];
    } else {
        NSString *query = self.appInfo[@"searchQuery"] ?: self.appInfo[@"name"];
        [[RBArchiveClient sharedClient] searchArchiveWithQuery:query
                                                    completion:^(NSArray *items, NSError *error) {
            self.isLoading = NO;
            self.archiveMatches = items ?: @[];
            [self.tableView reloadData];
        }];
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.appInfo[@"archiveId"]) {
        return @"Доступные версии (.ipa)";
    }
    return @"Найденные сборки в архиве";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isLoading) {
        return 1;
    }
    if (self.appInfo[@"archiveId"]) {
        return MAX(1, (NSInteger)self.versions.count);
    }
    return MAX(1, (NSInteger)self.archiveMatches.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"VerCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }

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
        cell.textLabel.text = ver[@"filename"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"Размер: %@ • Нажмите для установки", ver[@"size"]];
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    if (self.archiveMatches.count == 0) {
        cell.textLabel.text = @"Сборки не найдены";
        cell.detailTextLabel.text = @"Попробуйте поискать во вкладке «Поиск»";
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    NSDictionary *doc = self.archiveMatches[indexPath.row];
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

    if (indexPath.row >= (NSInteger)self.archiveMatches.count) {
        return;
    }
    NSDictionary *doc = self.archiveMatches[indexPath.row];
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
