#import <Cocoa/Cocoa.h>
#import <CoreAudio/CoreAudio.h>
#import <AudioToolbox/AudioToolbox.h>
#import <stdatomic.h>
#import <dlfcn.h>
#import "Bridge.h"

// Only the first 40 bytes are interpreted. These are private APIs.
// Check sizes, contact counts, states and coordinates before forwarding.
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identity, state, finger, hand;
    float x, y;
    unsigned char remainder[56];
} Contact;
_Static_assert(sizeof(Contact) == 96 && offsetof(Contact, x) == 32, "Unexpected contact ABI");
typedef int (*OnFrame)(void *, const Contact *, int, double, int);
static int (*startDevice)(void *, int);
static int (*stopDevice)(void *);
static void (*addHandler)(void *, OnFrame);
static void (*removeHandler)(void *, OnFrame);
static CFArrayRef (*devices)(void);
static int (*sizeOfSurface)(void *, int *, int *);
static BOOL (*internalPad)(void *);
static NSMutableArray *attached;
static _Atomic(int) active;
static int generation;
static _Atomic(PadFrame) target;

static int onFrame(void *device, const Contact *list, int n, double t, int frame) {
    int ticket = atomic_load(&active);
    if (!ticket)
        return 0;
    // A damaged frame must cancel a stroke, never complete a pending tap.
    const bool valid = n >= 0 && n <= 32 && (!n || list);
    int fingers = valid ? 0 : -1, identity = 0;
    double x = 0, y = 0;
    for (int i = 0; valid && i < n; i++) {
        Contact c = list[i];
        if (c.state < 0 || c.state > 7) {
            fingers = -1;
            break;
        }
        if (c.state != 3 && c.state != 4)
            continue;
        if (!isfinite(c.x) || !isfinite(c.y) || c.x < -.05 || c.y < -.05 || c.x > 1.05 || c.y > 1.05) {
            fingers = -1;
            break;
        }
        fingers++;
        identity = c.identity;
        x = fmin(1, fmax(c.x, 0));
        y = fmin(1, fmax(c.y, 0));
    }
    PadFrame cb = atomic_load(&target);
    if (cb)
        cb(ticket, (uintptr_t)device, fingers, identity, x, y, [NSProcessInfo processInfo].systemUptime);
    return 0;
}
int32_t padGate(int32_t enabled) {
    int value = enabled ? ++generation : 0;
    atomic_store(&active, value);
    return value;
}
void padStop(void) {
    padGate(0);
    atomic_store(&target, NULL);
    for (id obj in attached) {
        void *d = (__bridge void *)obj;
        removeHandler(d, onFrame);
        stopDevice(d);
    }
    attached = nil;
}
int32_t padStart(PadFrame handler) {
    padStop();
    static dispatch_once_t token;
    dispatch_once(&token, ^{
      void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
                       RTLD_LAZY | RTLD_LOCAL);
      if (!h)
          return;
      devices = dlsym(h, "MTDeviceCreateList");
      startDevice = dlsym(h, "MTDeviceStart");
      stopDevice = dlsym(h, "MTDeviceStop");
      addHandler = dlsym(h, "MTRegisterContactFrameCallback");
      removeHandler = dlsym(h, "MTUnregisterContactFrameCallback");
      sizeOfSurface = dlsym(h, "MTDeviceGetSensorSurfaceDimensions");
      internalPad = dlsym(h, "MTDeviceIsBuiltIn");
    });
    if (!devices || !startDevice || !stopDevice || !addHandler || !removeHandler)
        return -1;
    NSArray *all = CFBridgingRelease(devices());
    attached = [NSMutableArray array];
    atomic_store(&target, handler);
    for (id obj in all) {
        void *d = (__bridge void *)obj;
        int w = 0, h = 0;
        if (sizeOfSurface)
            sizeOfSurface(d, &w, &h);
        // Magic Mouse surfaces are narrow, trackpads are landscape.
        if (!(internalPad && internalPad(d)) && (w <= h || w < 6000))
            continue;
        addHandler(d, onFrame);
        if (startDevice(d, 0) == 0)
            [attached addObject:obj];
        else
            removeHandler(d, onFrame);
    }
    return (int)attached.count;
}

