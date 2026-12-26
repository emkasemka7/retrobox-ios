#import "RBArchiveClient.h"
#import "RBThemeManager.h"

static NSString *const kBaseRepoURL     = @"https://emkasemka7.github.io/retrobox-ios/";
static NSString *const kCatalogCacheKey = @"RBCatalogLastRefresh";
static NSString *const kTweaksCacheKey  = @"RBTweaksLastRefresh";
static NSTimeInterval const kCacheTTL   = 86400.0;

@interface RBArchiveClient ()
@property (nonatomic, strong) NSCache *iconCache;
@property (nonatomic, strong) NSMutableDictionary *pendingIconCallbacks;
@property (nonatomic, strong) NSString *iconDiskDir;
@property (nonatomic, strong) NSArray *catalogApps;
@property (nonatomic, strong) NSArray *tweaksList;
@property (nonatomic, strong) NSSet *installedPackages;
@end

@implementation RBArchiveClient

+ (instancetype)sharedClient {
    static RBArchiveClient *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[self alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _iconCache = [[NSCache alloc] init];
        _iconCache.countLimit = 100;
        _pendingIconCallbacks = [NSMutableDictionary dictionary];
        _installedPackages = [NSSet set];

        NSArray *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
        NSString *base = caches.count > 0 ? caches[0] : NSTemporaryDirectory();
        _iconDiskDir = [base stringByAppendingPathComponent:@"RBIcons"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_iconDiskDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
        [self loadCachedJSONFromDisk];
        [self refreshInstalledPackagesWithCompletion:nil];
    }
    return self;
}

- (BOOL)isHelperActive { return NO; }
- (NSDictionary *)helperHeadersForPath:(NSString *)path { return @{}; }
- (NSString *)repoBaseURL { return kBaseRepoURL; }

#pragma mark - Disk JSON Cache

- (NSString *)cacheFilePath:(NSString *)filename {
    NSArray *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *base = caches.count > 0 ? caches[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:filename];
}

- (void)loadCachedJSONFromDisk {
    NSData *catData = [NSData dataWithContentsOfFile:[self cacheFilePath:@"catalog.json"]];
    if (catData) {
        NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:catData options:0 error:nil];
        if ([obj isKindOfClass:[NSDictionary class]] && [obj[@"apps"] isKindOfClass:[NSArray class]]) {
            self.catalogApps = obj[@"apps"];
        }
    }
    NSData *twData = [NSData dataWithContentsOfFile:[self cacheFilePath:@"tweaks.json"]];
    if (twData) {
        NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:twData options:0 error:nil];
        if ([obj isKindOfClass:[NSDictionary class]] && [obj[@"tweaks"] isKindOfClass:[NSArray class]]) {
            self.tweaksList = obj[@"tweaks"];
        }
    }
}

- (NSArray *)cachedCatalogApps { return self.catalogApps ?: @[]; }
- (NSArray *)cachedTweaks { return self.tweaksList ?: @[]; }

- (void)loadCatalogWithForceRefresh:(BOOL)force completion:(void (^)(NSArray *apps))completion {
    NSTimeInterval last = [[NSUserDefaults standardUserDefaults] doubleForKey:kCatalogCacheKey];
    BOOL expired = ([[NSDate date] timeIntervalSince1970] - last) > kCacheTTL;
    if (!force && self.catalogApps.count > 0 && !expired) {
        if (completion) completion(self.catalogApps);
        return;
    }

    NSString *urlStr = [kBaseRepoURL stringByAppendingString:@"catalog.json"];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:20.0];
    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (data && !err) {
            NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([obj isKindOfClass:[NSDictionary class]] && [obj[@"apps"] isKindOfClass:[NSArray class]]) {
                self.catalogApps = obj[@"apps"];
                [data writeToFile:[self cacheFilePath:@"catalog.json"] atomically:YES];
                [[NSUserDefaults standardUserDefaults] setDouble:[[NSDate date] timeIntervalSince1970] forKey:kCatalogCacheKey];
            }
        }
        if (completion) completion(self.catalogApps ?: @[]);
    }];
}

