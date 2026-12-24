#include "MacPulseBridging.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>
#include <mach/mach.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#pragma mark - NVMe S.M.A.R.T. Reader

static void mp_copy_cfstring_prop(io_registry_entry_t entry, CFStringRef key, char *dst, size_t dst_len) {
    if (!dst || dst_len == 0) return;
    dst[0] = '\0';

    CFTypeRef ref = IORegistryEntrySearchCFProperty(
        entry,
        kIOServicePlane,
        key,
        kCFAllocatorDefault,
        kIORegistryIterateParents | kIORegistryIterateRecursively
    );
    if (!ref) return;

    if (CFGetTypeID(ref) == CFStringGetTypeID()) {
        CFStringGetCString((CFStringRef)ref, dst, (CFIndex)dst_len, kCFStringEncodingUTF8);
    } else if (CFGetTypeID(ref) == CFDataGetTypeID()) {
        CFIndex n = CFDataGetLength((CFDataRef)ref);
        if (n > 0) {
            size_t copy_len = (size_t)n < (dst_len - 1) ? (size_t)n : (dst_len - 1);
            memcpy(dst, CFDataGetBytePtr((CFDataRef)ref), copy_len);
            dst[copy_len] = '\0';
        }
    }
    CFRelease(ref);

    // Trim trailing spaces
    size_t len = strlen(dst);
    while (len > 0 && (dst[len - 1] == ' ' || dst[len - 1] == '\n' || dst[len - 1] == '\r' || dst[len - 1] == '\t')) {
        dst[--len] = '\0';
    }
}

static int mp_try_read_nvme_service(io_service_t service, MPNVMeSMARTResult *out) {
    IOCFPlugInInterface **plugInInterface = NULL;
    SInt32 score = 0;

    kern_return_t kr = IOCreatePlugInInterfaceForService(
        service,
        kIONVMeSMARTUserClientTypeID,
        kIOCFPlugInInterfaceID,
        &plugInInterface,
        &score
    );
    if (kr != kIOReturnSuccess || plugInInterface == NULL) {
        return 0;
    }

    IONVMeSMARTInterface **smartIf = NULL;
    HRESULT res = (*plugInInterface)->QueryInterface(
        plugInInterface,
        CFUUIDGetUUIDBytes(kIONVMeSMARTInterfaceID),
        (LPVOID *)&smartIf
    );

    int success = 0;
    if (res == S_OK && smartIf != NULL) {
        NVMeSMARTData smartData;
        memset(&smartData, 0, sizeof(smartData));
        IOReturn ioRes = (*smartIf)->SMARTReadData(smartIf, &smartData);
        if (ioRes == kIOReturnSuccess) {
            size_t copy_bytes = sizeof(NVMeSMARTData);
            if (copy_bytes > sizeof(out->raw_bytes)) {
                copy_bytes = sizeof(out->raw_bytes);
            }
            memcpy(out->raw_bytes, &smartData, copy_bytes);
            mp_copy_cfstring_prop(service, CFSTR("Model Number"), out->model_name, sizeof(out->model_name));
            if (out->model_name[0] == '\0') {
                mp_copy_cfstring_prop(service, CFSTR("Product Name"), out->model_name, sizeof(out->model_name));
            }
            if (out->model_name[0] == '\0') {
                mp_copy_cfstring_prop(service, CFSTR("Device Characteristics"), out->model_name, sizeof(out->model_name));
            }
            out->ok = 1;
            success = 1;
        }
        (*smartIf)->Release(smartIf);
    }

    IODestroyPlugInInterface(plugInInterface);
    return success;
}

static int mp_scan_nvme_class(const char *class_name, MPNVMeSMARTResult *out) {
    CFMutableDictionaryRef matching = IOServiceMatching(class_name);
    if (!matching) return 0;

    io_iterator_t iter = 0;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter);
    if (kr != KERN_SUCCESS || iter == 0) {
        return 0;
    }

    int found = 0;
    io_service_t service = 0;
    while ((service = IOIteratorNext(iter)) != 0) {
        if (mp_try_read_nvme_service(service, out)) {
            IOObjectRelease(service);
            found = 1;
            break;
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);
    return found;
}

