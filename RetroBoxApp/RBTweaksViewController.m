#import "RBTweaksViewController.h"
#import "RBArchiveClient.h"
#import "RBDownloadManager.h"
#import "RBThemeManager.h"

@interface RBTweaksViewController ()
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSArray *allTweaks;
@property (nonatomic, strong) NSArray *searchResults;
@property (nonatomic, strong) NSArray *categories;
@property (nonatomic, strong) NSDictionary *pendingCydiaTweak;
@end

@implementation RBTweaksViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Твики";
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        self.edgesForExtendedLayout = UIRectEdgeNone;
    }
    self.allTweaks = [[RBArchiveClient sharedClient] cachedTweaks];
    [self buildCategories];

    CGFloat w = self.view.bounds.size.width;
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.placeholder = @"Поиск твиков (имя, ID, описание)";
    self.searchBar.delegate = self;
    self.tableView.tableHeaderView = self.searchBar;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [self applyTheme];

    [[RBArchiveClient sharedClient] loadTweaksWithForceRefresh:NO completion:^(NSArray *tweaks) {
        self.allTweaks = tweaks ?: @[];
        [self buildCategories];
        [self.tableView reloadData];
    }];
    [[RBArchiveClient sharedClient] refreshInstalledPackagesWithCompletion:^(NSSet *packages) {
        [self.tableView reloadData];
    }];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.tableView.bounds.size.width;
    if (w > 0 && self.searchBar && fabs(self.searchBar.frame.size.width - w) > 0.5) {
        self.searchBar.frame = CGRectMake(0, 0, w, 44.0);
        self.tableView.tableHeaderView = self.searchBar;
    }
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation duration:(NSTimeInterval)duration {
    [super willAnimateRotationToInterfaceOrientation:toInterfaceOrientation duration:duration];
    [self.view setNeedsLayout];
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];
    [tm applyToSearchBar:self.searchBar];
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (NSDictionary *)findTweakByKeywords:(NSArray *)keys fallbackName:(NSString *)name fallbackId:(NSString *)pid desc:(NSString *)desc {
    for (NSDictionary *tw in self.allTweaks) {
        NSString *tid = [(tw[@"id"] ?: @"") lowercaseString];
        NSString *tname = [(tw[@"name"] ?: @"") lowercaseString];
        for (NSString *k in keys) {
            if ([tid rangeOfString:k].location != NSNotFound || [tname rangeOfString:k].location != NSNotFound) {
                return tw;
            }
        }
    }
    return @{@"id": pid, @"name": name, @"ver": @"", @"desc": desc, @"sec": @"", @"dep": @"", @"url": @"", @"repo": @"RetroBox"};
}

