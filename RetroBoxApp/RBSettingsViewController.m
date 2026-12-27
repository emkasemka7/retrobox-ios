#import "RBSettingsViewController.h"
#import "RBThemeManager.h"
#import "RBArchiveClient.h"
#import "RBInstaller.h"
#import "RBAppCell.h"

@interface RBSettingsViewController () <UIAlertViewDelegate>
@property (nonatomic, strong) RBAppCell *previewCell;
@property (nonatomic, strong) UIView *previewHeader;
@property (nonatomic, assign) NSInteger pinDialogMode; // 1 = enable, 2 = disable, 3 = reset
@end

@implementation RBSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBThemeDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:RBChildModeDidChangeNotification
                                               object:nil];
    [self setupPreviewHeader];
    [self applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.tableView.bounds.size.width;
    if (w > 0 && self.previewHeader && fabs(self.previewHeader.frame.size.width - w) > 0.5) {
        CGRect hf = self.previewHeader.frame;
        hf.size.width = w;
        self.previewHeader.frame = hf;
        self.previewCell.frame = CGRectMake(0, 24, w, [[RBThemeManager sharedManager] appRowHeight]);
        [self.previewCell setNeedsLayout];
        self.tableView.tableHeaderView = self.previewHeader;
    }
}

- (void)setupPreviewHeader {
    CGFloat w = self.view.bounds.size.width;
    RBThemeManager *tm = [RBThemeManager sharedManager];
    CGFloat rowH = [tm appRowHeight];

    self.previewHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, rowH + 28.0)];
    self.previewHeader.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.previewHeader.backgroundColor = [UIColor clearColor];

    UILabel *caption = [[UILabel alloc] initWithFrame:CGRectMake(14, 6, w - 28, 16)];
    caption.tag = 901;
    caption.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    caption.backgroundColor = [UIColor clearColor];
    caption.font = [UIFont boldSystemFontOfSize:11.5];
    caption.text = @"ПРЕДПРОСМОТР СТИЛЯ";
    [self.previewHeader addSubview:caption];

    self.previewCell = [[RBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    self.previewCell.frame = CGRectMake(0, 24, w, rowH);
    self.previewCell.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.previewCell.selectionStyle = UITableViewCellSelectionStyleNone;
    self.previewCell.titleLabel.text = @"RetroBox 1.3";
    self.previewCell.subtitleLabel.text = @"Классический каталог .ipa";
    [self.previewCell setBadgeText:@"ВЕРСИИ"];
    self.previewCell.iconView.image = [tm appIconPlaceholder];
    [self.previewHeader addSubview:self.previewCell];

    self.tableView.tableHeaderView = self.previewHeader;
}

- (void)applyTheme {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    [tm applyToTableView:self.tableView];
    [tm applyToNavigationBar:self.navigationController.navigationBar];

    CGFloat rowH = [tm appRowHeight];
    CGRect hf = self.previewHeader.frame;
    hf.size.height = rowH + 28.0;
    self.previewHeader.frame = hf;

    UILabel *caption = (UILabel *)[self.previewHeader viewWithTag:901];
    caption.textColor = [tm isDarkStyle] ? [UIColor colorWithWhite:0.90 alpha:1.0] : [UIColor colorWithWhite:0.35 alpha:1.0];

    self.previewCell.frame = CGRectMake(0, 24, self.previewHeader.bounds.size.width, rowH);
    self.previewCell.iconView.image = [tm appIconPlaceholder];
    [self.previewCell applyCurrentTheme];
    self.tableView.tableHeaderView = self.previewHeader;
}

- (void)themeDidChange {
    [self applyTheme];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 8;
}

- (NSString *)sectionTitleForSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Стиль интерфейса";
        case 1: return @"Текстура фона";
        case 2: return @"Цвет акцента";
        case 3: return @"Форма иконок";
        case 4: return @"Стиль кнопок";
        case 5: return @"Детали и эффекты";
        case 6: return @"Детский режим";
        case 7: return @"Система";
        default: return @"";
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 30.0; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[RBThemeManager sharedManager] sectionHeaderViewWithTitle:[self sectionTitleForSection:section]
                                                           tableWidth:tableView.bounds.size.width];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return [RBThemeManager designStyleNames].count;
        case 1: return [RBThemeManager bgTextureNames].count;
        case 2: return [RBThemeManager accentColorNames].count;
        case 3: return [RBThemeManager iconShapeNames].count;
        case 4: return [RBThemeManager buttonStyleNames].count;
        case 5: return 3;
        case 6: return 1;
        case 7: return 4;
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    static NSString *cid = @"SettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.selectedBackgroundView = [[UIView alloc] init];
    }
    cell.backgroundColor = [tm cellBackgroundColor];
    cell.selectedBackgroundView.backgroundColor = [tm cellSelectedColor];
    cell.textLabel.textColor = [tm primaryTextColor];
    cell.textLabel.font = [UIFont systemFontOfSize:15.0];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    cell.tintColor = [tm accentUIColor];

    if (indexPath.section == 0) {
        cell.textLabel.text = [RBThemeManager designStyleNames][indexPath.row];
        cell.accessoryType = (tm.designStyle == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 1) {
        cell.textLabel.text = [RBThemeManager bgTextureNames][indexPath.row];
        cell.accessoryType = (tm.bgTexture == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 2) {
        cell.textLabel.text = [RBThemeManager accentColorNames][indexPath.row];
        cell.accessoryType = (tm.accentColor == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 3) {
        cell.textLabel.text = [RBThemeManager iconShapeNames][indexPath.row];
        cell.accessoryType = (tm.iconShape == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 4) {
        cell.textLabel.text = [RBThemeManager buttonStyleNames][indexPath.row];
        cell.accessoryType = (tm.buttonStyle == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 5) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] init];
        if ([sw respondsToSelector:@selector(setOnTintColor:)]) sw.onTintColor = [tm accentUIColor];
        sw.tag = 100 + indexPath.row;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Глянцевый блик на иконках";
            sw.on = tm.iconGlossEnabled;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Тень под иконками";
            sw.on = tm.iconShadowEnabled;
        } else {
            cell.textLabel.text = @"Компактные строки (62 pt)";
            sw.on = tm.compactRowsEnabled;
        }
        [sw addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else if (indexPath.section == 6) {
        cell.textLabel.text = tm.childModeEnabled ? @"Выключить детский режим (PIN)" : @"Включить детский режим (PIN)";
        cell.textLabel.textColor = [tm accentUIColor];
    } else if (indexPath.section == 7) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Обновить иконки (UICache)";
            cell.textLabel.textColor = [tm accentUIColor];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Перезагрузить экран (Respring)";
            cell.textLabel.textColor = [tm accentUIColor];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"Очистить кэш иконок";
            cell.textLabel.textColor = [tm accentUIColor];
        } else {
            cell.textLabel.text = @"Сбросить настройки дизайна";
            cell.textLabel.textColor = [UIColor colorWithRed:0.78 green:0.14 blue:0.20 alpha:1.0];
        }
    }
    return cell;
}

