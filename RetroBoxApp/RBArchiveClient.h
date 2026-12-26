#import <UIKit/UIKit.h>

@interface RBArchiveClient : NSObject

+ (instancetype)sharedClient;

- (BOOL)isHelperActive;
- (NSDictionary *)helperHeadersForPath:(NSString *)path;

- (void)clearIconCache;
- (BOOL)isCollectionItem:(NSDictionary *)doc;

- (void)searchArchiveWithQuery:(NSString *)query
                    completion:(void (^)(NSArray *items, NSError *error))completion;

- (void)fetchVersionsForIdentifier:(NSString *)identifier
                        completion:(void (^)(NSArray *versions, NSError *error))completion;

- (void)fetchIconForAppName:(NSString *)name
                  archiveId:(NSString *)archiveId
                 completion:(void (^)(UIImage *image))completion;

@end
