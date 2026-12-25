#import <Foundation/Foundation.h>

@interface RBInstaller : NSObject
+ (BOOL)installIPAAtPath:(NSString *)ipaPath error:(NSError **)error;
@end
