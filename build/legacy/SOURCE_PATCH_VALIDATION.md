# Exact Android 5.0.0_r1 patch compatibility check

The host workflow performs a deliberately bounded source fetch before building
the legacy host container.

`check-source-patches.sh` reads each project's effective remote and revision
from the official `android-5.0.0_r1` manifest, fetches only:

- `frameworks/native`
- `frameworks/base`
- `packages/apps/Launcher2`

It then runs `git apply --unidiff-zero --check` for all seven local patches. The
`--unidiff-zero` option is required because the repository patches intentionally
use zero-context hunks. The check does
not modify the fetched source trees and does not sync the rest of AOSP.

This proves only that the patches apply to the exact pinned source revisions.
It does not prove that the patched platform builds, that all product package
providers are present, or that a boot image can be assembled.


## Verified result

The GitHub Actions run #34 (commit `4bc912ad75cdbbf16d94dd676647796b9b189351`)
completed the exact-source patch-validation step successfully. All seven local
patches passed against the manifest-pinned Android 5.0.0_r1 revisions. This is
patch applicability only, not a full AOSP build or device boot.
