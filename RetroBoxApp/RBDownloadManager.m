#import "RBDownloadManager.h"
#import "RBInstaller.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NSString *const RBDownloadProgressNotification = @"RBDownloadProgressNotification";
NSString *const RBDownloadStateNotification    = @"RBDownloadStateNotification";

@interface RBDownloadManager ()
@property (nonatomic, strong) NSURLConnection *connection;
@property (nonatomic, strong) NSFileHandle *fileHandle;
@property (nonatomic, strong) NSString *localPath;
@property (nonatomic, assign) BOOL currentIsDeb;
@property (nonatomic, assign) long long expectedBytes;
@property (nonatomic, assign) long long receivedBytes;
@property (nonatomic, assign) CFTimeInterval lastProgressPost;
@property (nonatomic, strong) NSMutableArray *queueMutable;
@property (nonatomic, strong) NSMutableArray *historyMutable;
@property (nonatomic, strong) NSMutableArray *failedMutable;
@property (nonatomic, strong) NSString *currentURLString;
@property (nonatomic, readwrite) BOOL isBusy;
@property (nonatomic, readwrite) NSString *currentTitle;
@property (nonatomic, readwrite) NSString *currentStatus;
@property (nonatomic, readwrite) float progress;
@end

@implementation RBDownloadManager

+ (instancetype)sharedManager {
    static RBDownloadManager *m = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        m = [[self alloc] init];
    });
    return m;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queueMutable = [NSMutableArray array];
        _historyMutable = [NSMutableArray array];
        _failedMutable = [NSMutableArray array];
    }
    return self;
}

- (NSArray *)queue {
    return [self.queueMutable copy];
}

- (NSArray *)history {
    return [self.historyMutable copy];
}

- (NSArray *)failedItems {
    return [self.failedMutable copy];
}

- (void)notifyState {
    [[NSNotificationCenter defaultCenter] postNotificationName:RBDownloadStateNotification object:self];
    [[NSNotificationCenter defaultCenter] postNotificationName:RBDownloadProgressNotification object:self];
}

- (void)notifyProgressThrottled:(BOOL)force {
    CFTimeInterval now = CACurrentMediaTime();
    if (!force && (now - self.lastProgressPost) < 0.25) {
        return;
    }
    self.lastProgressPost = now;
    [[NSNotificationCenter defaultCenter] postNotificationName:RBDownloadProgressNotification object:self];
}

- (void)startDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString {
    [self enqueueDownloadWithTitle:title urlString:urlString isDeb:NO];
}

- (void)enqueueDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString isDeb:(BOOL)isDeb {
    if (urlString.length == 0) return;
    NSDictionary *item = @{
        @"title": title ?: @"Приложение",
        @"url": urlString,
        @"isDeb": @(isDeb)
    };
    [self.queueMutable addObject:item];
    [self notifyState];
    if (!self.isBusy) {
        [self startNextIfNeeded];
    }
}

- (void)enqueueBatchItems:(NSArray *)items {
    if (items.count == 0) return;
    for (NSDictionary *it in items) {
        NSString *u = it[@"url"];
        if (u.length == 0) continue;
        [self.queueMutable addObject:@{
            @"title": it[@"title"] ?: @"Приложение",
            @"url": u,
            @"isDeb": @(NO)
        }];
    }
    [self notifyState];
    if (!self.isBusy) {
        [self startNextIfNeeded];
    }
}

- (void)startNextIfNeeded {
    if (self.isBusy) return;
    if (self.queueMutable.count == 0) {
        [UIApplication sharedApplication].idleTimerDisabled = NO;
        [self notifyState];
        return;
    }

    NSDictionary *next = self.queueMutable[0];
    [self.queueMutable removeObjectAtIndex:0];
    self.currentURLString = next[@"url"];

    NSURL *url = [NSURL URLWithString:next[@"url"]];
    if (!url) {
        [self startNextIfNeeded];
        return;
    }

    self.currentIsDeb = [next[@"isDeb"] boolValue];
    NSString *dir = @"/var/mobile/Media/Downloads";
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

    NSString *fname = self.currentIsDeb ? @"retrobox_current.deb" : @"retrobox_current.ipa";
    self.localPath = [dir stringByAppendingPathComponent:fname];
    [fm removeItemAtPath:self.localPath error:nil];
    [fm createFileAtPath:self.localPath contents:nil attributes:nil];
    self.fileHandle = [NSFileHandle fileHandleForWritingAtPath:self.localPath];

    self.isBusy = YES;
    self.currentTitle = next[@"title"];
    self.currentStatus = @"Подключение...";
    self.progress = 0.0f;
    self.expectedBytes = 0;
    self.receivedBytes = 0;
    self.lastProgressPost = 0;
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    [self notifyState];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:30.0];
    [req setValue:@"RetroBox/1.2" forHTTPHeaderField:@"User-Agent"];
    self.connection = [[NSURLConnection alloc] initWithRequest:req delegate:self startImmediately:YES];
}

