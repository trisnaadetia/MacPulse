#ifndef MACPULSE_BRIDGING_H
#define MACPULSE_BRIDGING_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct MPNVMeSMARTResult {
    int ok;
    uint8_t raw_bytes[512];
    char model_name[128];
} MPNVMeSMARTResult;

typedef struct MPSMCFanReading {
    int index;
    double current_rpm;
    double min_rpm;
    double max_rpm;
} MPSMCFanReading;

typedef struct MPSMCFanResult {
    int ok;
    int fan_count;
    MPSMCFanReading fans[4];
} MPSMCFanResult;

int mp_read_nvme_smart(MPNVMeSMARTResult *out);
int mp_read_smc_fans(MPSMCFanResult *out);

#ifdef __cplusplus
}
#endif

#endif
