#import "RBDownloadsViewController.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"

@implementation RBDownloadsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Загрузки";
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refresh)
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

- (void)refresh {
    [self updateCancelButton];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    return (section == 0) ? @"Активная загрузка" : @"История";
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
    if (section == 0) {
        return 1;
    }
    return [RBDownloadManager sharedManager].history.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0 && [RBDownloadManager sharedManager].isBusy) {
        return 76.0;
    }
    return 54.0;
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
        cell.textLabel.backgroundColor = [UIColor clearColor];
        cell.detailTextLabel.backgroundColor = [UIColor clearColor];

        if (!dm.isBusy) {
            cell.textLabel.text = @"Нет активных загрузок";
            cell.detailTextLabel.text = dm.currentStatus;
            return cell;
        }

        cell.textLabel.text = dm.currentTitle;
        cell.detailTextLabel.text = dm.currentStatus;

        UIProgressView *bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        bar.frame = CGRectMake(15, 58, self.view.bounds.size.width - 30, 4);
        bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        bar.progress = dm.progress;
        if ([bar respondsToSelector:@selector(setProgressTintColor:)]) {
            bar.progressTintColor = [tm accentUIColor];
        }
        [cell.contentView addSubview:bar];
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
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];

    NSDictionary *item = dm.history[indexPath.row];
    cell.textLabel.text = item[@"title"];
    cell.detailTextLabel.text = item[@"status"];
    return cell;
}

@end