- (void)toggleChanged:(UISwitch *)sw {
    RBThemeManager *tm = [RBThemeManager sharedManager];
    if (sw.tag == 100) tm.iconGlossEnabled = sw.on;
    else if (sw.tag == 101) tm.iconShadowEnabled = sw.on;
    else if (sw.tag == 102) tm.compactRowsEnabled = sw.on;
}

- (void)showPINPromptWithTitle:(NSString *)title message:(NSString *)msg mode:(NSInteger)mode {
    self.pinDialogMode = mode;
    UIAlertView *a = [[UIAlertView alloc] initWithTitle:title
                                                message:msg
                                               delegate:self
                                      cancelButtonTitle:@"Отмена"
                                      otherButtonTitles:@"OK", nil];
    a.alertViewStyle = UIAlertViewStyleSecureTextInput;
    [a textFieldAtIndex:0].keyboardType = UIKeyboardTypeNumberPad;
    [a show];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RBThemeManager *tm = [RBThemeManager sharedManager];

    if (indexPath.section == 0) tm.designStyle = (RBDesignStyle)indexPath.row;
    else if (indexPath.section == 1) tm.bgTexture = (RBBackgroundTexture)indexPath.row;
    else if (indexPath.section == 2) tm.accentColor = (RBAccentColor)indexPath.row;
    else if (indexPath.section == 3) tm.iconShape = (RBIconShape)indexPath.row;
    else if (indexPath.section == 4) tm.buttonStyle = (RBButtonStyle)indexPath.row;
    else if (indexPath.section == 6) {
        if (tm.childModeEnabled) {
            [self showPINPromptWithTitle:@"Детский режим" message:@"Введите 4-значный PIN для отключения:" mode:2];
        } else {
            [self showPINPromptWithTitle:@"Детский режим" message:@"Задайте 4-значный PIN-код:" mode:1];
        }
    } else if (indexPath.section == 7) {
        if (indexPath.row == 0) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                BOOL ok = [RBInstaller runUICache];
                dispatch_async(dispatch_get_main_queue(), ^{
                    UIAlertView *a = [[UIAlertView alloc] initWithTitle:ok ? @"UICache выполнен" : @"Требуется RetroBox Helper"
                                                                message:ok ? @"Кэш иконок SpringBoard обновлён." : @"Убедитесь, что активен модуль RetroBox Helper."
                                                               delegate:nil
                                                      cancelButtonTitle:@"OK"
                                                      otherButtonTitles:nil];
                    [a show];
                });
            });
        } else if (indexPath.row == 1) {
            [RBInstaller respring];
        } else if (indexPath.row == 2) {
            [[RBArchiveClient sharedClient] clearIconCache];
            UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Кэш очищен"
                                                        message:@"Кэш иконок успешно удалён."
                                                       delegate:nil
                                              cancelButtonTitle:@"OK"
                                              otherButtonTitles:nil];
            [a show];
        } else {
            if (tm.childModeEnabled) {
                [self showPINPromptWithTitle:@"Подтверждение" message:@"Введите PIN для сброса настроек:" mode:3];
            } else {
                [tm resetToDefaults];
            }
        }
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex != 1) return;
    NSString *pin = [alertView textFieldAtIndex:0].text ?: @"";
    RBThemeManager *tm = [RBThemeManager sharedManager];

    if (self.pinDialogMode == 1) {
        if (pin.length == 4) {
            [tm enableChildModeWithPIN:pin];
        } else {
            UIAlertView *e = [[UIAlertView alloc] initWithTitle:@"Ошибка" message:@"PIN должен содержать ровно 4 цифры." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
            [e show];
        }
    } else if (self.pinDialogMode == 2) {
        if ([tm verifyChildModePIN:pin]) {
            [tm disableChildMode];
        } else {
            UIAlertView *e = [[UIAlertView alloc] initWithTitle:@"Неверный PIN" message:@"Детский режим остаётся включённым." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
            [e show];
        }
    } else if (self.pinDialogMode == 3) {
        if ([tm verifyChildModePIN:pin]) {
            [tm resetToDefaults];
        }
    }
    self.pinDialogMode = 0;
}

@end
