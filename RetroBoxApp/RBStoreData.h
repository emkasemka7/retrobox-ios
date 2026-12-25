#import <Foundation/Foundation.h>

@interface RBStoreData : NSObject
+ (NSArray *)collections;
+ (BOOL)isValidBetaCode:(NSString *)code;
@end
