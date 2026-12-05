#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 /path/to/platform/build(android-5.0.0_r1)" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AOSP_BUILD_DIR="$(cd "$1" && pwd)"

for required in \
  "$AOSP_BUILD_DIR/core/node_fns.mk" \
  "$AOSP_BUILD_DIR/core/product.mk" \
  "$AOSP_BUILD_DIR/core/device.mk" \
  "$AOSP_BUILD_DIR/core/product_config.mk" \
  "$AOSP_BUILD_DIR/envsetup.sh" \
  "$AOSP_BUILD_DIR/target/product/AndroidProducts.mk" \
  "$AOSP_BUILD_DIR/target/product/languages_full.mk" \
  "$ROOT/device/xiaomi/umi/AndroidProducts.mk" \
  "$ROOT/device/xiaomi/umi/aosp_umi.mk"; do
  test -s "$required" || {
    echo "Missing required product-resolution input: $required" >&2
    exit 1
  }
done

# AOSP r1 product files contain a legacy relative include of
# build/target/product/languages_full.mk. Mirror the real source-tree layout
# without modifying tracked files, then remove the temporary link on exit.
target_link="$ROOT/build/target"
core_link="$ROOT/build/core"
envsetup_link="$ROOT/build/envsetup.sh"
for link in "$target_link" "$core_link" "$envsetup_link"; do
  if [[ -e "$link" || -L "$link" ]]; then
    echo "Refusing to replace existing path: $link" >&2
    exit 1
  fi
done
ln -s "$AOSP_BUILD_DIR/target" "$target_link"
ln -s "$AOSP_BUILD_DIR/core" "$core_link"
ln -s "$AOSP_BUILD_DIR/envsetup.sh" "$envsetup_link"

tmpdir="$(mktemp -d)"
cleanup() {
  rm -rf "$tmpdir"
  rm -f "$target_link" "$core_link" "$envsetup_link"
}
trap cleanup EXIT

cat > "$tmpdir/Makefile" <<'MAKE'
empty :=
space := $(empty) $(empty)

AOSP_BUILD_DIR ?=
SRC_TARGET_DIR := build/target
BUILD_SYSTEM := $(AOSP_BUILD_DIR)/core
TARGET_PRODUCT := aosp_umi

include $(BUILD_SYSTEM)/node_fns.mk
include $(BUILD_SYSTEM)/product.mk
include $(BUILD_SYSTEM)/device.mk

# product_config.mk defines this identifier validator before it calls
# check-all-products. Keep the exact r1 helper here because the harness
# imports product.mk/node_fns.mk directly, without running the full build.
_ici_digits := 0 1 2 3 4 5 6 7 8 9
_ici_alphaunderscore := \
    a b c d e f g h i j k l m n o p q r s t u v w x y z \
    A B C D E F G H I J K L M N O P Q R S T U V W X Y Z _
define is-c-identifier
$(strip \
  $(if $(1), \
    $(if $(filter $(addsuffix %,$(_ici_digits)),$(1)), \
     , \
      $(eval w := $(1)) \
      $(foreach c,$(_ici_digits) $(_ici_alphaunderscore), \
        $(eval w := $(subst $(c),,$(w))) \
       ) \
      $(if $(w),,TRUE) \
      $(eval w :=) \
     ) \
   ) \
 )
endef

# Use AOSP r1's own AndroidProducts.mk discovery and import functions.
all_product_configs := $(get-all-product-makefiles)

# This is the product-selection logic from AOSP r1 product_config.mk.
current_product_makefile :=
all_product_makefiles :=
$(foreach f, $(all_product_configs),\
    $(eval _cpm_words := $(subst :,$(space),$(f)))\
    $(eval _cpm_word1 := $(word 1,$(_cpm_words)))\
    $(eval _cpm_word2 := $(word 2,$(_cpm_words)))\
    $(if $(_cpm_word2),\
        $(eval all_product_makefiles += $(_cpm_word2))\
        $(if $(filter $(TARGET_PRODUCT),$(_cpm_word1)),\
            $(eval current_product_makefile += $(_cpm_word2)),),\
        $(eval all_product_makefiles += $(f))\
        $(if $(filter $(TARGET_PRODUCT),$(basename $(notdir $(f)))),\
            $(eval current_product_makefile += $(f)),)))
