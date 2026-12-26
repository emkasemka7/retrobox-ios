#import <Foundation/Foundation.h>

@interface RBInstaller : NSObject
+ (BOOL)installIPAAtPath:(NSString *)ipaPath error:(NSError **)error;
+ (BOOL)installDebAtPath:(NSString *)debPath error:(NSError **)error;
+ (BOOL)runUICache;
+ (BOOL)respring;
+ (BOOL)isAppInstalledWithName:(NSString *)appName bundleIdOut:(NSString **)bundleIdOut;
+ (BOOL)openAppWithBundleId:(NSString *)bundleId;

// Hooked by RetroBoxHelper
+ (BOOL)helperInstallDebAtPath:(NSString *)debPath;
+ (BOOL)helperRunUICache;
+ (BOOL)helperRespring;
@end
