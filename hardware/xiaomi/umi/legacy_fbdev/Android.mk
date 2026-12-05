LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := libumi_fbdev_blit
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := fbdev_blit.cpp
LOCAL_C_INCLUDES := $(LOCAL_PATH)
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_STATIC_LIBRARY)

include $(CLEAR_VARS)
LOCAL_MODULE := gralloc.umi
LOCAL_MODULE_TAGS := optional
# Build both ABIs and let the multilib build system place them in
# /system/lib/hw and /system/lib64/hw respectively.
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_SRC_FILES := gralloc.cpp fbdev_device.cpp
LOCAL_C_INCLUDES := $(LOCAL_PATH) hardware/libhardware/include system/core/include
LOCAL_SHARED_LIBRARIES := libcutils
LOCAL_STATIC_LIBRARIES := libumi_fbdev_blit
LOCAL_CFLAGS := -Wall -Wextra -Werror
LOCAL_CPPFLAGS := -std=gnu++11
include $(BUILD_SHARED_LIBRARY)

include $(CLEAR_VARS)
LOCAL_MODULE := umi-fbdev-blit-test
LOCAL_MODULE_TAGS := tests
LOCAL_SRC_FILES := fbdev_blit.cpp tests/fbdev_blit_test.cpp
LOCAL_C_INCLUDES := $(LOCAL_PATH)
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_HOST_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := umi-fbdev-geometry-test
LOCAL_MODULE_TAGS := tests
LOCAL_SRC_FILES := tests/fbdev_geometry_test.cpp
LOCAL_C_INCLUDES := $(LOCAL_PATH)
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_HOST_EXECUTABLE)

# Explicitly invoked target-side smoke test. This is not an init service.
# It verifies the complete gralloc -> framebuffer HAL posting path.
include $(CLEAR_VARS)
LOCAL_MODULE := umi-fbdev-smoke
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := fbdev_smoke.cpp
LOCAL_C_INCLUDES := hardware/libhardware/include system/core/include
LOCAL_SHARED_LIBRARIES := libhardware
LOCAL_CFLAGS := -Wall -Wextra -Werror
LOCAL_CPPFLAGS := -std=gnu++11
include $(BUILD_EXECUTABLE)
