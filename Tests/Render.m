// Compile the production callback into this test without starting a device.
#import "../Sources/Audio.m"
#import <assert.h>
#import <math.h>

int main(void) {
    float samples[] = {1, -1, .8, -.8, .6, -.6, .4, -.4};
    float result[8];
    AudioBufferList input = {1, {{2, sizeof(samples), samples}}};
    AudioBufferList output = {1, {{2, sizeof(result), result}}};
    Level level = {.target = .43f, .current = .43f};
    render(0, NULL, &input, NULL, &output, NULL, &level);
    for (int i = 0; i < 8; i++) assert(fabsf(result[i] - samples[i] * .43f) < .00001f);

    atomic_store(&level.target, 0.f);
    render(0, NULL, &input, NULL, &output, NULL, &level);
    assert(result[0] > 0 && result[0] < .43f && result[6] == 0);
    float muted[8] = {NAN, INFINITY};
    input.mBuffers[0].mData = muted;
    render(0, NULL, &input, NULL, &output, NULL, &level);
    for (int i = 0; i < 8; i++) assert(result[i] == 0);
    input.mBuffers[0].mData = samples;

    atomic_store(&level.target, 1.f);
    render(0, NULL, &input, NULL, &output, NULL, &level);
    render(0, NULL, &input, NULL, &output, NULL, &level);
    for (int i = 0; i < 8; i++) assert(result[i] == samples[i]);
    input.mBuffers[0].mDataByteSize = 4 * sizeof(float);
    render(0, NULL, &input, NULL, &output, NULL, &level);
    for (int i = 0; i < 4; i++) assert(result[i] == samples[i]);
    for (int i = 4; i < 8; i++) assert(result[i] == 0);
    input.mNumberBuffers = 0;
    render(0, NULL, &input, NULL, &output, NULL, &level);
    for (int i = 0; i < 8; i++) assert(result[i] == 0);
    puts("Gain, ramp, mute, restore and missing input passed.");
}