current_product_makefile := $(strip $(current_product_makefile))

ifeq ($(current_product_makefile),)
$(error AOSP r1 cannot locate product "$(TARGET_PRODUCT)")
endif
ifneq (1,$(words $(current_product_makefile)))
$(error AOSP r1 product "$(TARGET_PRODUCT)" is ambiguous: $(current_product_makefile))
endif

$(call import-products,$(current_product_makefile))
$(check-all-products)

INTERNAL_PRODUCT := $(call resolve-short-product-name,$(TARGET_PRODUCT))
ifneq ($(current_product_makefile),$(INTERNAL_PRODUCT))
$(error PRODUCT_NAME mismatch: $(current_product_makefile) != $(INTERNAL_PRODUCT))
endif

resolved_name := $(PRODUCTS.$(INTERNAL_PRODUCT).PRODUCT_NAME)
resolved_brand := $(PRODUCTS.$(INTERNAL_PRODUCT).PRODUCT_BRAND)
resolved_device := $(PRODUCTS.$(INTERNAL_PRODUCT).PRODUCT_DEVICE)
resolved_model := $(PRODUCTS.$(INTERNAL_PRODUCT).PRODUCT_MODEL)
resolved_packages := $(PRODUCTS.$(INTERNAL_PRODUCT).PRODUCT_PACKAGES)
TARGET_DEVICE := $(resolved_device)

# Mirror the board-config discovery and inclusion logic from AOSP r1
# core/envsetup.mk (lines 146-166). This checks the actual device tree path
# and parses the project's BoardConfig.mk with GNU make.
board_config_mk := \
    $(strip $(wildcard \
        $(SRC_TARGET_DIR)/board/$(TARGET_DEVICE)/BoardConfig.mk \
        $(shell test -d device && find device -maxdepth 4 -path '*/$(TARGET_DEVICE)/BoardConfig.mk') \
        $(shell test -d vendor && find vendor -maxdepth 4 -path '*/$(TARGET_DEVICE)/BoardConfig.mk') \
    ))
ifeq ($(board_config_mk),)
$(error AOSP r1 board discovery cannot find BoardConfig.mk for $(TARGET_DEVICE))
endif
ifneq (1,$(words $(board_config_mk)))
$(error AOSP r1 board discovery found multiple BoardConfig.mk files: $(board_config_mk))
endif
include $(board_config_mk)
TARGET_DEVICE_DIR := $(patsubst %/,%,$(dir $(board_config_mk)))

ifneq ($(resolved_name),aosp_umi)
$(error Unexpected PRODUCT_NAME: "$(resolved_name)")
endif
ifneq ($(resolved_brand),Xiaomi)
$(error Unexpected PRODUCT_BRAND: "$(resolved_brand)")
endif
ifneq ($(resolved_device),umi)
$(error Unexpected PRODUCT_DEVICE: "$(resolved_device)")
endif
ifeq ($(filter Launcher2,$(resolved_packages)),)
$(error Launcher2 is absent from the resolved product package set)
endif
ifneq ($(TARGET_ARCH),arm64)
$(error Expected TARGET_ARCH=arm64, got "$(TARGET_ARCH)")
endif
ifneq ($(TARGET_2ND_ARCH),arm)
$(error Expected TARGET_2ND_ARCH=arm, got "$(TARGET_2ND_ARCH)")
endif
ifneq ($(TARGET_USES_64_BIT_BINDER),true)
$(error Expected 64-bit Binder, got "$(TARGET_USES_64_BIT_BINDER)")
endif
ifeq ($(TARGET_DEVICE_DIR),)
$(error TARGET_DEVICE_DIR was not set by BoardConfig discovery)
endif
ifeq ($(wildcard $(BUILD_SYSTEM)/combo/arch/$(TARGET_ARCH)/$(TARGET_ARCH_VARIANT).mk),)
$(error AOSP r1 has no ARM64 arch variant file for $(TARGET_ARCH)/$(TARGET_ARCH_VARIANT))
endif
ifeq ($(wildcard $(BUILD_SYSTEM)/combo/arch/$(TARGET_2ND_ARCH)/$(TARGET_2ND_ARCH_VARIANT).mk),)
$(error AOSP r1 has no secondary ARM arch variant file for $(TARGET_2ND_ARCH)/$(TARGET_2ND_ARCH_VARIANT))
endif

