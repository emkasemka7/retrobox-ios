#import "RBInstaller.h"
#import <UIKit/UIKit.h>
#import <dlfcn.h>

@interface LSApplicationProxy : NSObject
- (NSString *)applicationIdentifier;
- (NSString *)localizedName;
@end

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)installApplication:(NSURL *)path withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
- (NSArray *)allInstalledApplications;
@end

typedef int (*MobileInstallationInstallFunc)(
    CFStringRef path,
    CFDictionaryRef parameters,
    void *callback,
    CFStringRef backpath
);

@implementation RBInstaller

+ (BOOL)installIPAAtPath:(NSString *)ipaPath error:(NSError **)error {
    if (![[NSFileManager defaultManager] fileExistsAtPath:ipaPath]) {
        if (error) {
            *error = [NSError errorWithDomain:@"RetroBox"
                                         code:404
                                     userInfo:@{NSLocalizedDescriptionKey: @"Файл IPA не найден"}];
        }
        return NO;
    }

    float os = [[[UIDevice currentDevice] systemVersion] floatValue];
    if (os >= 8.0f) {
        Class cls = NSClassFromString(@"LSApplicationWorkspace");
        LSApplicationWorkspace *ws = [cls defaultWorkspace];
        NSDictionary *options = @{@"PackageType": @"User"};
        BOOL ok = [ws installApplication:[NSURL fileURLWithPath:ipaPath] withOptions:options];
        if (!ok && error) {
            *error = [NSError errorWithDomain:@"RetroBox"
                                         code:1
                                     userInfo:@{NSLocalizedDescriptionKey: @"Ошибка установки. Проверьте, установлен ли AppSync Unified."}];
        }
        return ok;
    }

    void *lib = dlopen("/System/Library/PrivateFrameworks/MobileInstallation.framework/MobileInstallation", RTLD_LAZY);
    if (!lib) {
        if (error) {
            *error = [NSError errorWithDomain:@"RetroBox"
                                         code:2
                                     userInfo:@{NSLocalizedDescriptionKey: @"Не удалось загрузить MobileInstallation"}];
        }
        return NO;
    }
    MobileInstallationInstallFunc fn = (MobileInstallationInstallFunc)dlsym(lib, "MobileInstallationInstall");
    NSDictionary *params = @{@"ApplicationType": @"User"};
    int res = fn ? fn((__bridge CFStringRef)ipaPath, (__bridge CFDictionaryRef)params, NULL, NULL) : -1;
    dlclose(lib);

    if (res != 0 && error) {
        NSString *msg = [NSString stringWithFormat:@"Ошибка установки (код %d). Проверьте AppSync.", res];
        *error = [NSError errorWithDomain:@"RetroBox"
                                     code:res
                                 userInfo:@{NSLocalizedDescriptionKey: msg}];
    }
    return (res == 0);
}

+ (BOOL)helperInstallDebAtPath:(NSString *)debPath {
    return NO;
}

+ (BOOL)helperRunUICache {
    return NO;
}

+ (BOOL)helperRespring {
    return NO;
}

+ (BOOL)installDebAtPath:(NSString *)debPath error:(NSError **)error {
    BOOL ok = [self helperInstallDebAtPath:debPath];
    if (!ok && error) {
        *error = [NSError errorWithDomain:@"RetroBox"
                                     code:10
                                 userInfo:@{NSLocalizedDescriptionKey: @"Не удалось установить .deb. Убедитесь, что активен модуль RetroBox Helper."}];
    }
    return ok;
}

+ (BOOL)runUICache {
    return [self helperRunUICache];
}

+ (BOOL)respring {
    return [self helperRespring];
}

+ (BOOL)isAppInstalledWithName:(NSString *)appName bundleIdOut:(NSString **)bundleIdOut {
    if (appName.length == 0) return NO;
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (!cls || ![cls respondsToSelector:@selector(defaultWorkspace)]) return NO;
    id ws = [cls defaultWorkspace];
    if (![ws respondsToSelector:@selector(allInstalledApplications)]) return NO;
    NSArray *apps = [ws allInstalledApplications];
    NSString *target = [appName lowercaseString];
    for (id proxy in apps) {
        NSString *loc = [proxy respondsToSelector:@selector(localizedName)] ? [[proxy localizedName] lowercaseString] : nil;
        if (loc && ([loc isEqualToString:target] || ([target length] >= 4 && [loc rangeOfString:target].location != NSNotFound))) {
            if (bundleIdOut && [proxy respondsToSelector:@selector(applicationIdentifier)]) {
                *bundleIdOut = [proxy applicationIdentifier];
            }
            return YES;
        }
    }
    return NO;
}

+ (BOOL)openAppWithBundleId:(NSString *)bundleId {
    if (bundleId.length == 0) return NO;
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (!cls || ![cls respondsToSelector:@selector(defaultWorkspace)]) return NO;
    id ws = [cls defaultWorkspace];
    if ([ws respondsToSelector:@selector(openApplicationWithBundleID:)]) {
        return [ws openApplicationWithBundleID:bundleId];
    }
    return NO;
}

@end
