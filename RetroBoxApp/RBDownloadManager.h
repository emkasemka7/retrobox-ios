#import <Foundation/Foundation.h>

extern NSString *const RBDownloadProgressNotification;

@interface RBDownloadManager : NSObject <NSURLConnectionDataDelegate>

+ (instancetype)sharedManager;

@property (nonatomic, readonly) BOOL isBusy;
@property (nonatomic, readonly) NSString *currentTitle;
@property (nonatomic, readonly) NSString *currentStatus;
@property (nonatomic, readonly) float progress;
@property (nonatomic, readonly) NSArray *history;

- (void)startDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString;
- (void)cancelCurrentDownload;

@end
