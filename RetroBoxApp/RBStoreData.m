#import "RBStoreData.h"

NSString *const RBFavoritesDidChangeNotification = @"RBFavoritesDidChangeNotification";
static NSString *const kRBFavoritesKey = @"RBFavoriteApps";

static NSDictionary *RBAppEntry(NSString *name, NSString *dev, NSString *query) {
    return @{
        @"name": name,
        @"developer": dev,
        @"itunesQuery": query,
        @"searchQuery": query
    };
}

@implementation RBStoreData

+ (BOOL)isValidBetaCode:(NSString *)code {
    if (!code) return NO;
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *clean = [[code stringByTrimmingCharactersInSet:ws] uppercaseString];
    NSArray *valid = @[@"RETRO-BETA-26", @"RETROBOX-2026", @"RB-TEST-01"];
    return [valid containsObject:clean];
}

+ (NSArray *)collectionsForChildMode:(BOOL)childMode {
    NSArray *all = [self collections];
    if (!childMode) return all;
    NSMutableArray *safe = [NSMutableArray array];
    for (NSDictionary *col in all) {
        if ([col[@"safeForKids"] boolValue]) {
            [safe addObject:col];
        }
    }
    return safe;
}

+ (NSArray *)allUniqueAppsForChildMode:(BOOL)childMode {
    NSArray *cols = [self collectionsForChildMode:childMode];
    NSMutableArray *result = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (NSDictionary *col in cols) {
        NSArray *apps = col[@"apps"];
        for (NSDictionary *app in apps) {
            NSString *name = app[@"name"];
            NSString *key = name ? [name lowercaseString] : nil;
            if (key.length > 0 && ![seen containsObject:key]) {
                [seen addObject:key];
                [result addObject:app];
            }
        }
    }
    return result;
}

+ (NSArray *)allFavoriteAppNames {
    NSArray *arr = [[NSUserDefaults standardUserDefaults] arrayForKey:kRBFavoritesKey];
    return arr ? arr : @[];
}

+ (BOOL)isFavoriteApp:(NSString *)appName {
    if (appName.length == 0) return NO;
    NSString *target = [appName lowercaseString];
    for (NSString *saved in [self allFavoriteAppNames]) {
        if ([[saved lowercaseString] isEqualToString:target]) {
            return YES;
        }
    }
    return NO;
}

+ (BOOL)toggleFavoriteApp:(NSString *)appName {
    if (appName.length == 0) return NO;
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSMutableArray *list = [NSMutableArray arrayWithArray:[self allFavoriteAppNames]];
    NSString *target = [appName lowercaseString];
    NSInteger foundIdx = NSNotFound;
    for (NSInteger i = 0; i < (NSInteger)list.count; i++) {
        if ([[list[i] lowercaseString] isEqualToString:target]) {
            foundIdx = i;
            break;
        }
    }
    BOOL isFav = NO;
    if (foundIdx != NSNotFound) {
        [list removeObjectAtIndex:foundIdx];
        isFav = NO;
    } else {
        [list addObject:appName];
        isFav = YES;
    }
    [ud setObject:list forKey:kRBFavoritesKey];
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:RBFavoritesDidChangeNotification object:nil];
    return isFav;
}