$(info AOSP_R1_PRODUCT_RESOLUTION=PASS)
$(info BOARD_CONFIG=$(board_config_mk))
$(info TARGET_DEVICE_DIR=$(TARGET_DEVICE_DIR))
$(info TARGET_ARCH=$(TARGET_ARCH))
$(info TARGET_2ND_ARCH=$(TARGET_2ND_ARCH))
$(info TARGET_USES_64_BIT_BINDER=$(TARGET_USES_64_BIT_BINDER))
$(info ARM64_ARCH_VARIANT_MAKEFILE=$(BUILD_SYSTEM)/combo/arch/$(TARGET_ARCH)/$(TARGET_ARCH_VARIANT).mk)
$(info ARM32_ARCH_VARIANT_MAKEFILE=$(BUILD_SYSTEM)/combo/arch/$(TARGET_2ND_ARCH)/$(TARGET_2ND_ARCH_VARIANT).mk)
$(info PRODUCT_MAKEFILE=$(current_product_makefile))
$(info PRODUCT_NAME=$(resolved_name))
$(info PRODUCT_BRAND=$(resolved_brand))
$(info PRODUCT_DEVICE=$(resolved_device))
$(info PRODUCT_MODEL=$(resolved_model))
$(info PRODUCT_PACKAGES_COUNT=$(words $(resolved_packages)))
$(info LAUNCHER2_IN_RESOLVED_PACKAGES=yes)

# Exercise AOSP r1's actual combo/select.mk twice, once for each target ABI.
# The compiler binaries are not downloaded in this scoped resolver job, so
# validate the resolved compiler paths and flags, not compiler execution.
TARGET_OS := linux
HOST_OS := linux
HOST_PREBUILT_TAG := linux-x86
HOST_EXECUTABLE_SUFFIX :=
BUILD_COMBOS := $(BUILD_SYSTEM)/combo
TARGET_OUT_INTERMEDIATE_LIBRARIES := out/target/product/umi/obj/lib
2ND_TARGET_OUT_INTERMEDIATE_LIBRARIES := out/target/product/umi/obj_arm/lib
TARGET_2ND_ARCH_VAR_PREFIX := 2ND_
define select-android-config-h
build/core/combo/include/arch/$(1)/AndroidConfig.h
endef

combo_target := TARGET_
combo_2nd_arch_prefix :=
include $(BUILD_SYSTEM)/combo/select.mk

combo_target := TARGET_
combo_2nd_arch_prefix := $(TARGET_2ND_ARCH_VAR_PREFIX)
include $(BUILD_SYSTEM)/combo/select.mk

