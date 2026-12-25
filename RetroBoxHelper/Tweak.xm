#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonHMAC.h>

static NSString *const kRetroSecret  = @"RB_IOS_2026_KEY_CHANGE_ME";
static NSString *const kHelperVer    = @"1.0";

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