- (void)loadTweaksWithForceRefresh:(BOOL)force completion:(void (^)(NSArray *tweaks))completion {
    NSTimeInterval last = [[NSUserDefaults standardUserDefaults] doubleForKey:kTweaksCacheKey];
    BOOL expired = ([[NSDate date] timeIntervalSince1970] - last) > kCacheTTL;
    if (!force && self.tweaksList.count > 0 && !expired) {
        if (completion) completion(self.tweaksList);
        return;
    }

    NSString *urlStr = [kBaseRepoURL stringByAppendingString:@"tweaks.json"];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:20.0];
    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (data && !err) {
            NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([obj isKindOfClass:[NSDictionary class]] && [obj[@"tweaks"] isKindOfClass:[NSArray class]]) {
                self.tweaksList = obj[@"tweaks"];
                [data writeToFile:[self cacheFilePath:@"tweaks.json"] atomically:YES];
                [[NSUserDefaults standardUserDefaults] setDouble:[[NSDate date] timeIntervalSince1970] forKey:kTweaksCacheKey];
            }
        }
        if (completion) completion(self.tweaksList ?: @[]);
    }];
}

#pragma mark - Installed dpkg Status

- (void)refreshInstalledPackagesWithCompletion:(void (^)(NSSet *packages))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NSMutableSet *set = [NSMutableSet set];
        NSString *status = [NSString stringWithContentsOfFile:@"/var/lib/dpkg/status"
                                                     encoding:NSUTF8StringEncoding
                                                        error:nil];
        if (status.length > 0) {
            NSArray *blocks = [status componentsSeparatedByString:@"\n\n"];
            for (NSString *block in blocks) {
                if ([block rangeOfString:@"Status: install ok installed"].location == NSNotFound) continue;
                NSArray *lines = [block componentsSeparatedByString:@"\n"];
                for (NSString *line in lines) {
                    if ([line hasPrefix:@"Package: "]) {
                        NSString *pkg = [[line substringFromIndex:9] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                        if (pkg.length > 0) [set addObject:[pkg lowercaseString]];
                        break;
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.installedPackages = set;
            if (completion) completion(set);
        });
    });
}

- (BOOL)isPackageInstalled:(NSString *)packageId {
    if (packageId.length == 0) return NO;
    return [self.installedPackages containsObject:[packageId lowercaseString]];
}

- (BOOL)isAppSyncInstalled {
    return ([self isPackageInstalled:@"net.angelxwind.appsyncunified"] ||
            [self isPackageInstalled:@"ai.akemi.appsyncunified"] ||
            [self isPackageInstalled:@"com.linusyang.appsyncunified"] ||
            [self isPackageInstalled:@"appsync"]);
}

#pragma mark - Smart Search & Synonyms

- (NSString *)normalizedSearchQuery:(NSString *)query {
    if (!query) return @"";
    NSString *s = [[query lowercaseString] stringByReplacingOccurrencesOfString:@":" withString:@" "];
    s = [s stringByReplacingOccurrencesOfString:@"-" withString:@" "];
    s = [s stringByReplacingOccurrencesOfString:@"_" withString:@" "];
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSDictionary *synonyms = @{
        @"gta sa": @"grand theft auto san andreas",
        @"гта са": @"grand theft auto san andreas",
        @"gta vc": @"grand theft auto vice city",
        @"gta 3": @"grand theft auto iii",
        @"гта": @"grand theft auto",
        @"gta": @"grand theft auto",
        @"fnaf": @"five nights at freddy",
        @"фнаф": @"five nights at freddy",
        @"mcpe": @"minecraft pocket edition",
        @"майнкрафт": @"minecraft pocket edition",
        @"pvz": @"plants vs zombies",
        @"растения против зомби": @"plants vs zombies",
        @"nfs": @"need for speed most wanted",
        @"нфс": @"need for speed most wanted",
        @"cod": @"call of duty",
        @"колда": @"call of duty",
        @"rr2": @"real racing 2",
        @"rr3": @"real racing 3",
        @"mc4": @"modern combat 4",
        @"nova": @"n.o.v.a",
        @"злые птицы": @"angry birds",
        @"ab": @"angry birds",
        @"свомпи": @"where's my water",
        @"как достать соседа": @"neighbours from hell",
        @"тока бока": @"toca",
        @"тока китчен": @"toca",
        @"панда": @"dr panda",
        @"лего": @"lego",
        @"рисование": @"drawing pad",
        @"симс": @"the sims",
        @"календарь": @"calendar",
        @"калькулятор": @"calculator",
        @"заметки": @"notes",
        @"камера": @"camera",
        @"погода": @"weather",
        @"часы": @"clock",
        @"музыка": @"music",
        @"браузер": @"browser"
    };

    return synonyms[s] ?: s;
}