expected_arm64_toolchain := prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/bin/aarch64-linux-android-
expected_arm32_toolchain := prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8/bin/arm-linux-androideabi-
ifneq ($(TARGET_TOOLS_PREFIX),$(expected_arm64_toolchain))
$(error AOSP r1 selected unexpected ARM64 tools prefix: "$(TARGET_TOOLS_PREFIX)")
endif
ifneq ($(2ND_TARGET_TOOLS_PREFIX),$(expected_arm32_toolchain))
$(error AOSP r1 selected unexpected ARMv7 tools prefix: "$(2ND_TARGET_TOOLS_PREFIX)")
endif
ifneq ($(TARGET_CC),$(expected_arm64_toolchain)gcc)
$(error AOSP r1 selected unexpected ARM64 compiler: "$(TARGET_CC)")
endif
ifneq ($(2ND_TARGET_CC),$(expected_arm32_toolchain)gcc)
$(error AOSP r1 selected unexpected ARMv7 compiler: "$(2ND_TARGET_CC)")
endif
ifneq ($(filter -march=armv7-a,$(2ND_TARGET_GLOBAL_CFLAGS)),-march=armv7-a)
$(error AOSP r1 did not select the expected ARMv7 baseline flags: "$(2ND_TARGET_GLOBAL_CFLAGS)")
endif
ifneq ($(filter -mfpu=neon,$(2ND_TARGET_GLOBAL_CFLAGS)),-mfpu=neon)
$(error AOSP r1 did not select ARMv7 NEON flags: "$(2ND_TARGET_GLOBAL_CFLAGS)")
endif
ifneq ($(filter -march=armv7-a -mfpu=neon,$(TARGET_GLOBAL_CFLAGS)),)
$(error ARMv7 flags leaked into ARM64 CFLAGS: "$(TARGET_GLOBAL_CFLAGS)")
endif
ifneq ($(filter -msoft-float,$(TARGET_GLOBAL_CFLAGS)),)
$(error ARMv7 soft-float flag leaked into ARM64 CFLAGS: "$(TARGET_GLOBAL_CFLAGS)")
endif
ifeq ($(wildcard $(android_config_h)),)
$(error Missing ARMv7 AndroidConfig.h: "$(android_config_h)")
endif
ifeq ($(wildcard build/core/combo/include/arch/linux-arm64/AndroidConfig.h),)
$(error Missing AOSP r1 ARM64 AndroidConfig.h)
endif
ifeq ($(wildcard build/core/combo/include/arch/linux-arm/AndroidConfig.h),)
$(error Missing AOSP r1 ARMv7 AndroidConfig.h)
endif

# Resolve the ABI lists with the exact AOSP r1 core/config.mk logic.
ifneq ($(filter %64,$(TARGET_ARCH)),)
TARGET_IS_64_BIT := true
endif
ifeq (,$(TARGET_SUPPORTS_32_BIT_APPS)$(TARGET_SUPPORTS_64_BIT_APPS))
TARGET_SUPPORTS_32_BIT_APPS := true
endif
ifeq (,$(TARGET_CPU_ABI_LIST_64_BIT))
ifeq (true|true,$(TARGET_IS_64_BIT)|$(TARGET_SUPPORTS_64_BIT_APPS))
TARGET_CPU_ABI_LIST_64_BIT := $(TARGET_CPU_ABI) $(TARGET_CPU_ABI2)
endif
endif
ifeq (,$(TARGET_CPU_ABI_LIST_32_BIT))
ifneq (true,$(TARGET_IS_64_BIT))
TARGET_CPU_ABI_LIST_32_BIT := $(TARGET_CPU_ABI) $(TARGET_CPU_ABI2)
else
ifeq (true,$(TARGET_SUPPORTS_32_BIT_APPS))
TARGET_CPU_ABI_LIST_32_BIT := $(TARGET_2ND_CPU_ABI) $(TARGET_2ND_CPU_ABI2)
endif
endif
endif
ifeq (,$(TARGET_CPU_ABI_LIST))
ifeq ($(TARGET_IS_64_BIT)|$(TARGET_PREFER_32_BIT_APPS),true|true)
TARGET_CPU_ABI_LIST := $(TARGET_CPU_ABI_LIST_32_BIT) $(TARGET_CPU_ABI_LIST_64_BIT)
else
TARGET_CPU_ABI_LIST := $(TARGET_CPU_ABI_LIST_64_BIT) $(TARGET_CPU_ABI_LIST_32_BIT)
endif
endif
comma := ,
TARGET_CPU_ABI_LIST := $(subst $(space),$(comma),$(strip $(TARGET_CPU_ABI_LIST)))
TARGET_CPU_ABI_LIST_32_BIT := $(subst $(space),$(comma),$(strip $(TARGET_CPU_ABI_LIST_32_BIT)))
TARGET_CPU_ABI_LIST_64_BIT := $(subst $(space),$(comma),$(strip $(TARGET_CPU_ABI_LIST_64_BIT)))

