#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface MixMonitor : NSObject
- (instancetype)initWithChange:(void (^)(BOOL restarted))change;
- (NSArray<NSDictionary *> *)processes;
@end
NSString * _Nullable MixOutput(void);
@interface MixRoute : NSObject
@property(nonatomic) float gain;
- (OSStatus)start:(NSArray<NSNumber *> *)ids output:(NSString *)uid;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