- (NSArray *)searchLocalCatalogWithQuery:(NSString *)query {
    if (self.catalogApps.count == 0) return @[];
    NSString *norm = [self normalizedSearchQuery:query];
    if (norm.length == 0) return @[];
    NSArray *tokens = [norm componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

    NSMutableArray *hits = [NSMutableArray array];
    for (NSDictionary *app in self.catalogApps) {
        NSString *hay = [[NSString stringWithFormat:@"%@ %@", app[@"name"] ?: @"", app[@"dev"] ?: @""] lowercaseString];
        hay = [hay stringByReplacingOccurrencesOfString:@":" withString:@" "];
        hay = [hay stringByReplacingOccurrencesOfString:@"-" withString:@" "];
        BOOL allMatch = YES;
        for (NSString *t in tokens) {
            if (t.length == 0) continue;
            if ([hay rangeOfString:t].location == NSNotFound) {
                allMatch = NO;
                break;
            }
        }
        if (allMatch) [hits addObject:app];
        if (hits.count >= 60) break;
    }
    return hits;
}

- (BOOL)isCollectionItem:(NSDictionary *)doc {
    if (![doc isKindOfClass:[NSDictionary class]]) return NO;
    NSString *title = [[doc[@"title"] description] lowercaseString] ?: @"";
    NSString *ident = [[doc[@"identifier"] description] lowercaseString] ?: @"";
    NSString *haystack = [NSString stringWithFormat:@"%@ %@", title, ident];
    NSArray *markers = @[@"collection", @"pack", @"bundle", @"compilation", @"mega", @"dump", @"games", @"apps", @"archive", @"various", @"set", @"lot", @"all-"];
    for (NSString *m in markers) {
        if ([haystack rangeOfString:m].location != NSNotFound) return YES;
    }
    long long sizeBytes = [[doc[@"item_size"] description] longLongValue];
    return (sizeBytes >= 1500000000LL);
}

- (BOOL)isExcludedJunk:(NSString *)text {
    NSString *low = [text lowercaseString] ?: @"";
    NSArray *bad = @[@"android", @"apk", @"exe", @"windows", @"symbian", @"jar", @"j2me", @"cab", @"iso", @"dmg", @"pdf", @"keygen", @"crack", @"hack", @"virus", @"trojan", @"wp7", @"wp8", @".xap", @".sis", @"blackberry"];
    for (NSString *b in bad) {
        if ([low rangeOfString:b].location != NSNotFound) return YES;
    }
    return NO;
}

- (NSDictionary *)bestVersionForApp:(NSDictionary *)appInfo versions:(NSArray *)versions deviceIOS:(NSString *)iosVersion {
    if (versions.count == 0) return nil;
    float devOS = [iosVersion floatValue];
    NSDictionary *best = nil;
    float bestScore = -1.0f;
    for (NSDictionary *v in versions) {
        NSString *name = [[v[@"filename"] ?: v[@"v"] ?: @""] lowercaseString];
        if ([name rangeOfString:@"broken"].location != NSNotFound ||
            [name rangeOfString:@"encrypt"].location != NSNotFound ||
            [name rangeOfString:@"demo"].location != NSNotFound ||
            [name rangeOfString:@"lite"].location != NSNotFound) {
            continue;
        }
        float req = [v[@"ios"] floatValue];
        if (req > 0.0f && devOS > 0.0f && req > devOS) continue;
        float score = 10.0f;
        if (req > 0.0f && req <= devOS) score += 5.0f;
        NSString *pv = v[@"parsedVersion"] ?: v[@"v"];
        if (pv.length > 0) score += [pv floatValue] * 0.1f;
        if (score > bestScore) {
            bestScore = score;
            best = v;
        }
    }
    return best ?: versions[0];
}

#pragma mark - Network Fallback (strictly collection:ipaarchive)

- (NSString *)urlEncode:(NSString *)str {
    if (!str) return @"";
    CFStringRef encoded = CFURLCreateStringByAddingPercentEscapes(
        kCFAllocatorDefault,
        (__bridge CFStringRef)str,
        NULL,
        CFSTR("!*'();:@&=+$,/?%#[] "),
        kCFStringEncodingUTF8
    );
    return (__bridge_transfer NSString *)encoded;
}

- (NSString *)pathEncode:(NSString *)path {
    if (!path) return @"";
    NSArray *parts = [path componentsSeparatedByString:@"/"];
    NSMutableArray *encodedParts = [NSMutableArray arrayWithCapacity:parts.count];
    for (NSString *p in parts) {
        [encodedParts addObject:[self urlEncode:p]];
    }
    return [encodedParts componentsJoinedByString:@"/"];
}

- (void)searchArchiveWithQuery:(NSString *)query
                    completion:(void (^)(NSArray *items, NSError *error))completion {
    NSString *trimmed = [self normalizedSearchQuery:query];
    if (trimmed.length == 0) {
        if (completion) completion(@[], nil);
        return;
    }

    NSString *q = [NSString stringWithFormat:
        @"(title:(%@) OR identifier:(%@)) AND collection:ipaarchive AND mediatype:software AND NOT (android OR apk OR exe OR windows OR symbian OR jar OR j2me OR cab OR iso OR dmg OR pdf OR keygen OR crack OR hack OR virus OR trojan)",
        trimmed,
        trimmed
    ];
    NSString *urlStr = [NSString stringWithFormat:
        @"https://archive.org/advancedsearch.php?q=%@&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=item_size&sort[]=downloads+desc&rows=35&output=json",
        [self urlEncode:q]
    ];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:20.0];
    [req setValue:@"RetroBox/1.2" forHTTPHeaderField:@"User-Agent"];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (err || !data) {
            if (completion) completion(nil, err);
            return;
        }
        NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *docs = [root isKindOfClass:[NSDictionary class]] ? root[@"response"][@"docs"] : nil;
        if (![docs isKindOfClass:[NSArray class]]) docs = @[];

        NSMutableArray *clean = [NSMutableArray array];
        for (NSDictionary *doc in docs) {
            NSString *hay = [NSString stringWithFormat:@"%@ %@", doc[@"title"] ?: @"", doc[@"identifier"] ?: @""];
            if (![self isExcludedJunk:hay]) {
                [clean addObject:doc];
            }
        }
        if (completion) completion(clean, nil);
    }];
}

