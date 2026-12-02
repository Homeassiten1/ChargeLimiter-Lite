/*
 * Minimal shim for <IOKit/hid/IOHIDService.h>
 *
 * 原工程依赖 Theos 的 /opt/theos/vendor/include 里的完整 IOKit HID 头，
 * 而在纯 Xcode 环境（如 GitHub Actions）里没有这些私有头。
 * ChargeLimiter 只用到 IOHIDServiceRef / IOHIDEventRef 两个不透明指针类型
 * （见 ui.h 的 BKSHIDEventRegisterEventCallback 声明），因此这里给出等价定义即可。
 */
#ifndef CL_IOHIDSERVICE_SHIM_H
#define CL_IOHIDSERVICE_SHIM_H

#include <IOKit/IOKitLib.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct __IOHIDService* IOHIDServiceRef;
typedef struct __IOHIDEvent* IOHIDEventRef;

#ifdef __cplusplus
}
#endif

#endif /* CL_IOHIDSERVICE_SHIM_H */