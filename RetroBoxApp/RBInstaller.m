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

static NSSet *gRBInstalledBundleIDs = nil;
static NSSet *gRBInstalledAppNames = nil;
static NSDictionary *gRBNameToBundleID = nil;

+ (void)refreshInstalledAppsCache {
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (!cls || ![cls respondsToSelector:@selector(defaultWorkspace)]) return;
    id ws = [cls defaultWorkspace];
    if (!ws || ![ws respondsToSelector:@selector(allInstalledApplications)]) return;
    NSArray *apps = [ws allInstalledApplications];
    NSMutableSet *bids = [NSMutableSet setWithCapacity:apps.count];
    NSMutableSet *names = [NSMutableSet setWithCapacity:apps.count];
    NSMutableDictionary *map = [NSMutableDictionary dictionaryWithCapacity:apps.count];
    for (id proxy in apps) {
        NSString *bid = [proxy respondsToSelector:@selector(applicationIdentifier)] ? [proxy applicationIdentifier] : nil;
        NSString *loc = [proxy respondsToSelector:@selector(localizedName)] ? [[proxy localizedName] lowercaseString] : nil;
        if (bid.length > 0) [bids addObject:bid];
        if (loc.length > 0) {
            [names addObject:loc];
            if (bid.length > 0) map[loc] = bid;
        }
    }
    @synchronized(self) {
        gRBInstalledBundleIDs = [bids copy];
        gRBInstalledAppNames = [names copy];
        gRBNameToBundleID = [map copy];
    }
}

+ (NSSet *)installedBundleIDs {
    @synchronized(self) {
        if (!gRBInstalledBundleIDs) {
            [self refreshInstalledAppsCache];
        }
        return gRBInstalledBundleIDs ?: [NSSet set];
    }
}

+ (NSSet *)installedAppNames {
    @synchronized(self) {
        if (!gRBInstalledAppNames) {
            [self refreshInstalledAppsCache];
        }
        return gRBInstalledAppNames ?: [NSSet set];
    }
}

+ (NSString *)installedBundleIdForAppName:(NSString *)appName {
    if (appName.length == 0) return nil;
    NSDictionary *map = nil;
    @synchronized(self) {
        if (!gRBNameToBundleID) {
            [self refreshInstalledAppsCache];
        }
        map = gRBNameToBundleID;
    }
    NSString *target = [appName lowercaseString];
    NSString *exact = map[target];
    if (exact.length > 0) return exact;
    if (target.length >= 4) {
        for (NSString *loc in map) {
            if ([loc rangeOfString:target].location != NSNotFound) {
                return map[loc];
            }
        }
    }
    return nil;
}

+ (BOOL)isAppInstalledWithName:(NSString *)appName bundleIdOut:(NSString **)bundleIdOut {
    NSString *bid = [self installedBundleIdForAppName:appName];
    if (bid.length > 0) {
        if (bundleIdOut) *bundleIdOut = bid;
        return YES;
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