- (void)fetchVersionsForIdentifier:(NSString *)identifier
                        completion:(void (^)(NSArray *versions, NSError *error))completion {
    if (identifier.length == 0) {
        if (completion) completion(@[], nil);
        return;
    }

    NSString *urlStr = [NSString stringWithFormat:@"https://archive.org/metadata/%@/files", [self urlEncode:identifier]];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:25.0];
    [req setValue:@"RetroBox/1.2" forHTTPHeaderField:@"User-Agent"];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (err || !data) {
            if (completion) completion(nil, err);
            return;
        }
        NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *files = [root isKindOfClass:[NSDictionary class]] ? root[@"result"] : nil;
        if (![files isKindOfClass:[NSArray class]]) files = @[];

        NSMutableArray *ipaList = [NSMutableArray array];
        for (NSDictionary *file in files) {
            NSString *name = file[@"name"];
            if (![name isKindOfClass:[NSString class]]) continue;
            NSString *low = [name lowercaseString];
            if ([low rangeOfString:@"__macosx"].location != NSNotFound) continue;
            if (![low hasSuffix:@".ipa"]) continue;

            long long bytes = [[file[@"size"] description] longLongValue];
            double mb = (double)bytes / 1048576.0;
            NSString *prettySize = (mb >= 1.0)
                ? [NSString stringWithFormat:@"%.1f МБ", mb]
                : [NSString stringWithFormat:@"%.0f КБ", (double)bytes / 1024.0];

            NSString *dlURL = [NSString stringWithFormat:@"https://archive.org/download/%@/%@",
                               [self urlEncode:identifier], [self pathEncode:name]];
            [ipaList addObject:@{
                @"filename": [name lastPathComponent],
                @"size": prettySize,
                @"bytes": @(bytes),
                @"download_url": dlURL
            }];
            if (ipaList.count >= 60) break;
        }
        if (completion) completion(ipaList, nil);
    }];
}

