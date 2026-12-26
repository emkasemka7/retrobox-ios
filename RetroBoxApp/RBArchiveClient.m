#import "RBArchiveClient.h"
#import "RBThemeManager.h"

@interface RBArchiveClient ()
@property (nonatomic, strong) NSCache *iconCache;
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
        _iconCache.countLimit = 120;
    }
    return self;
}

// Перехватываются хелпером RetroBoxHelper
- (BOOL)isHelperActive {
    return NO;
}

- (NSDictionary *)helperHeadersForPath:(NSString *)path {
    return @{};
}

- (void)clearIconCache {
    [self.iconCache removeAllObjects];
    [[NSURLCache sharedURLCache] removeAllCachedResponses];
}

- (BOOL)isCollectionItem:(NSDictionary *)doc {
    if (![doc isKindOfClass:[NSDictionary class]]) {
        return NO;
    }
    NSString *title = [[doc[@"title"] description] lowercaseString] ?: @"";
    NSString *ident = [[doc[@"identifier"] description] lowercaseString] ?: @"";
    NSString *haystack = [NSString stringWithFormat:@"%@ %@", title, ident];

    NSArray *markers = @[
        @"collection", @"pack", @"bundle", @"compilation",
        @"mega", @"dump", @"games", @"apps", @"archive",
        @"various", @"set", @"lot", @"all-"
    ];
    for (NSString *m in markers) {
        if ([haystack rangeOfString:m].location != NSNotFound) {
            return YES;
        }
    }

    // Large item size (> 1.5 GB) usually indicates a multi-app pack/dump
    long long sizeBytes = [[doc[@"item_size"] description] longLongValue];
    if (sizeBytes >= 1500000000LL) {
        return YES;
    }
    return NO;
}

- (BOOL)isExcludedNonIOSItem:(NSDictionary *)doc {
    NSString *title = [[doc[@"title"] description] lowercaseString] ?: @"";
    NSString *ident = [[doc[@"identifier"] description] lowercaseString] ?: @"";
    NSString *haystack = [NSString stringWithFormat:@"%@ %@", title, ident];

    NSArray *bad = @[
        @"apk", @"android", @"symbian", @"j2me",
        @"blackberry", @"windows phone", @"wp7", @"wp8",
        @".sis", @".xap", @".jar", @".exe"
    ];
    for (NSString *b in bad) {
        if ([haystack rangeOfString:b].location != NSNotFound) {
            return YES;
        }
    }
    return NO;
}

- (NSString *)urlEncode:(NSString *)str {
    if (!str) {
        return @"";
    }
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
    if (!path) {
        return @"";
    }
    NSArray *parts = [path componentsSeparatedByString:@"/"];
    NSMutableArray *encodedParts = [NSMutableArray arrayWithCapacity:parts.count];
    for (NSString *p in parts) {
        [encodedParts addObject:[self urlEncode:p]];
    }
    return [encodedParts componentsJoinedByString:@"/"];
}

- (void)searchArchiveWithQuery:(NSString *)query
                    completion:(void (^)(NSArray *items, NSError *error))completion {
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [query stringByTrimmingCharactersInSet:ws];
    if (trimmed.length == 0) {
        if (completion) {
            completion(@[], nil);
        }
        return;
    }
BOOL strict = [RBThemeManager sharedManager].strictIOSOnly;
NSString *excludeClause = strict ? @" AND NOT (apk OR android OR symbian OR j2me OR java OR xap)" : @"";

    NSString *q = [NSString stringWithFormat:
        @"(title:(%@) OR identifier:(%@)) AND (collection:ipaarchive OR collection:phonesoftware) AND mediatype:software%@",
        trimmed,
        trimmed,
        excludeClause
    ];

    NSString *urlStr = [NSString stringWithFormat:
        @"https://archive.org/advancedsearch.php?q=%@&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=item_size&sort[]=downloads+desc&rows=25&output=json",
        [self urlEncode:q]
    ];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:20.0];
    [req setValue:@"RetroBox-iOS/1.1" forHTTPHeaderField:@"User-Agent"];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (err || !data) {
            if (completion) {
                completion(nil, err);
            }
            return;
        }

        NSError *jsonErr = nil;
        NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonErr];
        if (jsonErr || ![root isKindOfClass:[NSDictionary class]]) {
            if (completion) {
                completion(nil, jsonErr);
            }
            return;
        }

        NSArray *docs = root[@"response"][@"docs"];
        if (![docs isKindOfClass:[NSArray class]]) {
            docs = @[];
        }

