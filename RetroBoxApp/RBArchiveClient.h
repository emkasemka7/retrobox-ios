#import <UIKit/UIKit.h>

@interface RBArchiveClient : NSObject

+ (instancetype)sharedClient;

- (BOOL)isHelperActive;
- (NSDictionary *)helperHeadersForPath:(NSString *)path;

- (NSString *)repoBaseURL;

// Catalog & Tweaks (cached on disk, 24h refresh)
- (NSArray *)cachedCatalogApps;
- (void)loadCatalogWithForceRefresh:(BOOL)force completion:(void (^)(NSArray *apps))completion;
- (NSArray *)searchLocalCatalogWithQuery:(NSString *)query;

- (NSArray *)cachedTweaks;
- (void)loadTweaksWithForceRefresh:(BOOL)force completion:(void (^)(NSArray *tweaks))completion;

// Installed dpkg packages
- (void)refreshInstalledPackagesWithCompletion:(void (^)(NSSet *packages))completion;
- (BOOL)isPackageInstalled:(NSString *)packageId;
- (BOOL)isAppSyncInstalled;

// Smart search helpers
- (NSString *)normalizedSearchQuery:(NSString *)query;
- (BOOL)isCollectionItem:(NSDictionary *)doc;
- (NSDictionary *)bestVersionForApp:(NSDictionary *)appInfo versions:(NSArray *)versions deviceIOS:(NSString *)iosVersion;

// Network fallback (strictly collection:ipaarchive)
- (void)searchArchiveWithQuery:(NSString *)query
                    completion:(void (^)(NSArray *items, NSError *error))completion;

- (void)fetchVersionsForIdentifier:(NSString *)identifier
                        completion:(void (^)(NSArray *versions, NSError *error))completion;

// Disk + memory icon cache with dedupe
- (void)clearIconCache;
- (void)fetchIconForAppName:(NSString *)name
                  archiveId:(NSString *)archiveId
                 completion:(void (^)(UIImage *image))completion;

@end