#pragma mark - Disk Icon Cache + Deduplication

- (void)clearIconCache {
    [self.iconCache removeAllObjects];
    [[NSFileManager defaultManager] removeItemAtPath:self.iconDiskDir error:nil];
    [[NSFileManager defaultManager] createDirectoryAtPath:self.iconDiskDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [[NSURLCache sharedURLCache] removeAllCachedResponses];
}

- (NSString *)diskPathForKey:(NSString *)key {
    NSUInteger h = [key hash];
    return [self.iconDiskDir stringByAppendingPathComponent:[NSString stringWithFormat:@"ic_%lu.png", (unsigned long)h]];
}

- (void)finishIconKey:(NSString *)key image:(UIImage *)img {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (img && key) {
            [self.iconCache setObject:img forKey:key];
        }
        NSArray *callbacks = [self.pendingIconCallbacks[key] copy];
        [self.pendingIconCallbacks removeObjectForKey:key];
        for (void (^cb)(UIImage *) in callbacks) {
            cb(img);
        }
    });
}

- (void)fetchIconForAppName:(NSString *)name
                  archiveId:(NSString *)archiveId
                 completion:(void (^)(UIImage *image))completion {
    NSString *key = name.length > 0 ? name : (archiveId ?: @"");
    if (key.length == 0) {
        if (completion) completion(nil);
        return;
    }

    UIImage *mem = [self.iconCache objectForKey:key];
    if (mem) {
        if (completion) completion(mem);
        return;
    }

    if (completion) {
        NSMutableArray *list = self.pendingIconCallbacks[key];
        if (list) {
            [list addObject:[completion copy]];
            return;
        }
        self.pendingIconCallbacks[key] = [NSMutableArray arrayWithObject:[completion copy]];
    }

    NSString *diskPath = [self diskPathForKey:key];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NSData *diskData = [NSData dataWithContentsOfFile:diskPath];
        if (diskData) {
            UIImage *diskImg = [UIImage imageWithData:diskData];
            if (diskImg) {
                [self finishIconKey:key image:diskImg];
                return;
            }
        }

        NSString *searchStr = [NSString stringWithFormat:@"https://itunes.apple.com/search?term=%@&entity=software&limit=1", [self urlEncode:name ?: @""]];
        NSURL *surl = [NSURL URLWithString:searchStr];
        NSData *sdata = surl ? [NSData dataWithContentsOfURL:surl] : nil;
        NSString *artworkURL = nil;
        if (sdata) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:sdata options:0 error:nil];
            NSArray *results = [json isKindOfClass:[NSDictionary class]] ? json[@"results"] : nil;
            if (results.count > 0) {
                artworkURL = results[0][@"artworkUrl100"] ?: results[0][@"artworkUrl60"];
            }
        }

        if (artworkURL.length == 0 && archiveId.length > 0) {
            artworkURL = [NSString stringWithFormat:@"https://archive.org/services/img/%@", [self urlEncode:archiveId]];
        }

        UIImage *finalImg = nil;
        if (artworkURL.length > 0) {
            NSData *idata = [NSData dataWithContentsOfURL:[NSURL URLWithString:artworkURL]];
            if (idata) {
                finalImg = [UIImage imageWithData:idata];
                if (finalImg) {
                    [idata writeToFile:diskPath atomically:YES];
                }
            }
        }
        [self finishIconKey:key image:finalImg];
    });
}

@end
