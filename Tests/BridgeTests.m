// Send constructed contact frames to the decoder without starting hardware.
#import "../Sources/Bridge.m"
#include <assert.h>
static int calls = 0, count = -1, latest = 0, finger = 0;
static double x = 0, y = 0;
static void record(int32_t ticket, uintptr_t device, int32_t contacts, int32_t ident, double px, double py,
                   double time) {
    calls++;
    count = contacts;
    latest = ticket;
    finger = ident;
    x = px;
    y = py;
}
int main() {
    @autoreleasepool {
        atomic_store(&target, record);
        Contact sample[2] = {{.identity = 11, .state = 3, .x = .75f, .y = .25f},
                             {.identity = 4, .state = 2, .x = .3f, .y = .75f}};
        onFrame(NULL, sample, 2, 1, 1);
        assert(calls == 0);
        int ticket = padGate(1);
        onFrame(NULL, sample, 2, 1, 1);
        assert(count == 1 && latest == ticket && finger == 11 && x == .75 && y == .25);
        sample[0].state = 4;
        sample[1].state = 3;
        onFrame(NULL, sample, 2, 1, 2);
        assert(count == 2);
        sample[0].state = 5;
        sample[1].state = 4;
        onFrame(NULL, sample, 2, 1, 3);
        assert(count == 1 && finger == 4);
        sample[1].state = 7;
        onFrame(NULL, sample, 2, 1, 4);
        assert(count == 0);
        sample[1].state = 4;
        sample[1].y = NAN;
        onFrame(NULL, sample, 2, 1, 5);
        assert(count == -1);
        sample[1].state = 77;
        onFrame(NULL, sample, 2, 1, 6);
        assert(count == -1 && calls == 6);
        onFrame(NULL, NULL, 1, 1, 7);
        assert(count == -1 && calls == 7);
        onFrame(NULL, sample, 33, 1, 8);
        assert(count == -1 && calls == 8);
        onFrame(NULL, NULL, 0, 1, 6);
        assert(count == 0);
        int before = calls;
        padGate(0);
        onFrame(NULL, sample, 2, 1, 7);
        assert(calls == before);
        assert(padGate(1) != ticket);
        padStop();
        puts("Passed 12 contact decoder checks");
    }
}
