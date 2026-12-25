#import "RBFeaturedViewController.h"
#import "RBStoreData.h"
#import "RBArchiveClient.h"
#import "RBAppCell.h"
#import "RBAppDetailViewController.h"

@interface RBFeaturedViewController ()
@property (nonatomic, strong) NSArray *collections;
@end

@implementation RBFeaturedViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Подборки";
    self.collections = [RBStoreData collections];
    self.tableView.rowHeight = 76.0;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.collections.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.collections[section][@"title"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *apps = self.collections[section][@"apps"];
    return apps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"RBAppCell";
    RBAppCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[RBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    }

    NSDictionary *app = self.collections[indexPath.section][@"apps"][indexPath.row];
    NSString *name = app[@"name"];
    cell.representedName = name;
    cell.titleLabel.text = name;
    cell.subtitleLabel.text = app[@"developer"];
    cell.iconView.image = nil;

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
    NSDictionary *app = self.collections[indexPath.section][@"apps"][indexPath.row];
    RBAppDetailViewController *detail = [[RBAppDetailViewController alloc] initWithAppInfo:app];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
