#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonHMAC.h>
#import <spawn.h>
#import <sys/wait.h>

extern char **environ;

static NSString *const kRetroSecret = @"RB_IOS_2026_KEY_CHANGE_ME";
static NSString *const kHelperVer   = @"1.1";

static NSString *rb_hmac(NSString *data, NSString *key) {
    const char *cKey  = [key UTF8String];
    const char *cData = [data UTF8String];
    unsigned char out[CC_SHA256_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA256, cKey, strlen(cKey), cData, strlen(cData), out);

    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", out[i]];
    }
    return hex;
}

static int rb_spawn_cmd(const char *path, const char *arg1, const char *arg2) {
    pid_t pid = 0;
    const char *argv[4];
    argv[0] = path;
    argv[1] = arg1;
    argv[2] = arg2;
    argv[3] = NULL;
    int st = posix_spawn(&pid, path, NULL, NULL, (char *const *)argv, environ);
    if (st != 0) return st;
    int status = 0;
    waitpid(pid, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

%hook RBArchiveClient

- (BOOL)isHelperActive {
    return YES;
}

- (NSDictionary *)helperHeadersForPath:(NSString *)path {
    NSString *ts = [NSString stringWithFormat:@"%.0f", [[NSDate date] timeIntervalSince1970]];
    NSString *sig = rb_hmac([NSString stringWithFormat:@"%@:%@", path ?: @"", ts], kRetroSecret);
    return @{
        @"X-RetroBox-Helper": kHelperVer,
        @"X-RetroBox-Time": ts,
        @"X-RetroBox-Sig": sig
    };
}

%end

%hook RBInstaller

+ (BOOL)helperInstallDebAtPath:(NSString *)debPath {
    if (debPath.length == 0) return NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:debPath]) return NO;
    if (![[debPath lowercaseString] hasSuffix:@".deb"]) return NO;
    int rc = rb_spawn_cmd("/usr/bin/dpkg", "-i", [debPath fileSystemRepresentation]);
    return (rc == 0);
}

+ (BOOL)helperRunUICache {
    int rc = rb_spawn_cmd("/usr/bin/uicache", NULL, NULL);
    return (rc == 0);
}

+ (BOOL)helperRespring {
    int rc = rb_spawn_cmd("/usr/bin/killall", "-9", "SpringBoard");
    return (rc == 0);
}

%end
