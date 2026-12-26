#include <stdint.h>
typedef void (*PadFrame)(int32_t, uintptr_t, int32_t, int32_t, double, double, double);
int32_t padStart(PadFrame handler);
int32_t padGate(int32_t enabled);
void padStop(void);
float padLevel(int32_t index);
float padAdjust(int32_t index, float delta);
int32_t padMute(void);