int mp_read_nvme_smart(MPNVMeSMARTResult *out) {
    if (!out) return 0;
    memset(out, 0, sizeof(*out));

    if (mp_scan_nvme_class("IONVMeBlockStorageDevice", out)) {
        return 1;
    }
    if (mp_scan_nvme_class("IONVMeController", out)) {
        return 1;
    }

    // Fallback: scan any IOService advertising NVMe SMART Capable
    CFMutableDictionaryRef matching = IOServiceMatching("IOBlockStorageDevice");
    if (!matching) return 0;
    CFDictionarySetValue(matching, CFSTR(kIOPropertyNVMeSMARTCapableKey), kCFBooleanTrue);

    io_iterator_t iter = 0;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter);
    if (kr != KERN_SUCCESS || iter == 0) {
        return 0;
    }

    int found = 0;
    io_service_t service = 0;
    while ((service = IOIteratorNext(iter)) != 0) {
        if (mp_try_read_nvme_service(service, out)) {
            IOObjectRelease(service);
            found = 1;
            break;
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);
    return found;
}

#pragma mark - AppleSMC Fan Reader

#define MP_SMC_KERNEL_INDEX 2
#define MP_SMC_CMD_READ_BYTES 5
#define MP_SMC_CMD_READ_KEYINFO 9

typedef struct {
    char major;
    char minor;
    char build;
    char reserved[1];
    uint16_t release;
} MPSMCKeyDataVers;

typedef struct {
    uint16_t version;
    uint16_t length;
    uint32_t cpuPLimit;
    uint32_t gpuPLimit;
    uint32_t memPLimit;
} MPSMCKeyDataPLimit;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    char dataAttributes;
} MPSMCKeyDataInfo;

typedef uint8_t MPSMCBytes[32];

typedef struct {
    uint32_t key;
    MPSMCKeyDataVers vers;
    MPSMCKeyDataPLimit pLimitData;
    MPSMCKeyDataInfo keyInfo;
    char result;
    char status;
    char data8;
    uint32_t data32;
    MPSMCBytes bytes;
} MPSMCKeyData;

static uint32_t mp_smc_fourcc(const char *str) {
    return ((uint32_t)(uint8_t)str[0] << 24)
         | ((uint32_t)(uint8_t)str[1] << 16)
         | ((uint32_t)(uint8_t)str[2] << 8)
         | ((uint32_t)(uint8_t)str[3]);
}

static kern_return_t mp_smc_call(io_connect_t conn, const MPSMCKeyData *input, MPSMCKeyData *output) {
    size_t input_size = sizeof(MPSMCKeyData);
    size_t output_size = sizeof(MPSMCKeyData);
    return IOConnectCallStructMethod(conn, MP_SMC_KERNEL_INDEX, input, input_size, output, &output_size);
}

static int mp_smc_read_key(io_connect_t conn, const char *key_name, MPSMCKeyData *out_data) {
    if (!key_name || strlen(key_name) != 4 || !out_data) return 0;

    MPSMCKeyData input;
    MPSMCKeyData info_out;
    memset(&input, 0, sizeof(input));
    memset(&info_out, 0, sizeof(info_out));

    input.key = mp_smc_fourcc(key_name);
    input.data8 = MP_SMC_CMD_READ_KEYINFO;

    kern_return_t kr = mp_smc_call(conn, &input, &info_out);
    if (kr != kIOReturnSuccess || info_out.keyInfo.dataSize == 0) {
        return 0;
    }

    memset(out_data, 0, sizeof(*out_data));
    input.keyInfo.dataSize = info_out.keyInfo.dataSize;
    input.data8 = MP_SMC_CMD_READ_BYTES;

    kr = mp_smc_call(conn, &input, out_data);
    if (kr != kIOReturnSuccess) {
        return 0;
    }
    out_data->keyInfo = info_out.keyInfo;
    return 1;
}