+ (NSArray *)collections {
    return @[
        @{
            @"title": @"В дорогу детям (до 500 МБ)",
            @"safeForKids": @(YES),
            @"apps": @[
                RBAppEntry(@"Cut the Rope", @"ZeptoLab", @"Cut the Rope"),
                RBAppEntry(@"Where's My Water?", @"Disney", @"Wheres My Water"),
                RBAppEntry(@"Bad Piggies", @"Rovio", @"Bad Piggies"),
                RBAppEntry(@"Pudding Monsters", @"ZeptoLab", @"Pudding Monsters"),
                RBAppEntry(@"Tiny Wings", @"Andreas Illiger", @"Tiny Wings"),
                RBAppEntry(@"Toca Kitchen", @"Toca Boca", @"Toca Kitchen"),
                RBAppEntry(@"Toca Doctor", @"Toca Boca", @"Toca Doctor"),
                RBAppEntry(@"Sago Mini Forest Flyer", @"Sago Mini", @"Sago Mini Forest Flyer"),
                RBAppEntry(@"Drawing Pad", @"Darren Murtha", @"Drawing Pad")
            ]
        },
        @{
            @"title": @"Хиты 2012 (классика)",
            @"safeForKids": @(YES),
            @"apps": @[
                RBAppEntry(@"Angry Birds Classic", @"Rovio", @"Angry Birds"),
                RBAppEntry(@"Cut the Rope", @"ZeptoLab", @"Cut the Rope"),
                RBAppEntry(@"Doodle Jump", @"Lima Sky", @"Doodle Jump"),
                RBAppEntry(@"Fruit Ninja", @"Halfbrick", @"Fruit Ninja"),
                RBAppEntry(@"Jetpack Joyride", @"Halfbrick", @"Jetpack Joyride"),
                RBAppEntry(@"Subway Surfers", @"Kiloo", @"Subway Surfers"),
                RBAppEntry(@"Bad Piggies", @"Rovio", @"Bad Piggies"),
                RBAppEntry(@"Tiny Wings", @"Andreas Illiger", @"Tiny Wings"),
                RBAppEntry(@"Where's My Water?", @"Disney", @"Wheres My Water")
            ]
        },
        @{
            @"title": @"Детям: развивашки (без интернета)",
            @"safeForKids": @(YES),
            @"apps": @[
                RBAppEntry(@"Toca Kitchen", @"Toca Boca", @"Toca Kitchen"),
                RBAppEntry(@"Toca Kitchen 2", @"Toca Boca", @"Toca Kitchen 2"),
                RBAppEntry(@"Toca Hair Salon 2", @"Toca Boca", @"Toca Hair Salon 2"),
                RBAppEntry(@"Toca Doctor", @"Toca Boca", @"Toca Doctor"),
                RBAppEntry(@"Toca Pet Doctor", @"Toca Boca", @"Toca Pet Doctor"),
                RBAppEntry(@"Toca Band", @"Toca Boca", @"Toca Band"),
                RBAppEntry(@"Toca Life: Town", @"Toca Boca", @"Toca Life Town"),
                RBAppEntry(@"Endless Alphabet", @"Originator", @"Endless Alphabet"),
                RBAppEntry(@"Endless Numbers", @"Originator", @"Endless Numbers"),
                RBAppEntry(@"Dr. Panda Restaurant 2", @"Dr. Panda", @"Dr Panda Restaurant 2"),
                RBAppEntry(@"Dr. Panda Hospital", @"Dr. Panda", @"Dr Panda Hospital"),
                RBAppEntry(@"LEGO DUPLO Train", @"LEGO", @"LEGO DUPLO Train"),
                RBAppEntry(@"Sago Mini Forest Flyer", @"Sago Mini", @"Sago Mini Forest Flyer"),
                RBAppEntry(@"Drawing Pad", @"Darren Murtha", @"Drawing Pad")
            ]
        },
        @{
            @"title": @"Детям: добрые игры (без интернета)",
            @"safeForKids": @(YES),
            @"apps": @[
                RBAppEntry(@"Cut the Rope", @"ZeptoLab", @"Cut the Rope"),
                RBAppEntry(@"Where's My Water?", @"Disney", @"Wheres My Water"),
                RBAppEntry(@"Bad Piggies", @"Rovio", @"Bad Piggies"),
                RBAppEntry(@"Pudding Monsters", @"ZeptoLab", @"Pudding Monsters"),
                RBAppEntry(@"Scribblenauts Remix", @"Warner Bros.", @"Scribblenauts Remix"),
                RBAppEntry(@"Tiny Wings", @"Andreas Illiger", @"Tiny Wings"),
                RBAppEntry(@"Minecraft: Pocket Edition", @"Mojang", @"Minecraft Pocket Edition")
            ]
        },
        @{
            @"title": @"Аркады и раннеры",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Subway Surfers", @"Kiloo", @"Subway Surfers"),
                RBAppEntry(@"Jetpack Joyride", @"Halfbrick", @"Jetpack Joyride"),
                RBAppEntry(@"Fruit Ninja", @"Halfbrick", @"Fruit Ninja"),
                RBAppEntry(@"Doodle Jump", @"Lima Sky", @"Doodle Jump"),
                RBAppEntry(@"Temple Run 2", @"Imangi", @"Temple Run 2"),
                RBAppEntry(@"Geometry Dash", @"RobTop", @"Geometry Dash"),
                RBAppEntry(@"Hill Climb Racing", @"Fingersoft", @"Hill Climb Racing"),
                RBAppEntry(@"Crossy Road", @"Hipster Whale", @"Crossy Road"),
                RBAppEntry(@"Flappy Bird", @".GEARS", @"Flappy Bird")
            ]
        },
        @{
            @"title": @"Головоломки и физика",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Angry Birds Classic", @"Rovio", @"Angry Birds"),
                RBAppEntry(@"Angry Birds Star Wars", @"Rovio", @"Angry Birds Star Wars"),
                RBAppEntry(@"Bad Piggies", @"Rovio", @"Bad Piggies"),
                RBAppEntry(@"Cut the Rope", @"ZeptoLab", @"Cut the Rope"),
                RBAppEntry(@"Where's My Water?", @"Disney", @"Wheres My Water"),
                RBAppEntry(@"Plants vs. Zombies", @"PopCap", @"Plants vs Zombies"),
                RBAppEntry(@"Neighbours from Hell", @"THQ Nordic", @"Neighbours from Hell"),
                RBAppEntry(@"Monument Valley", @"ustwo", @"Monument Valley"),
                RBAppEntry(@"World of Goo", @"2D BOY", @"World of Goo")
            ]
        },
        @{
            @"title": @"Экшен и открытый мир",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Grand Theft Auto: San Andreas", @"Rockstar Games", @"Grand Theft Auto San Andreas"),
                RBAppEntry(@"Grand Theft Auto: Vice City", @"Rockstar Games", @"Grand Theft Auto Vice City"),
                RBAppEntry(@"Grand Theft Auto III", @"Rockstar Games", @"Grand Theft Auto III"),
                RBAppEntry(@"Max Payne Mobile", @"Rockstar Games", @"Max Payne Mobile"),
                RBAppEntry(@"Infinity Blade II", @"Chair", @"Infinity Blade II"),
                RBAppEntry(@"Shadow Fight 2", @"Nekki", @"Shadow Fight 2"),
                RBAppEntry(@"Gangstar Vegas", @"Gameloft", @"Gangstar Vegas"),
                RBAppEntry(@"Bully: Anniversary Edition", @"Rockstar Games", @"Bully Anniversary Edition")
            ]
        },
        @{
            @"title": @"Шутеры и хорроры",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Five Nights at Freddy's", @"Scott Cawthon", @"Five Nights at Freddy's"),
                RBAppEntry(@"Five Nights at Freddy's 2", @"Scott Cawthon", @"Five Nights at Freddy's 2"),
                RBAppEntry(@"Dead Space", @"Electronic Arts", @"Dead Space"),
                RBAppEntry(@"Dead Trigger", @"MADFINGER", @"Dead Trigger"),
                RBAppEntry(@"Modern Combat 4: Zero Hour", @"Gameloft", @"Modern Combat 4"),
                RBAppEntry(@"N.O.V.A. 3", @"Gameloft", @"NOVA 3"),
                RBAppEntry(@"Call of Duty: Black Ops Zombies", @"Activision", @"Call of Duty Zombies"),
                RBAppEntry(@"LIMBO", @"Playdead", @"LIMBO")
            ]
        },
        @{
            @"title": @"Гонки",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Need for Speed: Most Wanted", @"Electronic Arts", @"Need for Speed Most Wanted"),
                RBAppEntry(@"Real Racing 2", @"Firemint", @"Real Racing 2"),
                RBAppEntry(@"Real Racing 3", @"Electronic Arts", @"Real Racing 3"),
                RBAppEntry(@"Asphalt 7: Heat", @"Gameloft", @"Asphalt 7"),
                RBAppEntry(@"Asphalt 8: Airborne", @"Gameloft", @"Asphalt 8"),
                RBAppEntry(@"Earn to Die 2", @"Not Doppler", @"Earn to Die 2"),
                RBAppEntry(@"Smash Hit", @"Mediocre", @"Smash Hit")
            ]
        },
        @{
            @"title": @"Песочницы и стратегии",
            @"safeForKids": @(NO),
            @"apps": @[
                RBAppEntry(@"Minecraft: Pocket Edition", @"Mojang", @"Minecraft Pocket Edition"),
                RBAppEntry(@"Terraria", @"505 Games", @"Terraria"),
                RBAppEntry(@"The Sims 3", @"Electronic Arts", @"The Sims 3"),
                RBAppEntry(@"Command & Conquer: Red Alert", @"Electronic Arts", @"Red Alert"),
                RBAppEntry(@"Plague Inc.", @"Ndemic", @"Plague Inc"),
                RBAppEntry(@"Kingdom Rush", @"Ironhide", @"Kingdom Rush"),
                RBAppEntry(@"Bloons TD 5", @"Ninja Kiwi", @"Bloons TD 5"),
                RBAppEntry(@"Pou", @"Zakeh", @"Pou")
            ]
        }
    ];
}

@end
