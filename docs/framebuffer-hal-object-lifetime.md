# Framebuffer HAL object lifetime

Date: 2026-12-05

## ABI constraint

Android's framebuffer HAL declares the geometry and timing fields of
`framebuffer_device_t` as const: `flags`, `width`, `height`, `stride`,
`format`, `xdpi`, `ydpi`, `fps`, `minSwapInterval`,
`maxSwapInterval`, and `numFramebuffers`.

Those values are part of the device descriptor and must be established when
the C++ object is constructed. Writing to them later through `const_cast`
does not make the underlying object mutable and is undefined behavior.

## Implementation

The fbdev implementation now:

1. Allocates the containing `FbdevContext` as a C++ object with
   `new (std::nothrow)`.
2. Initializes the framebuffer descriptor's const members in an aggregate
   placement-new expression after the framebuffer metadata has been queried
   and validated.
3. Assigns the non-const `hw_device_t` callbacks and module pointer after
   construction.
4. Destroys the context with `delete` after unmapping the framebuffer,
   closing its file descriptor, and destroying the initialized mutex.

The framebuffer descriptor remains the first member of `FbdevContext`, so
the HAL's `hw_device_t*` entry point continues to refer to the containing
context at the same address.

## Validation boundary

GitHub Actions run #95 compiles the change against the Android 5.0 HAL headers
and target ARM toolchains. A passing compile confirms the ABI declaration and
initializer shape are accepted by the compiler; it does not validate the
actual Mi 10 display driver, panel pixel format, memory mapping, or on-device
posting behavior.

No phone partition has been modified and no image has been flashed.
