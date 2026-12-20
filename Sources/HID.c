#include "HID.h"
#include <IOKit/IOKitLib.h>
#include <IOKit/hid/IOHIDManager.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define CAP 512
struct PadHandle {
    IOHIDDeviceRef dev;
    uint8_t report[128];
    Frame frames[CAP];
    unsigned first, next;
};
static IOHIDManagerRef manager;
static uint64_t registry(IOHIDDeviceRef dev) {
    uint64_t id = 0;
    IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(dev), &id);
    return id;
}
int beginUSB(void) {
    if (manager)
        return 0;
    manager = IOHIDManagerCreate(NULL, 0);
    int vendor = 0x054c, product = 0x0ce6;
    CFNumberRef v = CFNumberCreate(NULL, kCFNumberIntType, &vendor);
    CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &product);
    const void *keys[] = {CFSTR("VendorID"), CFSTR("ProductID"), CFSTR("Transport")};
    const void *vals[] = {v, p, CFSTR("USB")};
    CFDictionaryRef match = CFDictionaryCreate(NULL, keys, vals, 3, &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks);
    IOHIDManagerSetDeviceMatching(manager, match);
    CFRelease(match);
    CFRelease(v);
    CFRelease(p);
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), kCFRunLoopCommonModes);
    return IOHIDManagerOpen(manager, 0);
}
static IOHIDDeviceRef devices(uint64_t wanted, uint64_t *ids, int max, int *count) {
    CFSetRef set = IOHIDManagerCopyDevices(manager);
    if (!set)
        return NULL;
    CFIndex n = CFSetGetCount(set);
    IOHIDDeviceRef found = NULL;
    if (n > 0) {
        const void **all = calloc(n, sizeof(void *));
        if (!all) {
            CFRelease(set);
            return NULL;
        }
        CFSetGetValues(set, all);
        for (int i = 0; i < n; i++) {
            IOHIDDeviceRef d = (IOHIDDeviceRef)all[i];
            uint64_t id = registry(d);
            if (!id)
                continue;
            if (wanted == id) {
                found = (IOHIDDeviceRef)CFRetain(d);
                break;
            }
            if (ids && *count < max)
                ids[(*count)++] = id;
        }
        free(all);
    }
    CFRelease(set);
    return found;
}
int scanUSB(uint64_t *ids, int max) {
    int n = 0;
    devices(0, ids, max, &n);
    return n;
}
static int16_t axis(const uint8_t *b) { return (int16_t)(b[0] | (b[1] << 8)); }
static uint32_t contact(const uint8_t *b) {
    return b[0] | (b[1] << 8) | (b[2] << 16) | ((uint32_t)b[3] << 24);
}
// Standard DualSense USB report, including the report ID at offset zero.
int decodeUSBFrame(const uint8_t *b, int size, Frame *f) {
    if (!b || !f || size != 64 || b[0] != 1)
        return 0;
    *f = (Frame){.x = b[1],
                 .y = b[2],
                 .u = b[3],
                 .v = b[4],
                 .l = b[5],
                 .r = b[6],
                 .face = b[8],
                 .buttons = b[9],
                 .system = b[10] & 7,
                 .gx = axis(b + 16),
                 .gy = axis(b + 18),
                 .gz = axis(b + 20),
                 .ax = axis(b + 22),
                 .ay = axis(b + 24),
                 .az = axis(b + 26),
                 .touch1 = contact(b + 33),
                 .touch2 = contact(b + 37),
                 .power = b[53],
                 .audio = b[54] & 7};
    return 1;
}
// All input callbacks and ring-buffer access run on the main run loop.
static void input(void *ctx, IOReturn err, void *sender, IOHIDReportType type, uint32_t rid, uint8_t *b,
                  CFIndex n) {
    Frame f;
    if (err || rid != 1 || n != 64 || !decodeUSBFrame(b, 64, &f))
        return;
    PadHandle *p = ctx;
    f.time = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    p->frames[p->next++ % CAP] = f;
    if (p->next - p->first > CAP)
        p->first = p->next - CAP;
}
PadHandle *attachUSB(uint64_t id) {
    IOHIDDeviceRef dev = devices(id, NULL, 0, NULL);
    if (!dev)
        return NULL;
    PadHandle *p = calloc(1, sizeof(PadHandle));
    if (!p) {
        CFRelease(dev);
        return NULL;
    }
    p->dev = dev;
    IOHIDDeviceRegisterInputReportCallback(dev, p->report, sizeof p->report, input, p);
    return p;
}
void detachUSB(PadHandle *p) {
    IOHIDDeviceRegisterInputReportCallback(p->dev, p->report, sizeof p->report, NULL, NULL);
    CFRelease(p->dev);
    free(p);
}
int drainUSB(PadHandle *p, Frame *frames, int max) {
    int i = 0;
    while (i < max && p->first != p->next)
        frames[i++] = p->frames[p->first++ % CAP];
    return i;
}
int readFeature(PadHandle *p, uint8_t id, uint8_t *data) {
    CFIndex length = id == 0x09 ? 20 : 64;
    CFIndex n = length;
    memset(data, 0, 64);
    data[0] = id;
    IOReturn e = IOHIDDeviceGetReport(p->dev, kIOHIDReportTypeFeature, id, data, &n);
    return e ? e : (n == length && data[0] == id ? 0 : -1);
}
int sendFeature(PadHandle *p, const uint8_t *data, int size) {
    if (!((size == 64 && data[0] == 0x80) || (size == 10 && data[0] == 0x82)))
        return -1;
    return IOHIDDeviceSetReport(p->dev, kIOHIDReportTypeFeature, data[0], data, size);
}
