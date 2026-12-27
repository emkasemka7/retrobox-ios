#import "RBDownloadsViewController.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"

@interface RBDownloadsViewController ()
@property (nonatomic, weak) UILabel *activeStatusLabel;
@property (nonatomic, weak) UIProgressView *activeProgressBar;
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
    [self updateCancelButton];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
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
    [self.tableView reloadData];
}

- (void)progressDidUpdate {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    if (self.activeProgressBar && self.activeStatusLabel) {
        self.activeProgressBar.progress = dm.progress;
        self.activeStatusLabel.text = dm.currentStatus;
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (section == 0) return @"Активная загрузка";
    if (section == 1) return [NSString stringWithFormat:@"Очередь (%lu)", (unsigned long)[RBDownloadManager sharedManager].queue.count];
    return @"История";
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 30.0; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[RBThemeManager sharedManager] sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                                           tableWidth:tableView.bounds.size.width];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    RBDownloadManager *dm = [RBDownloadManager sharedManager];
    if (section == 0) return 1;
    if (section == 1) return MAX(1, (NSInteger)dm.queue.count);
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
