#import "RBDownloadsViewController.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"

@interface RBDownloadsViewController ()
@property (nonatomic, weak) UILabel *activeStatusLabel;
@property (nonatomic, weak) UIProgressView *activeProgressBar;
@property (nonatomic, strong) UILabel *storageLabel;
@property (nonatomic, strong) UIView *storageHeaderView;
@end

@implementation RBDownloadsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Загрузки";
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(stateDidChange)
                                                 name:RBDownloadStateNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(progressDidUpdate)
                                                 name:RBDownloadProgressNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 34.0)];
    hdr.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UILabel *sLabel = [[UILabel alloc] initWithFrame:CGRectMake(12.0, 0, hdr.bounds.size.width - 24.0, 34.0)];
    sLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    sLabel.font = [UIFont boldSystemFontOfSize:13.0];
    sLabel.textAlignment = NSTextAlignmentCenter;
    sLabel.backgroundColor = [UIColor clearColor];
    [hdr addSubview:sLabel];
    self.storageHeaderView = hdr;
    self.storageLabel = sLabel;
    self.tableView.tableHeaderView = hdr;
    [self updateFreeStorageLabel];
    [self updateCancelButton];
    [self applyTheme];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self updateFreeStorageLabel];
}

- (void)updateFreeStorageLabel {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
    unsigned long long freeBytes = [attrs[NSFileSystemFreeSize] unsignedLongLongValue];
    if (freeBytes >= 1073741824ULL) {
        self.storageLabel.text = [NSString stringWithFormat:@"Свободно: %.1f ГБ", (double)freeBytes / 1073741824.0];
    } else if (freeBytes > 0) {
        self.storageLabel.text = [NSString stringWithFormat:@"Свободно: %.0f МБ", (double)freeBytes / 1048576.0];
    } else {
        self.storageLabel.text = @"Свободно: неизвестно";
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    self.storageHeaderView.backgroundColor = [tm cellBackgroundColor];
    self.storageLabel.textColor = [tm accentUIColor];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (void)updateCancelButton {
    if ([RBDownloadManager sharedManager].isBusy) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:@"Отмена"
                    style:UIBarButtonItemStylePlain
                   target:self
                   action:@selector(cancelTap)];
    } else {
        self.navigationItem.rightBarButtonItem = nil;
    }
}

- (void)cancelTap {
    [[RBDownloadManager sharedManager] cancelCurrentDownload];
}

- (void)stateDidChange {
    [self updateCancelButton];
    [self updateFreeStorageLabel];
    [self.tableView reloadData];
}

- (void)progressDidUpdate {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    if (self.activeProgressBar && self.activeStatusLabel) {
        self.activeProgressBar.progress = dm.progress;
        self.activeStatusLabel.text = dm.currentStatus;
    }
}

- (void)retryTap:(UIButton *)sender {
    [[RBDownloadManager sharedManager] retryFailedItemAtIndex:(NSUInteger)sender.tag];
}

- (void)retryAllTap {
    [[RBDownloadManager sharedManager] retryAllFailedItems];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    if (section == 0) return @"Активная загрузка";
    if (section == 1) return [NSString stringWithFormat:@"Очередь (%lu)", (unsigned long)dm.queue.count];
    if (section == 2) return [NSString stringWithFormat:@"Ошибки (%lu)", (unsigned long)dm.failedItems.count];
    return @"История";
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (section == 2 && [RBDownloadManager sharedManager].failedItems.count == 0) return 0.0;
    return 30.0;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    RBThemeManager *tm = [RBThemeManager sharedManager];
    if (section == 2 && dm.failedItems.count == 0) return nil;
    UIView *hdr = [tm sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                      tableWidth:tableView.bounds.size.width];
    if (section == 2 && dm.failedItems.count > 1) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(tableView.bounds.size.width - 118.0, 3.0, 108.0, 24.0);
        btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        [btn setTitle:@"Повторить всё" forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn setBackgroundColor:[tm accentUIColor]];
        btn.layer.cornerRadius = 5.0;
        [btn addTarget:self action:@selector(retryAllTap) forControlEvents:UIControlEventTouchUpInside];
        [hdr addSubview:btn];
    }
    return hdr;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    if (section == 0) return 1;
    if (section == 1) return MAX(1, (NSInteger)dm.queue.count);
    if (section == 2) return dm.failedItems.count;
    return dm.history.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0 && [RBDownloadManager sharedManager].isBusy) return 76.0;
    return 52.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    RBThemeManager *tm = [RBThemeManager sharedManager];

    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [tm cellBackgroundColor];
        cell.textLabel.textColor = [tm primaryTextColor];
        cell.detailTextLabel.textColor = [tm secondaryTextColor];
        self.activeStatusLabel = cell.detailTextLabel;
        if (!dm.isBusy) {
            cell.textLabel.text = @"Нет активных загрузок";
            cell.detailTextLabel.text = dm.currentStatus;
            self.activeProgressBar = nil;
            return cell;
        }
        cell.textLabel.text = dm.currentTitle;
        cell.detailTextLabel.text = dm.currentStatus;

        UIProgressView *bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        bar.frame = CGRectMake(15, 58, MAX(100.0, cell.contentView.bounds.size.width - 30), 4);
        bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        bar.progress = dm.progress;
        if ([bar respondsToSelector:@selector(setProgressTintColor:)]) {
            bar.progressTintColor = [tm accentUIColor];
        }
        [cell.contentView addSubview:bar];
        self.activeProgressBar = bar;
        return cell;
    }

    if (indexPath.section == 1) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [tm cellBackgroundColor];
        cell.textLabel.textColor = [tm primaryTextColor];
        cell.detailTextLabel.textColor = [tm secondaryTextColor];
        if (dm.queue.count == 0) {
            cell.textLabel.text = @"Очередь пуста";
            cell.detailTextLabel.text = nil;
        } else {
            NSDictionary *q = dm.queue[indexPath.row];
            cell.textLabel.text = q[@"title"];
            cell.detailTextLabel.text = @"Ожидает загрузки";
        }
        return cell;
    }

    if (indexPath.section == 2) {
        static NSString *fid = @"FailCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:fid];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:fid];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        cell.backgroundColor = [tm cellBackgroundColor];
        cell.textLabel.textColor = [tm primaryTextColor];
        cell.detailTextLabel.textColor = [tm secondaryTextColor];
        NSDictionary *item = dm.failedItems[indexPath.row];
        cell.textLabel.text = item[@"title"];
        cell.detailTextLabel.text = item[@"status"];

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(0, 0, 86.0, 28.0);
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        [btn setTitle:@"Повторить" forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn setBackgroundColor:[tm accentUIColor]];
        btn.layer.cornerRadius = 6.0;
        btn.tag = indexPath.row;
        [btn addTarget:self action:@selector(retryTap:) forControlEvents:UIControlEventTouchUpInside];
        cell.accessoryView = btn;
        return cell;
    }
    static NSString *hid = @"HistCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:hid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:hid];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    cell.backgroundColor = [tm cellBackgroundColor];
    cell.textLabel.textColor = [tm primaryTextColor];
    cell.detailTextLabel.textColor = [tm secondaryTextColor];
    NSDictionary *item = dm.history[indexPath.row];
    cell.textLabel.text = item[@"title"];
    cell.detailTextLabel.text = item[@"status"];
    return cell;
}

@end
