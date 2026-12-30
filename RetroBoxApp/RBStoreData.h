#import <Foundation/Foundation.h>

extern NSString *const RBFavoritesDidChangeNotification;

@interface RBStoreData : NSObject
+ (NSArray *)collections;
+ (NSArray *)collectionsForChildMode:(BOOL)childMode;
+ (NSArray *)allUniqueAppsForChildMode:(BOOL)childMode;
+ (BOOL)isValidBetaCode:(NSString *)code;

// Favorites ("Избранное") persisted in NSUserDefaults
+ (BOOL)isFavoriteApp:(NSString *)appName;
+ (BOOL)toggleFavoriteApp:(NSString *)appName;
+ (NSArray *)allFavoriteAppNames;
@end
