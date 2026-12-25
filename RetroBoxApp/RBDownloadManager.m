#import "RBDownloadManager.h"
#import "RBInstaller.h"
#import <UIKit/UIKit.h>

NSString *const RBDownloadProgressNotification = @"RBDownloadProgressNotification";

@interface RBDownloadManager ()
@property (nonatomic, strong) NSURLConnection *connection;
@property (nonatomic, strong) NSFileHandle *fileHandle;
@property (nonatomic, strong) NSString *localPath;
@property (nonatomic, assign) long long expectedBytes;
@property (nonatomic, assign) long long receivedBytes;
@property (nonatomic, strong) NSMutableArray *historyMutable;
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
        _historyMutable = [NSMutableArray array];
    }
    return self;
}

- (NSArray *)history {
    return [self.historyMutable copy];
}

- (void)notifyUpdate {
    [[NSNotificationCenter defaultCenter] postNotificationName:RBDownloadProgressNotification object:self];
}

- (void)startDownloadWithTitle:(NSString *)title urlString:(NSString *)urlString {
    if (self.isBusy) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Загрузка уже идёт"
                                                        message:@"Дождитесь окончания текущей установки."
                                                       delegate:nil
                                              cancelButtonTitle:@"OK"
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }

    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        return;
    }

    NSString *dir = @"/var/mobile/Media/Downloads";
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

    self.localPath = [dir stringByAppendingPathComponent:@"retrobox_current.ipa"];
    [fm removeItemAtPath:self.localPath error:nil];
    [fm createFileAtPath:self.localPath contents:nil attributes:nil];
    self.fileHandle = [NSFileHandle fileHandleForWritingAtPath:self.localPath];

    self.isBusy = YES;
    self.currentTitle = title ?: @"Приложение";
    self.currentStatus = @"Подключение...";
    self.progress = 0.0f;
    self.expectedBytes = 0;
    self.receivedBytes = 0;
    [self notifyUpdate];

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:30.0];
    [req setValue:@"RetroBox-iOS/1.0" forHTTPHeaderField:@"User-Agent"];
    self.connection = [[NSURLConnection alloc] initWithRequest:req delegate:self startImmediately:YES];
}

- (void)cancelCurrentDownload {
    [self.connection cancel];
    self.connection = nil;
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    [[NSFileManager defaultManager] removeItemAtPath:self.localPath error:nil];

    self.isBusy = NO;
    self.currentStatus = @"Отменено";
    [self notifyUpdate];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    self.expectedBytes = [response expectedContentLength];
    self.receivedBytes = 0;
    self.currentStatus = @"Загрузка...";
    [self notifyUpdate];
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
    [self notifyUpdate];
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    self.connection = nil;

    self.progress = 1.0f;
    self.currentStatus = @"Установка на устройство...";
    [self notifyUpdate];

    NSString *path = [self.localPath copy];
    NSString *title = [self.currentTitle copy];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *err = nil;
        BOOL ok = [RBInstaller installIPAAtPath:path error:&err];
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];

        dispatch_async(dispatch_get_main_queue(), ^{
            self.isBusy = NO;
            NSString *resText = ok ? @"Установлено" : (err.localizedDescription ?: @"Ошибка установки");
            [self.historyMutable insertObject:@{
                @"title": title,
                @"status": resText
            } atIndex:0];
            self.currentStatus = resText;
            [self notifyUpdate];

            NSString *alertTitle = ok ? @"Готово" : @"Ошибка";
            NSString *alertMsg = ok
                ? [NSString stringWithFormat:@"«%@» установлено на экран «Домой».", title]
                : resText;

            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:alertTitle
                                                            message:alertMsg
                                                           delegate:nil
                                                  cancelButtonTitle:@"OK"
                                                  otherButtonTitles:nil];
            [alert show];
        });
    });
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    self.connection = nil;
    [[NSFileManager defaultManager] removeItemAtPath:self.localPath error:nil];

    self.isBusy = NO;
    self.currentStatus = error.localizedDescription ?: @"Ошибка сети";
    [self.historyMutable insertObject:@{
        @"title": self.currentTitle ?: @"Файл",
        @"status": self.currentStatus
    } atIndex:0];
    [self notifyUpdate];
}

@end