- (void)cancelCurrentDownload {
    [self.connection cancel];
    self.connection = nil;
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    if (self.localPath.length > 0) {
        [[NSFileManager defaultManager] removeItemAtPath:self.localPath error:nil];
    }
    self.isBusy = NO;
    self.currentStatus = @"Отменено";
    [self startNextIfNeeded];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    self.expectedBytes = [response expectedContentLength];
    self.receivedBytes = 0;
    self.currentStatus = @"Загрузка...";
    [self notifyProgressThrottled:YES];
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    [self.fileHandle writeData:data];
    self.receivedBytes += data.length;

    if (self.expectedBytes > 0) {
        self.progress = (float)self.receivedBytes / (float)self.expectedBytes;
        self.currentStatus = [NSString stringWithFormat:
            @"Скачивание: %.0f%% (%.1f / %.1f МБ)",
            self.progress * 100.0f,
            self.receivedBytes / 1048576.0,
            self.expectedBytes / 1048576.0
        ];
    } else {
        self.currentStatus = [NSString stringWithFormat:
            @"Скачивание: %.1f МБ",
            self.receivedBytes / 1048576.0
        ];
    }
    [self notifyProgressThrottled:NO];
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    self.connection = nil;

    self.progress = 1.0f;
    self.currentStatus = self.currentIsDeb ? @"Установка пакета..." : @"Установка на устройство...";
    [self notifyProgressThrottled:YES];

    NSString *path = [self.localPath copy];
    NSString *title = [self.currentTitle copy];
    NSString *urlStr = [self.currentURLString copy];
    BOOL isDeb = self.currentIsDeb;

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *err = nil;
        BOOL ok = isDeb
            ? [RBInstaller installDebAtPath:path error:&err]
            : [RBInstaller installIPAAtPath:path error:&err];
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];

        dispatch_async(dispatch_get_main_queue(), ^{
            self.isBusy = NO;
            NSString *resText = ok ? @"Установлено" : (err.localizedDescription ?: @"Ошибка установки");
            [self.historyMutable insertObject:@{
                @"title": title ?: @"Файл",
                @"status": resText
            } atIndex:0];
            if (urlStr.length > 0) {
                NSInteger existingIdx = NSNotFound;
                for (NSUInteger i = 0; i < self.failedMutable.count; i++) {
                    if ([self.failedMutable[i][@"url"] isEqualToString:urlStr]) {
                        existingIdx = (NSInteger)i;
                        break;
                    }
                }
                if (existingIdx != NSNotFound) {
                    [self.failedMutable removeObjectAtIndex:(NSUInteger)existingIdx];
                }
                if (!ok) {
                    [self.failedMutable insertObject:@{
                        @"title": title ?: @"Файл",
                        @"url": urlStr,
                        @"isDeb": @(isDeb),
                        @"status": resText
                    } atIndex:0];
                }
            }
            self.currentStatus = resText;

            BOOL hasMore = (self.queueMutable.count > 0);
            [self notifyState];

            if (!hasMore) {
                NSString *alertTitle = ok ? @"Готово" : @"Ошибка";
                NSString *alertMsg = ok
                    ? (isDeb
                        ? [NSString stringWithFormat:@"Твик «%@» установлен. Рекомендуется Respring в Настройках.", title]
                        : [NSString stringWithFormat:@"«%@» установлено на экран «Домой».", title])
                    : resText;
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:alertTitle
                                                                message:alertMsg
                                                               delegate:nil
                                                      cancelButtonTitle:@"OK"
                                                      otherButtonTitles:nil];
                [alert show];
            }
            [self startNextIfNeeded];
        });
    });
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    self.connection = nil;
    if (self.localPath.length > 0) {
        [[NSFileManager defaultManager] removeItemAtPath:self.localPath error:nil];
    }

    self.isBusy = NO;
    self.currentStatus = error.localizedDescription ?: @"Ошибка сети";
    [self.historyMutable insertObject:@{
        @"title": self.currentTitle ?: @"Файл",
        @"status": self.currentStatus
    } atIndex:0];
    if (self.currentURLString.length > 0) {
        NSInteger existingIdx = NSNotFound;
        for (NSUInteger i = 0; i < self.failedMutable.count; i++) {
            if ([self.failedMutable[i][@"url"] isEqualToString:self.currentURLString]) {
                existingIdx = (NSInteger)i;
                break;
            }
        }
        if (existingIdx != NSNotFound) {
            [self.failedMutable removeObjectAtIndex:(NSUInteger)existingIdx];
        }
        [self.failedMutable insertObject:@{
            @"title": self.currentTitle ?: @"Файл",
            @"url": self.currentURLString,
            @"isDeb": @(self.currentIsDeb),
            @"status": self.currentStatus
        } atIndex:0];
    }
    [self notifyState];
    [self startNextIfNeeded];
}

- (void)retryFailedItemAtIndex:(NSUInteger)index {
    if (index >= self.failedMutable.count) return;
    NSDictionary *item = self.failedMutable[index];
    [self.failedMutable removeObjectAtIndex:index];
    [self enqueueDownloadWithTitle:item[@"title"] urlString:item[@"url"] isDeb:[item[@"isDeb"] boolValue]];
}

- (void)retryAllFailedItems {
    if (self.failedMutable.count == 0) return;
    NSArray *copy = [self.failedMutable copy];
    [self.failedMutable removeAllObjects];
    for (NSDictionary *item in copy) {
        [self enqueueDownloadWithTitle:item[@"title"] urlString:item[@"url"] isDeb:[item[@"isDeb"] boolValue]];
    }
}

@end
