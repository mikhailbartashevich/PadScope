#pragma once
#include <stdint.h>
typedef struct PadHandle PadHandle;
typedef struct {
    uint64_t time;
    uint8_t x, y, u, v, l, r, face, buttons, system;
} Frame;
int beginUSB(void);
int scanUSB(uint64_t *ids, int max);
PadHandle *attachUSB(uint64_t id);
void detachUSB(PadHandle *p);
int drainUSB(PadHandle *p, Frame *frames, int max);
int readFeature(PadHandle *p, uint8_t id, uint8_t *data);
int sendFeature(PadHandle *p, const uint8_t *data, int size);
