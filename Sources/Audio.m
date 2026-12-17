#import "Audio.h"
#import <CoreAudio/CoreAudio.h>
#import <stdatomic.h>
#import <unistd.h>
#import <libproc.h>
#import <sys/param.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>

static NSData *readProperty(AudioObjectID id, AudioObjectPropertySelector selector) {
    AudioObjectPropertyAddress a = {selector, kAudioObjectPropertyScopeGlobal, 0};
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(id, &a, 0, NULL, &size) || !size) return nil;
    NSMutableData *data = [NSMutableData dataWithLength:size];
    if (AudioObjectGetPropertyData(id, &a, 0, NULL, &size, data.mutableBytes)) return nil;
    data.length = size;
    return data;
}

static UInt32 number(AudioObjectID obj, AudioObjectPropertySelector selector) {
    AudioObjectPropertyAddress address = {selector, kAudioObjectPropertyScopeGlobal, 0};
    UInt32 value = 0, size = sizeof(value);
    if (AudioObjectGetPropertyData(obj, &address, 0, NULL, &size, &value)) return 0;
    return value;
}

static NSString *stringProperty(AudioObjectID obj, AudioObjectPropertySelector selector) {
    AudioObjectPropertyAddress address = {selector, kAudioObjectPropertyScopeGlobal, 0};
    CFStringRef value = NULL;
    UInt32 size = sizeof(value);
    if (AudioObjectGetPropertyData(obj, &address, 0, NULL, &size, &value)) return nil;
    return CFBridgingRelease(value);
}

NSString *MixOutput(void) {
    return stringProperty(number(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice),
                          kAudioDevicePropertyDeviceUID);
}

// macOS can omit IsRunningOutput notifications. Watch all changes and read output state.
@implementation MixMonitor {
    NSMutableSet<NSNumber *> *_observed;
    AudioObjectPropertyListenerBlock _listener;
}

- (BOOL)watch:(AudioObjectID)object selector:(AudioObjectPropertySelector)selector enabled:(BOOL)enabled {
    AudioObjectPropertyAddress address = {selector, kAudioObjectPropertyScopeGlobal, 0};
    if (!enabled) {
        AudioObjectRemovePropertyListenerBlock(object, &address, dispatch_get_main_queue(), _listener);
        return YES;
    }
    OSStatus status = AudioObjectAddPropertyListenerBlock(object, &address, dispatch_get_main_queue(), _listener);
    if (status) NSLog(@"Mixy listener failed for %u (%d)", object, status);
    return status == noErr;
}

- (void)systemListeners:(BOOL)enabled {
    for (NSNumber *selector in @[@(kAudioHardwarePropertyProcessObjectList),
                                 @(kAudioHardwarePropertyDefaultOutputDevice),
                                 @(kAudioHardwarePropertyServiceRestarted)]) {
        [self watch:kAudioObjectSystemObject selector:selector.unsignedIntValue enabled:enabled];
    }
}

- (instancetype)initWithChange:(void (^)(BOOL))change {
    if ((self = [super init])) {
        _observed = [NSMutableSet set];
        __weak MixMonitor *weakSelf = self;
        _listener = ^(UInt32 count, const AudioObjectPropertyAddress *addresses) {
            BOOL restarted = NO;
            for (UInt32 i = 0; i < count; ++i)
                restarted |= addresses[i].mSelector == kAudioHardwarePropertyServiceRestarted;
            if (restarted) [weakSelf resetListeners];
            change(restarted);
        };
        [self systemListeners:YES];
    }
    return self;
}

- (void)resetListeners {
    [self systemListeners:NO];
    [_observed removeAllObjects];
    [self systemListeners:YES];
}

- (void)dealloc {
    [self systemListeners:NO];
    for (NSNumber *obj in _observed)
        [self watch:obj.unsignedIntValue selector:kAudioObjectPropertySelectorWildcard enabled:NO];
}

- (NSArray *)processes {
    NSMutableSet *removed = [_observed mutableCopy];
    NSData *list = readProperty(kAudioObjectSystemObject, kAudioHardwarePropertyProcessObjectList);
    const AudioObjectID *objects = list.bytes;
    NSMutableArray *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < list.length / sizeof(*objects); ++i) {
        AudioObjectID obj = objects[i];
        pid_t pid = number(obj, kAudioProcessPropertyPID);
        if (pid <= 1 || pid == getpid()) continue;
        [removed removeObject:@(obj)];
        if (![_observed containsObject:@(obj)] &&
            [self watch:obj selector:kAudioObjectPropertySelectorWildcard enabled:YES])
            [_observed addObject:@(obj)];
        char name[4 * MAXCOMLEN + 1] = {0};
        proc_name(pid, name, sizeof(name));
        [rows addObject:@{@"id": @(obj), @"pid": @(pid), @"name": @(name),
                          @"bundle": stringProperty(obj, kAudioProcessPropertyBundleID) ?: @"",
                          @"active": @(number(obj, kAudioProcessPropertyIsRunningOutput))}];
    }
    for (NSNumber *obj in removed)
        [self watch:obj.unsignedIntValue selector:kAudioObjectPropertySelectorWildcard enabled:NO];
    [_observed minusSet:removed];
    return rows;
}
@end

