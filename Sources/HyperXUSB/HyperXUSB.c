#include "HyperXUSB.h"

#include <stdio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>

#define VID 0x0951
#define PID 0x16D2

// Interfaces with a boot keyboard (standard keyboard + NKRO).
static const UInt16 bootInterfaces[] = {0, 2};

// The device is never opened exclusively, so the keyboard keeps working normally.
static IOUSBDeviceInterface **openDevice(void) {
    CFMutableDictionaryRef m = IOServiceMatching("IOUSBHostDevice");
    int vid = VID, pid = PID;
    CFNumberRef v = CFNumberCreate(NULL, kCFNumberIntType, &vid);
    CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &pid);
    CFDictionarySetValue(m, CFSTR("idVendor"), v);
    CFDictionarySetValue(m, CFSTR("idProduct"), p);
    CFRelease(v); CFRelease(p);

    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, m);
    if (!svc) return NULL;

    IOCFPlugInInterface **plug = NULL; SInt32 score = 0;
    kern_return_t kr = IOCreatePlugInInterfaceForService(svc, kIOUSBDeviceUserClientTypeID,
                                                         kIOCFPlugInInterfaceID, &plug, &score);
    IOObjectRelease(svc);
    if (kr != KERN_SUCCESS || !plug) return NULL;

    IOUSBDeviceInterface **dev = NULL;
    (*plug)->QueryInterface(plug, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&dev);
    (*plug)->Release(plug);
    return dev;
}

static IOReturn request(IOUSBDeviceInterface **dev, UInt8 type, UInt8 req, UInt16 value,
                        UInt16 index, UInt16 len, void *data) {
    IOUSBDevRequest r = { .bmRequestType = type, .bRequest = req, .wValue = value,
                          .wIndex = index, .wLength = len, .pData = data };
    return (*dev)->DeviceRequest(dev, &r);
}

IOReturn hx_enable_report_protocol(void) {
    IOUSBDeviceInterface **dev = openDevice();
    if (!dev) return kIOReturnNoDevice;

    IOReturn result = kIOReturnSuccess;
    for (size_t i = 0; i < sizeof bootInterfaces / sizeof *bootInterfaces; i++) {
        UInt16 iface = bootInterfaces[i];
        UInt8 proto = 0xFF;
        // SET_PROTOCOL(report = 1), then GET_PROTOCOL to verify (HID 1.11 §7.2.5–7.2.6)
        IOReturn r = request(dev, 0x21, 0x0B, 1, iface, 0, NULL);
        if (r == kIOReturnSuccess) r = request(dev, 0xA1, 0x03, 0, iface, 1, &proto);
        if (r == kIOReturnSuccess && proto != 1) r = kIOReturnError;
        if (r != kIOReturnSuccess) result = r;
    }
    (*dev)->Release(dev);
    return result;
}

const char *hx_err(IOReturn r) {
    static char buf[32];
    switch (r) {
        case kIOReturnSuccess: return "OK";
        case kIOReturnNoDevice: return "keyboard not found";
        case kIOReturnNotPermitted: return "NotPermitted";
        case kIOReturnExclusiveAccess: return "ExclusiveAccess";
        case kIOUSBPipeStalled: return "Stall (not supported)";
        default: snprintf(buf, sizeof buf, "0x%08x", r); return buf;
    }
}
