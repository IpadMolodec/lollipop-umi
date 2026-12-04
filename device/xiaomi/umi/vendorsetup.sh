# Register the Xiaomi Mi 10 Lollipop product with the Android 5.0 lunch menu.
#
# Android 5.0 envsetup.sh sources device/**/vendorsetup.sh files and
# collects add_lunch_combo entries. Keep this legacy mechanism; do not use
# COMMON_LUNCH_CHOICES, which belongs to newer build-system revisions.

add_lunch_combo aosp_umi-eng