// The HAL thread owns current. Only target crosses threads.
typedef struct {
    _Atomic(float) target;
    float current;
} Level;

static OSStatus render(AudioObjectID device, const AudioTimeStamp *now,
                       const AudioBufferList *input, const AudioTimeStamp *inTime,
                       AudioBufferList *output, const AudioTimeStamp *outTime, void *context) {
    Level *level = context;
    float target = atomic_load_explicit(&level->target, memory_order_relaxed);
    // Steady interleaved stereo needs one vectorizable pass and no gain ramp.
    if (target != 0 && target == level->current && input->mNumberBuffers == 1 && output->mNumberBuffers == 1) {
        const AudioBuffer *in = &input->mBuffers[0];
        AudioBuffer *out = &output->mBuffers[0];
        if (in->mNumberChannels == 2 && out->mNumberChannels == 2 &&
            in->mData && out->mData && in->mDataByteSize == out->mDataByteSize) {
            const float *samples = in->mData;
            float *result = out->mData;
            for (UInt32 i = 0; i < in->mDataByteSize / sizeof(float); ++i)
                result[i] = samples[i] * target;
            return noErr;
        }
    }

    for (UInt32 i = 0; i < output->mNumberBuffers; ++i) {
        AudioBuffer *b = &output->mBuffers[i];
        if (b->mData) memset(b->mData, 0, b->mDataByteSize);
    }
    if (target == 0 && level->current == 0) return noErr;
    if (!input->mNumberBuffers || !output->mNumberBuffers) return noErr;
    const AudioBuffer *src = &input->mBuffers[0];
    if (!src->mData || src->mNumberChannels != 2) return noErr;
    const float *samples = src->mData;
    UInt32 frames = src->mDataByteSize / (2 * sizeof(float));
    UInt32 channel = 0;
    for (UInt32 b = 0; b < output->mNumberBuffers && channel < 2; ++b) {
        AudioBuffer *dst = &output->mBuffers[b];
        UInt32 stride = dst->mNumberChannels;
        if (!dst->mData || !stride) continue;
        UInt32 count = MIN(frames, dst->mDataByteSize / (stride * sizeof(float)));
        float *out = dst->mData;
        for (UInt32 c = 0; c < stride && channel < 2; ++c, ++channel) {
            for (UInt32 f = 0; f < count; ++f) {
                float gain = level->current + (target - level->current) * ((f + 1.f) / count);
                float s = samples[2*f + channel];
                if (stride == 1 && output->mNumberBuffers == 1)
                    s = (samples[2*f] + samples[2*f+1]) * .5f;
                out[f*stride + c] = s * gain;
            }
        }
    }
    level->current = target;
    return noErr;
}

@implementation MixRoute {
    AudioObjectID _tap, _device;
    AudioDeviceIOProcID _proc;
    Level _level;
}
- (void)setGain:(float)value { atomic_store(&_level.target, value); }
- (float)gain { return atomic_load(&_level.target); }

- (OSStatus)start:(NSArray<NSNumber *> *)ids output:(NSString *)uid {
    [self stop];
    _level.current = self.gain;
    CATapDescription *desc = [[CATapDescription alloc] initStereoMixdownOfProcesses:ids];
    desc.name = @"Mixy";
    desc.privateTap = YES;
    desc.muteBehavior = CATapMutedWhenTapped;
    OSStatus status = AudioHardwareCreateProcessTap(desc, &_tap);
    if (status) return status;

    NSDictionary *config = @{
        @kAudioAggregateDeviceNameKey: @"Mixy",
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceMainSubDeviceKey: uid,
        @kAudioAggregateDeviceSubDeviceListKey: @[@{@kAudioSubDeviceUIDKey: uid, @kAudioSubDeviceInputChannelsKey: @0}],
        @kAudioAggregateDeviceTapAutoStartKey: @YES,
        @kAudioAggregateDeviceTapListKey: @[@{
            @kAudioSubTapUIDKey: desc.UUID.UUIDString,
            @kAudioSubTapDriftCompensationKey: @YES
        }]
    };
    status = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)config, &_device);
    // Never pass through an unrelated input from a duplex device.
    if (!status) {
        AudioObjectPropertyAddress streams = {kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput, 0};
        UInt32 size = 0;
        status = AudioObjectGetPropertyDataSize(_device, &streams, 0, NULL, &size);
        if (!status && size != sizeof(AudioStreamID)) status = kAudioHardwareUnsupportedOperationError;
    }
    if (!status) status = AudioDeviceCreateIOProcID(_device, render, &_level, &_proc);
    if (!status) status = AudioDeviceStart(_device, _proc);
    if (status) [self stop];
    return status;
}

- (void)stop {
    if (_proc) {
        AudioDeviceStop(_device, _proc);
        AudioDeviceDestroyIOProcID(_device, _proc);
        _proc = NULL;
    }
    if (_device) AudioHardwareDestroyAggregateDevice(_device);
    if (_tap) AudioHardwareDestroyProcessTap(_tap);
    _device = _tap = 0;
}
- (void)dealloc { [self stop]; }
@end