ifneq ($(TARGET_CPU_ABI_LIST_64_BIT),arm64-v8a)
$(error Unexpected 64-bit ABI list: "$(TARGET_CPU_ABI_LIST_64_BIT)")
endif
ifneq ($(TARGET_CPU_ABI_LIST_32_BIT),armeabi-v7a,armeabi)
$(error Unexpected 32-bit ABI list: "$(TARGET_CPU_ABI_LIST_32_BIT)")
endif
ifneq ($(TARGET_CPU_ABI_LIST),arm64-v8a,armeabi-v7a,armeabi)
$(error Unexpected combined ABI list: "$(TARGET_CPU_ABI_LIST)")
endif
ifneq ($(TARGET_SUPPORTS_64_BIT_APPS),true)
$(error Product does not enable 64-bit apps)
endif

$(info ARM64_TARGET_CC=$(TARGET_CC))
$(info ARM64_TARGET_CXX=$(TARGET_CXX))
$(info ARM64_TOOLCHAIN_ROOT=$(TARGET_TOOLCHAIN_ROOT))
$(info ARM64_GLOBAL_CFLAGS=$(TARGET_GLOBAL_CFLAGS))
$(info ARM32_TARGET_CC=$(2ND_TARGET_CC))
$(info ARM32_TARGET_CXX=$(2ND_TARGET_CXX))
$(info ARM32_TOOLCHAIN_ROOT=$(2ND_TARGET_TOOLCHAIN_ROOT))
$(info ARM32_GLOBAL_CFLAGS=$(2ND_TARGET_GLOBAL_CFLAGS))
$(info TARGET_CPU_ABI_LIST=$(TARGET_CPU_ABI_LIST))
$(info TARGET_CPU_ABI_LIST_64_BIT=$(TARGET_CPU_ABI_LIST_64_BIT))
$(info TARGET_CPU_ABI_LIST_32_BIT=$(TARGET_CPU_ABI_LIST_32_BIT))
$(info AOSP_R1_COMBO_SELECT=PASS)

.PHONY: all
all: ;
MAKE

echo "Running the Android 5.0.0_r1 product discovery/import/validation functions..."
make --no-print-directory -f "$tmpdir/Makefile" AOSP_BUILD_DIR="$AOSP_BUILD_DIR" --no-builtin-rules

# The previous makefile is a deliberately scoped audit. Now exercise the
# actual Android 5.0.0_r1 config.mk entry point used by envsetup.sh's
# get_build_var(), which includes the real envsetup.mk, product_config.mk,
# BoardConfig discovery, host/target combo selection, and ABI-list logic.
run_aosp_dumpvar() {
  local variable="$1"
  (
    cd "$ROOT"
    CALLED_FROM_SETUP=true \
      BUILD_SYSTEM=build/core \
      TARGET_PRODUCT=aosp_umi \
      TARGET_BUILD_VARIANT=eng \
      make --no-print-directory -f build/core/config.mk "dumpvar-$variable"
  )
}

