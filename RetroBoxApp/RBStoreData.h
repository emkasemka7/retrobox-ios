#import <Foundation/Foundation.h>

@interface RBStoreData : NSObject
+ (NSArray *)collections;
+ (NSArray *)collectionsForChildMode:(BOOL)childMode;
+ (BOOL)isValidBetaCode:(NSString *)code;
@end
