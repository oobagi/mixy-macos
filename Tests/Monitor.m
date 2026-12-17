// The child keeps its audio process alive across stop and restart. The parent
// reads state only when notified, so polling cannot mask missed transitions.
#import "../Sources/Audio.h"
#import <AVFoundation/AVFoundation.h>
#import <unistd.h>

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc > 1) {
            AVAudioEngine *engine = [AVAudioEngine new];
            engine.mainMixerNode.outputVolume = 0;
            for (int i = 0; i < 2; i++) {
                NSError *error = nil;
                if (![engine startAndReturnError:&error]) {
                    NSLog(@"Engine failed: %@", error);
                    return 1;
                }
                usleep(750000);
                [engine stop];
                usleep(750000);
            }
            return 0;
        }
        NSTask *child = [NSTask new];
        child.executableURL = NSBundle.mainBundle.executableURL;
        child.arguments = @[@"silent"];
        __block int transitions = 0;
        __block int events = 0;
        __weak __block MixMonitor *weakMonitor;
        __attribute__((objc_precise_lifetime)) MixMonitor *monitor = [[MixMonitor alloc] initWithChange:^(BOOL restarted) {
            events++;
            BOOL active = NO;
            for (NSDictionary *row in [weakMonitor processes]) {
                if ([row[@"pid"] intValue] == child.processIdentifier && [row[@"active"] boolValue])
                    active = YES;
            }
            if (active != (transitions % 2)) {
                transitions++;
                NSLog(@"Playback %@", active ? @"started" : @"stopped");
            }
        }];
        weakMonitor = monitor;
        [monitor processes];
        [child launch];
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:15];
        while ((child.running || transitions < 4) && deadline.timeIntervalSinceNow > 0)
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        NSLog(@"%d transitions in %d notifications", transitions, events);
        return monitor && !child.running && !child.terminationStatus && transitions == 4 ? 0 : 1;
    }
}