- (void)buildCategories {
    NSMutableArray *mine = [NSMutableArray array];
    for (NSDictionary *tw in self.allTweaks) {
        if ([tw[@"sec"] isEqualToString:@"Эксклюзив RetroBox"] || [tw[@"repo"] isEqualToString:@"RetroBox"]) {
            [mine addObject:tw];
        }
    }

    self.categories = @[
        @{
            @"title": @"Обязательные (база)",
            @"items": @[
                [self findTweakByKeywords:@[@"mobilesubstrate"] fallbackName:@"Cydia Substrate" fallbackId:@"mobilesubstrate" desc:@"Основа для работы твиков"],
                [self findTweakByKeywords:@[@"appsyncunified", @"appsync"] fallbackName:@"AppSync Unified" fallbackId:@"ai.akemi.appsyncunified" desc:@"Установка классических .ipa"],
                [self findTweakByKeywords:@[@"preferenceloader"] fallbackName:@"PreferenceLoader" fallbackId:@"preferenceloader" desc:@"Настройки твиков в системе"],
                [self findTweakByKeywords:@[@"filza"] fallbackName:@"Filza File Manager" fallbackId:@"com.tigisoftware.filza" desc:@"Файловый менеджер"],
                [self findTweakByKeywords:@[@"afc2d", @"afc2"] fallbackName:@"Apple File Conduit 2" fallbackId:@"com.saurik.afc2d" desc:@"Доступ к файлам по USB"]
            ]
        },
        @{
            @"title": @"Родительский контроль",
            @"items": @[
                [self findTweakByKeywords:@[@"guestmode"] fallbackName:@"GuestMode" fallbackId:@"com.ianb821.guestmode" desc:@"Гостевой режим"],
                [self findTweakByKeywords:@[@"applocker"] fallbackName:@"AppLocker" fallbackId:@"com.yourcompany.applocker" desc:@"Пароль на приложения"],
                [self findTweakByKeywords:@[@"biolockdown"] fallbackName:@"BioLockdown" fallbackId:@"com.ryannair05.biolockdown" desc:@"Блокировка приложений"],
                [self findTweakByKeywords:@[@"springtomize3", @"springtomize"] fallbackName:@"Springtomize 3" fallbackId:@"com.if0x.springtomize3" desc:@"Настройка SpringBoard"]
            ]
        },
        @{
            @"title": @"Кастомизация",
            @"items": @[
                [self findTweakByKeywords:@[@"libactivator", @"activator"] fallbackName:@"Activator" fallbackId:@"libactivator" desc:@"Жесты и действия"],
                [self findTweakByKeywords:@[@"cylinder"] fallbackName:@"Cylinder" fallbackId:@"com.r333d.cylinder" desc:@"Анимации страниц"],
                [self findTweakByKeywords:@[@"barrel"] fallbackName:@"Barrel" fallbackId:@"com.aaronash.barrel" desc:@"3D эффекты перелистывания"],
                [self findTweakByKeywords:@[@"winterboard"] fallbackName:@"WinterBoard" fallbackId:@"winterboard" desc:@"Темы оформления"],
                [self findTweakByKeywords:@[@"displayrecorder"] fallbackName:@"Display Recorder" fallbackId:@"com.rpetrich.displayrecorder" desc:@"Запись экрана"]
            ]
        },
        @{
            @"title": @"Фиксы для старой iOS",
            @"items": @[
                [self findTweakByKeywords:@[@"tuberepair"] fallbackName:@"TubeRepair" fallbackId:@"com.bagxml.tuberepair" desc:@"Восстановление YouTube"],
                [self findTweakByKeywords:@[@"checkmatestore"] fallbackName:@"Checkmate, Store!" fallbackId:@"ai.akemi.checkmatestore" desc:@"Старые версии приложений"]
            ]
        },
        @{
            @"title": @"Мои твики",
            @"items": mine
        }
    ];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    NSString *q = [[searchText ?: @"" lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length == 0) {
        self.searchResults = nil;
        [self.tableView reloadData];
        return;
    }
    NSMutableArray *hits = [NSMutableArray array];
    for (NSDictionary *tw in self.allTweaks) {
        NSString *hay = [[NSString stringWithFormat:@"%@ %@ %@", tw[@"name"] ?: @"", tw[@"id"] ?: @"", tw[@"desc"] ?: @""] lowercaseString];
        if ([hay rangeOfString:q].location != NSNotFound) {
            [hits addObject:tw];
            if (hits.count >= 60) break;
        }
    }
    self.searchResults = hits;
    [self.tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.searchResults ? 1 : self.categories.count;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    if (self.searchResults) {
        return [NSString stringWithFormat:@"Результаты поиска (%lu)", (unsigned long)self.searchResults.count];
    }
    return self.categories[section][@"title"];
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 30.0; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[RBThemeManager sharedManager] sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                                           tableWidth:tableView.bounds.size.width];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.searchResults) return MAX(1, (NSInteger)self.searchResults.count);
    NSArray *items = self.categories[section][@"items"];
    return (items.count == 0) ? 1 : items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    static NSString *cid = @"TweakCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.selectedBackgroundView = [[UIView alloc] init];
    }
    cell.backgroundColor = [tm cellBackgroundColor];
    cell.selectedBackgroundView.backgroundColor = [tm cellSelectedColor];
    cell.textLabel.textColor = [tm primaryTextColor];
    cell.detailTextLabel.textColor = [tm secondaryTextColor];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    NSArray *items = self.searchResults ?: self.categories[indexPath.section][@"items"];
    if (items.count == 0) {
        cell.textLabel.text = self.searchResults ? @"Твики не найдены" : @"Пока нет пользовательских твиков";
        cell.detailTextLabel.text = nil;
        return cell;
    }

    NSDictionary *tw = items[indexPath.row];
    cell.textLabel.text = tw[@"name"] ?: tw[@"id"];
    cell.detailTextLabel.text = (tw[@"desc"] && [tw[@"desc"] length] > 0) ? tw[@"desc"] : tw[@"id"];

    if ([[RBArchiveClient sharedClient] isPackageInstalled:tw[@"id"]]) {
        UILabel *ok = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 82, 22)];
        ok.text = @"Установлен";
        ok.font = [UIFont boldSystemFontOfSize:10.5];
        ok.textAlignment = NSTextAlignmentCenter;
        ok.textColor = [UIColor whiteColor];
        ok.backgroundColor = [UIColor colorWithRed:0.15 green:0.62 blue:0.28 alpha:1.0];
        ok.layer.cornerRadius = 4.0;
        ok.layer.masksToBounds = YES;
        cell.accessoryView = ok;
    } else {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

- (BOOL)dependenciesSatisfiedForTweak:(NSDictionary *)tw {
    NSString *depStr = tw[@"dep"];
    if (![depStr isKindOfClass:[NSString class]] || depStr.length == 0) return YES;
    NSArray *parts = [depStr componentsSeparatedByString:@","];
    for (NSString *p in parts) {
        NSString *tok = [[p componentsSeparatedByString:@" "][0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([tok isEqualToString:@"mobilesubstrate"] || [tok isEqualToString:@"preferenceloader"]) {
            if (![[RBArchiveClient sharedClient] isPackageInstalled:tok]) return NO;
        }
    }
    return YES;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSArray *items = self.searchResults ?: self.categories[indexPath.section][@"items"];
    if (items.count == 0) return;
    NSDictionary *tw = items[indexPath.row];
    NSString *debUrl = tw[@"url"];

    if (debUrl.length > 0 && [self dependenciesSatisfiedForTweak:tw]) {
        if (![debUrl hasPrefix:@"http"]) {
            debUrl = [[[RBArchiveClient sharedClient] repoBaseURL] stringByAppendingString:debUrl];
        }
        [[RBDownloadManager sharedManager] enqueueDownloadWithTitle:(tw[@"name"] ?: tw[@"id"])
                                                          urlString:debUrl
                                                              isDeb:YES];
        self.tabBarController.selectedIndex = 3;
    } else {
        self.pendingCydiaTweak = tw;
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:tw[@"name"] ?: @"Твик"
                                                    message:@"Для безопасной установки требуются зависимости или Cydia. Открыть пакет в Cydia?"
                                                   delegate:self
                                          cancelButtonTitle:@"Отмена"
                                          otherButtonTitles:@"Открыть в Cydia", @"Копировать URL репо", nil];
        [a show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 1 && self.pendingCydiaTweak[@"id"]) {
        NSString *cydiaURL = [NSString stringWithFormat:@"cydia://package/%@", self.pendingCydiaTweak[@"id"]];
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:cydiaURL]];
    } else if (buttonIndex == 2) {
        [UIPasteboard generalPasteboard].string = [[RBArchiveClient sharedClient] repoBaseURL];
    }
    self.pendingCydiaTweak = nil;
}

@end