echo "Running exact AOSP r1 config.mk dumpvar entry point..."
actual_device="$(run_aosp_dumpvar TARGET_DEVICE)"
actual_arch="$(run_aosp_dumpvar TARGET_ARCH)"
actual_2nd_arch="$(run_aosp_dumpvar TARGET_2ND_ARCH)"
actual_abi_list="$(run_aosp_dumpvar TARGET_CPU_ABI_LIST)"
actual_abi_list_32="$(run_aosp_dumpvar TARGET_CPU_ABI_LIST_32_BIT)"
actual_abi_list_64="$(run_aosp_dumpvar TARGET_CPU_ABI_LIST_64_BIT)"
actual_cc="$(run_aosp_dumpvar TARGET_CC)"
actual_2nd_cc="$(run_aosp_dumpvar 2ND_TARGET_CC)"

[[ "$actual_device" == "umi" ]] || { echo "config.mk TARGET_DEVICE mismatch: $actual_device" >&2; exit 1; }
[[ "$actual_arch" == "arm64" ]] || { echo "config.mk TARGET_ARCH mismatch: $actual_arch" >&2; exit 1; }
[[ "$actual_2nd_arch" == "arm" ]] || { echo "config.mk TARGET_2ND_ARCH mismatch: $actual_2nd_arch" >&2; exit 1; }
[[ "$actual_abi_list" == "arm64-v8a,armeabi-v7a,armeabi" ]] || { echo "config.mk ABI list mismatch: $actual_abi_list" >&2; exit 1; }
[[ "$actual_abi_list_32" == "armeabi-v7a,armeabi" ]] || { echo "config.mk 32-bit ABI list mismatch: $actual_abi_list_32" >&2; exit 1; }
[[ "$actual_abi_list_64" == "arm64-v8a" ]] || { echo "config.mk 64-bit ABI list mismatch: $actual_abi_list_64" >&2; exit 1; }
[[ "$actual_cc" == "prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/bin/aarch64-linux-android-gcc" ]] || { echo "config.mk ARM64 compiler mismatch: $actual_cc" >&2; exit 1; }
[[ "$actual_2nd_cc" == "prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8/bin/arm-linux-androideabi-gcc" ]] || { echo "config.mk ARMv7 compiler mismatch: $actual_2nd_cc" >&2; exit 1; }

printf 'AOSP_R1_CONFIG_MK=PASS\n'
printf 'CONFIG_MK_TARGET_DEVICE=%s\n' "$actual_device"
printf 'CONFIG_MK_TARGET_ARCH=%s\n' "$actual_arch"
printf 'CONFIG_MK_TARGET_2ND_ARCH=%s\n' "$actual_2nd_arch"
printf 'CONFIG_MK_TARGET_CPU_ABI_LIST=%s\n' "$actual_abi_list"
printf 'CONFIG_MK_TARGET_CC=%s\n' "$actual_cc"
printf 'CONFIG_MK_2ND_TARGET_CC=%s\n' "$actual_2nd_cc"

# Finally run the actual r1 shell lunch function, not a reimplementation.
# The build tree links above provide the exact source-tree paths that gettop()
# and get_build_var() expect; GCC prebuilts and JDK 8 are installed by CI.
echo "Running exact AOSP r1 lunch aosp_umi-eng..."
(
  cd "$ROOT"
  # AOSP's interactive envsetup assumes an ordinary user shell, not the
  # harness's strict nounset mode. Match the shell semantics of a real lunch.
  set +u
  source build/envsetup.sh
  lunch aosp_umi-eng
  [[ "$TARGET_PRODUCT" == "aosp_umi" ]]
  [[ "$TARGET_BUILD_VARIANT" == "eng" ]]
  [[ "$ANDROID_BUILD_TOP" == "$ROOT" ]]
  [[ "$(get_build_var TARGET_DEVICE)" == "umi" ]]
  [[ "$(get_build_var TARGET_ARCH)" == "arm64" ]]
  [[ "$(get_build_var TARGET_2ND_ARCH)" == "arm" ]]
  echo "AOSP_R1_LUNCH_AOSP_UMI_ENG=PASS"
)
