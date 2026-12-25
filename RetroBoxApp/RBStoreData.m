#import "RBStoreData.h"

@implementation RBStoreData

+ (BOOL)isValidBetaCode:(NSString *)code {
    if (!code) {
        return NO;
    }
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *clean = [[code stringByTrimmingCharactersInSet:ws] uppercaseString];
    NSArray *valid = @[
        @"RETRO-BETA-26",
        @"RETROBOX-2026",
        @"RB-TEST-01"
    ];
    return [valid containsObject:clean];
}

+ (NSArray *)collections {
    return @[
        @{
            @"title": @"Отлично идут на iPad",
            @"apps": @[
                @{
                    @"name": @"Angry Birds",
                    @"developer": @"Rovio",
                    @"itunesQuery": @"Angry Birds",
                    @"archiveId": @"angry-birds-1.0_202512",
                    @"searchQuery": @"Angry Birds"
                },
                @{
                    @"name": @"Plants vs. Zombies",
                    @"developer": @"PopCap",
                    @"itunesQuery": @"Plants vs Zombies",
                    @"searchQuery": @"Plants vs Zombies"
                },
                @{
                    @"name": @"Bad Piggies",
                    @"developer": @"Rovio",
                    @"itunesQuery": @"Bad Piggies",
                    @"searchQuery": @"Bad Piggies"
                },
                @{
                    @"name": @"Where's My Water?",
                    @"developer": @"Disney",
                    @"itunesQuery": @"Wheres My Water",
                    @"searchQuery": @"Where's My Water"
                }
            ]
        },
        @{
            @"title": @"Классика детства",
            @"apps": @[
                @{
                    @"name": @"Subway Surfers",
                    @"developer": @"Kiloo",
                    @"itunesQuery": @"Subway Surfers",
                    @"archiveId": @"subway-surfers-1.14.1-i-os-5.0",
                    @"searchQuery": @"Subway Surfers"
                },
                @{
                    @"name": @"Cut the Rope",
                    @"developer": @"ZeptoLab",
                    @"itunesQuery": @"Cut the Rope",
                    @"searchQuery": @"Cut the Rope"
                },
                @{
                    @"name": @"Fruit Ninja",
                    @"developer": @"Halfbrick",
                    @"itunesQuery": @"Fruit Ninja",
                    @"searchQuery": @"Fruit Ninja"
                },
                @{
                    @"name": @"Temple Run",
                    @"developer": @"Imangi",
                    @"itunesQuery": @"Temple Run",
                    @"searchQuery": @"Temple Run"
                }
            ]
        },
        @{
            @"title": @"Windows → iPhone",
            @"apps": @[
                @{
                    @"name": @"GTA: San Andreas",
                    @"developer": @"Rockstar Games",
                    @"itunesQuery": @"Grand Theft Auto San Andreas",
                    @"searchQuery": @"San Andreas"
                },
                @{
                    @"name": @"Max Payne Mobile",
                    @"developer": @"Rockstar Games",
                    @"itunesQuery": @"Max Payne Mobile",
                    @"searchQuery": @"Max Payne"
                },
                @{
                    @"name": @"The Sims 3",
                    @"developer": @"Electronic Arts",
                    @"itunesQuery": @"The Sims 3",
                    @"searchQuery": @"Sims 3"
                },
                @{
                    @"name": @"Mirror's Edge",
                    @"developer": @"Electronic Arts",
                    @"itunesQuery": @"Mirrors Edge",
                    @"searchQuery": @"Mirror's Edge"
                }
            ]
        },
        @{
            @"title": @"Гонки",
            @"apps": @[
                @{
                    @"name": @"Real Racing",
                    @"developer": @"Firemint",
                    @"itunesQuery": @"Real Racing",
                    @"searchQuery": @"Real Racing"
                },
                @{
                    @"name": @"Asphalt 7: Heat",
                    @"developer": @"Gameloft",
                    @"itunesQuery": @"Asphalt 8",
                    @"searchQuery": @"Asphalt"
                },
                @{
                    @"name": @"Need for Speed: Most Wanted",
                    @"developer": @"Electronic Arts",
                    @"itunesQuery": @"Need for Speed Most Wanted",
                    @"searchQuery": @"Need for Speed"
                },
                @{
                    @"name": @"Hill Climb Racing",
                    @"developer": @"Fingersoft",
                    @"itunesQuery": @"Hill Climb Racing",
                    @"searchQuery": @"Hill Climb Racing"
                }
            ]
        },
        @{
            @"title": @"Стрелялки",
            @"apps": @[
                @{
                    @"name": @"Dead Trigger",
                    @"developer": @"MADFINGER Games",
                    @"itunesQuery": @"Dead Trigger",
                    @"searchQuery": @"Dead Trigger"
                },
                @{
                    @"name": @"Modern Combat 4",
                    @"developer": @"Gameloft",
                    @"itunesQuery": @"Modern Combat",
                    @"searchQuery": @"Modern Combat"
                },
                @{
                    @"name": @"N.O.V.A. 3",
                    @"developer": @"Gameloft",
                    @"itunesQuery": @"NOVA Legacy",
                    @"searchQuery": @"NOVA 3"
                },
                @{
                    @"name": @"Call of Duty: Zombies",
                    @"developer": @"Activision",
                    @"itunesQuery": @"Call of Duty",
                    @"searchQuery": @"Call of Duty"
                }
            ]
        }
    ];
}

@end