static double mp_smc_decode_number(const MPSMCKeyData *data) {
    uint32_t type = data->keyInfo.dataType;
    uint32_t sz = data->keyInfo.dataSize;

    // 'flt ' (4-byte little-endian IEEE 754 float on Apple Silicon)
    if (type == mp_smc_fourcc("flt ") && sz >= 4) {
        float val = 0.0f;
        memcpy(&val, data->bytes, sizeof(float));
        if (val >= 0.0f && val < 20000.0f) {
            return (double)val;
        }
        // Fallback big-endian check
        uint32_t be = ((uint32_t)data->bytes[0] << 24)
                    | ((uint32_t)data->bytes[1] << 16)
                    | ((uint32_t)data->bytes[2] << 8)
                    | ((uint32_t)data->bytes[3]);
        memcpy(&val, &be, sizeof(float));
        return (double)val;
    }

    // 'fpe2' (2-byte big-endian unsigned fixed-point, 14.2 format)
    if (type == mp_smc_fourcc("fpe2") && sz >= 2) {
        uint16_t raw = (uint16_t)(((uint16_t)data->bytes[0] << 8) | (uint16_t)data->bytes[1]);
        return (double)raw / 4.0;
    }

    // 'ui8 '
    if (type == mp_smc_fourcc("ui8 ") && sz >= 1) {
        return (double)data->bytes[0];
    }

    // 'ui16'
    if (type == mp_smc_fourcc("ui16") && sz >= 2) {
        uint16_t raw = (uint16_t)(((uint16_t)data->bytes[0] << 8) | (uint16_t)data->bytes[1]);
        return (double)raw;
    }

    return -1.0;
}

int mp_read_smc_fans(MPSMCFanResult *out) {
    if (!out) return 0;
    memset(out, 0, sizeof(*out));

    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == 0) {
        return 0;
    }

    io_connect_t conn = 0;
    kern_return_t kr = IOServiceOpen(service, mach_task_self(), 0, &conn);
    IOObjectRelease(service);
    if (kr != kIOReturnSuccess || conn == 0) {
        return 0;
    }

    MPSMCKeyData val;
    int fan_count = 0;
    if (mp_smc_read_key(conn, "FNum", &val)) {
        double decoded = mp_smc_decode_number(&val);
        if (decoded >= 0.0) {
            fan_count = (int)decoded;
        } else if (val.keyInfo.dataSize >= 1) {
            fan_count = (int)val.bytes[0];
        }
    }

    if (fan_count < 0) fan_count = 0;
    if (fan_count > 4) fan_count = 4;

    out->ok = 1;
    out->fan_count = fan_count;

    for (int i = 0; i < fan_count; i++) {
        char k_ac[8], k_mn[8], k_mx[8];
        snprintf(k_ac, sizeof(k_ac), "F%dAc", i);
        snprintf(k_mn, sizeof(k_mn), "F%dMn", i);
        snprintf(k_mx, sizeof(k_mx), "F%dMx", i);

        out->fans[i].index = i;
        if (mp_smc_read_key(conn, k_ac, &val)) {
            double v = mp_smc_decode_number(&val);
            if (v >= 0.0) out->fans[i].current_rpm = v;
        }
        if (mp_smc_read_key(conn, k_mn, &val)) {
            double v = mp_smc_decode_number(&val);
            if (v >= 0.0) out->fans[i].min_rpm = v;
        }
        if (mp_smc_read_key(conn, k_mx, &val)) {
            double v = mp_smc_decode_number(&val);
            if (v >= 0.0) out->fans[i].max_rpm = v;
        }
    }

    IOServiceClose(conn);
    return 1;
}
