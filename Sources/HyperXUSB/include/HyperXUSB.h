#ifndef HYPERX_USB_H
#define HYPERX_USB_H

#include <IOKit/IOReturn.h>

// HyperX Alloy FPS Pro (VID 0x0951, PID 0x16D2).
//
// macOS leaves the keyboard interfaces (0 and 2) in HID boot protocol, and in that
// mode the firmware disables the FN layer (media, volume, LED brightness/modes,
// game mode). This sends the standard HID SET_PROTOCOL(report) request to both and
// verifies it with GET_PROTOCOL. Returns kIOReturnSuccess when both are in report mode,
// kIOReturnNoDevice when the keyboard isn't connected.
IOReturn hx_enable_report_protocol(void);

/// Human-readable IOReturn.
const char *hx_err(IOReturn r);

#endif
