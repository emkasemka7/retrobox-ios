#import "RBInstaller.h"
#import <UIKit/UIKit.h>
#import <dlfcn.h>

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)installApplication:(NSURL *)path withOptions:(NSDictionary *)options;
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
                                     userInfo:@{
                NSLocalizedDescriptionKey: @"Файл IPA не найден"
            }];
        }
        return NO;
    }

    float os = [[[UIDevice currentDevice] systemVersion] floatValue];

    // iOS 8–10 -> LSApplicationWorkspace
    if (os >= 8.0f) {
        Class cls = NSClassFromString(@"LSApplicationWorkspace");
        LSApplicationWorkspace *ws = [cls defaultWorkspace];
        NSDictionary *options = @{
            @"PackageType": @"User"
        };
        BOOL ok = [ws installApplication:[NSURL fileURLWithPath:ipaPath] withOptions:options];
        if (!ok && error) {
            *error = [NSError errorWithDomain:@"RetroBox"
                                         code:1
                                     userInfo:@{
                NSLocalizedDescriptionKey: @"Ошибка установки. Проверьте, установлен ли AppSync Unified."
            }];
        }
        return ok;
    }

    // iOS 6–7 -> MobileInstallation.framework
    void *lib = dlopen(
        "/System/Library/PrivateFrameworks/MobileInstallation.framework/MobileInstallation",
        RTLD_LAZY
    );
    if (!lib) {
        if (error) {
            *error = [NSError errorWithDomain:@"RetroBox"
                                         code:2
                                     userInfo:@{
                NSLocalizedDescriptionKey: @"Не удалось загрузить MobileInstallation"
            }];
        }
        return NO;
    }

    MobileInstallationInstallFunc fn = (MobileInstallationInstallFunc)dlsym(lib, "MobileInstallationInstall");
    NSDictionary *params = @{
        @"ApplicationType": @"User"
    };
    int res = fn ? fn((__bridge CFStringRef)ipaPath, (__bridge CFDictionaryRef)params, NULL, NULL) : -1;
    dlclose(lib);

    if (res != 0 && error) {
        NSString *msg = [NSString stringWithFormat:@"Ошибка установки (код %d). Проверьте AppSync.", res];
        *error = [NSError errorWithDomain:@"RetroBox"
                                     code:res
                                 userInfo:@{
            NSLocalizedDescriptionKey: msg
        }];
    }

    return (res == 0);
}

@end
