#import <Foundation/Foundation.h>

extern NSString *const RBDownloadProgressNotification;
extern NSString *const RBDownloadStateNotification;

@interface RBDownloadManager : NSObject <NSURLConnectionDataDelegate>

+ (instancetype)sharedManager;

@property (nonatomic, readonly) BOOL isBusy;
@property (nonatomic, readonly) NSString *currentTitle;
@property (nonatomic, readonly) NSString *currentStatus;
@property (nonatomic, readonly) float progress;
@property (nonatomic, readonly) NSArray *queue;
@property (nonatomic, readonly) NSArray *history;
@property (nonatomic, readonly) NSArray *failedItems;

- (void)startDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString;
- (void)enqueueDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString isDeb:(BOOL)isDeb;
- (void)enqueueBatchItems:(NSArray *)items;
- (void)cancelCurrentDownload;
- (void)retryFailedItemAtIndex:(NSUInteger)index;
- (void)retryAllFailedItems;

@end