if (strict) {
NSMutableArray *filtered = [NSMutableArray array];
for (NSDictionary *doc in docs) {
if (![self isExcludedNonIOSItem:doc]) {
[filtered addObject:doc];
}
}
docs = filtered;
}
        if (completion) {
            completion(docs, nil);
        }
    }];
}

- (void)fetchVersionsForIdentifier:(NSString *)identifier
                        completion:(void (^)(NSArray *versions, NSError *error))completion {
    if (identifier.length == 0) {
        if (completion) {
            completion(@[], nil);
        }
        return;
    }

    NSString *urlStr = [NSString stringWithFormat:
        @"https://archive.org/metadata/%@/files",
        [self urlEncode:identifier]
    ];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:urlStr]
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:25.0];
    [req setValue:@"RetroBox-iOS/1.1" forHTTPHeaderField:@"User-Agent"];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (err || !data) {
            if (completion) {
                completion(nil, err);
            }
            return;
        }

        NSError *jsonErr = nil;
        NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonErr];
        NSArray *files = [root isKindOfClass:[NSDictionary class]] ? root[@"result"] : nil;
        if (jsonErr || ![files isKindOfClass:[NSArray class]]) {
            if (completion) {
                completion(nil, jsonErr);
            }
            return;
        }

        NSMutableArray *ipaList = [NSMutableArray array];
        for (NSDictionary *file in files) {
            NSString *name = file[@"name"];
            if (![name isKindOfClass:[NSString class]]) {
                continue;
            }
            if (![[name lowercaseString] hasSuffix:@".ipa"]) {
                continue;
            }

            NSString *sizeStr = [file[@"size"] description] ?: @"0";
            long long bytes = [sizeStr longLongValue];
            double mb = (double)bytes / (1024.0 * 1024.0);
            NSString *prettySize = (mb >= 1.0)
                ? [NSString stringWithFormat:@"%.1f МБ", mb]
                : [NSString stringWithFormat:@"%.0f КБ", (double)bytes / 1024.0];

            NSString *dlURL = [NSString stringWithFormat:
                @"https://archive.org/download/%@/%@",
                [self urlEncode:identifier],
                [self pathEncode:name]
            ];

            [ipaList addObject:@{
                @"filename": [name lastPathComponent],
                @"fullpath": name,
                @"size": prettySize,
                @"bytes": @(bytes),
                @"download_url": dlURL
            }];

            if (ipaList.count >= 60) {
                break;
            }
        }

        if (completion) {
            completion(ipaList, nil);
        }
    }];
}

- (void)downloadImageFromURLString:(NSString *)urlStr
                          cacheKey:(NSString *)key
                        completion:(void (^)(UIImage *image))completion {
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        if (completion) {
            completion(nil);
        }
        return;
    }

    NSURLRequest *req = [NSURLRequest requestWithURL:url
                                         cachePolicy:NSURLRequestReturnCacheDataElseLoad
                                     timeoutInterval:12.0];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        UIImage *img = (data && !err) ? [UIImage imageWithData:data] : nil;
        if (img && key) {
            [self.iconCache setObject:img forKey:key];
        }
        if (completion) {
            completion(img);
        }
    }];
}

- (void)fetchIconForAppName:(NSString *)name
                  archiveId:(NSString *)archiveId
                 completion:(void (^)(UIImage *image))completion {
    NSString *key = name.length > 0 ? name : (archiveId ?: @"");
    UIImage *cached = [self.iconCache objectForKey:key];
    if (cached) {
        if (completion) {
            completion(cached);
        }
        return;
    }

    NSString *searchStr = [NSString stringWithFormat:
        @"https://itunes.apple.com/search?term=%@&entity=software&limit=1",
        [self urlEncode:name ?: @""]
    ];

    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:searchStr]
                                         cachePolicy:NSURLRequestReturnCacheDataElseLoad
                                     timeoutInterval:10.0];

    [NSURLConnection sendAsynchronousRequest:req
                                       queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        NSString *artworkURL = nil;
        if (data && !err) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSArray *results = [json isKindOfClass:[NSDictionary class]] ? json[@"results"] : nil;
            if (results.count > 0) {
                NSDictionary *first = results[0];
                artworkURL = first[@"artworkUrl100"] ?: first[@"artworkUrl60"];
            }
        }

        if (artworkURL.length > 0) {
            [self downloadImageFromURLString:artworkURL cacheKey:key completion:completion];
        } else if (archiveId.length > 0) {
            NSString *fallback = [NSString stringWithFormat:
                @"https://archive.org/services/img/%@",
                [self urlEncode:archiveId]
            ];
            [self downloadImageFromURLString:fallback cacheKey:key completion:completion];
        } else if (completion) {
            completion(nil);
        }
    }];
}

@end