@interface NSObject (PadKeyboard)
- (float)brightnessForKeyboard:(uint64_t)idx;
- (BOOL)setBrightness:(float)value forKeyboard:(uint64_t)idx;
- (NSArray *)copyKeyboardBacklightIDs;
@end
static int (*displayGet)(CGDirectDisplayID, float *);
static int (*displaySet)(CGDirectDisplayID, float);
static id keyboard;
static uint64_t kbID;
static void resolve(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      void *h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
                       RTLD_LAZY | RTLD_LOCAL);
      if (h) {
          displayGet = dlsym(h, "DisplayServicesGetBrightness");
          displaySet = dlsym(h, "DisplayServicesSetBrightness");
      }
      if (dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",
                 RTLD_LAZY | RTLD_LOCAL)) {
          id obj = [[NSClassFromString(@"KeyboardBrightnessClient") alloc] init];
          if ([obj respondsToSelector:@selector(brightnessForKeyboard:)] &&
              [obj respondsToSelector:@selector(setBrightness:forKeyboard:)] &&
              [obj respondsToSelector:@selector(copyKeyboardBacklightIDs)]) {
              id ids = [obj copyKeyboardBacklightIDs];
              if ([ids isKindOfClass:[NSArray class]] && [ids count] > 0) {
                  keyboard = obj;
                  kbID = [[ids firstObject] unsignedLongLongValue];
              }
          }
      }
    });
}
static CGDirectDisplayID display(void) {
    CGDirectDisplayID list[32];
    uint32_t count = 0;
    if (!CGGetOnlineDisplayList(32, list, &count))
        for (int i = 0; i < count; i++)
            if (CGDisplayIsBuiltin(list[i]) && CGDisplayIsActive(list[i]))
                return list[i];
    return CGMainDisplayID();
}
static AudioDeviceID output(void) {
    AudioDeviceID dev = 0;
    AudioObjectPropertyAddress addr = {kAudioHardwarePropertyDefaultOutputDevice,
                                       kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    UInt32 size = sizeof(dev);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &addr, 0, NULL, &size, &dev))
        return 0;
    return dev;
}
static int audioProp(AudioDeviceID d, AudioObjectPropertySelector key, void *v, BOOL set) {
    AudioObjectPropertyAddress a = {key, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain};
    UInt32 n = 4;
    if (!d || !AudioObjectHasProperty(d, &a))
        return -1;
    if (set)
        return AudioObjectSetPropertyData(d, &a, 0, NULL, n, v);
    return AudioObjectGetPropertyData(d, &a, 0, NULL, &n, v);
}
int32_t padMute(void) {
    AudioDeviceID d = output();
    uint32_t v = 0;
    if (audioProp(d, kAudioDevicePropertyMute, &v, NO))
        return -1;
    v = !v;
    return audioProp(d, kAudioDevicePropertyMute, &v, YES) ? -1 : (int)v;
}
float padLevel(int32_t index) {
    float v = -1;
    if (index == 0) {
        AudioDeviceID d = output();
        if (audioProp(d, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, &v, NO) &&
            audioProp(d, kAudioDevicePropertyVolumeScalar, &v, NO))
            return -1;
    } else {
        resolve();
        if (index == 1) {
            if (!displayGet || displayGet(display(), &v))
                return -1;
        } else if (keyboard)
            v = [keyboard brightnessForKeyboard:kbID];
    }
    return isfinite(v) && v >= 0 && v <= 1.01 ? v : -1;
}
float padAdjust(int32_t index, float delta) {
    float old = padLevel(index);
    if (old < 0)
        return -1;
    float v = fminf(1, fmaxf(0, old + delta));
    if (index == 0) {
        AudioDeviceID d = output();
        if (audioProp(d, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, &v, YES) &&
            audioProp(d, kAudioDevicePropertyVolumeScalar, &v, YES))
            return -1;
        if (delta > 0) {
            uint32_t mute = 0;
            audioProp(d, kAudioDevicePropertyMute, &mute, YES);
        }
    } else if (index == 1) {
        if (!displaySet || displaySet(display(), v))
            return -1;
    } else if (!keyboard || ![keyboard setBrightness:v forKeyboard:kbID])
        return -1;
    return v;
}
