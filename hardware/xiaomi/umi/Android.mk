LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := umi-fbdev-probe
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := tools/fbdev_probe.cpp
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := umi-binder-device-probe
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := tests/binder_device_probe.cpp
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

# Include the CPU framebuffer helper and its host-side test target.
include $(call all-makefiles-under, $(LOCAL_PATH))
