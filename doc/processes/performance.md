# Performance

## What is checked, and where

| What | Limit | Checked by | Runs in CI |
|---|---|---|---|
| Waits for the system before the first screen | 8 (now 7) | `packages/flutter_base_runtime/test/bootstrap/startup_budget_test.dart` | yes, with the tests |
| Download size of the reference app, arm64 | 32 MB (now 29.1) | `tools/check_bundle_size.sh` | yes, in the release workflows |
| Cold start, median of 10 | 2000 ms | `tools/measure_performance.sh` | no, needs a phone |
| Building and drawing a frame, 90th percentile | 8 ms each | `tools/measure_performance.sh` | no, needs a phone |
| Frames that miss the refresh | 5 % | `tools/measure_performance.sh` | no, needs a phone |
| Memory after use | 350 MB | `tools/measure_performance.sh` | no, needs a phone |

Times are not checked in CI: a build machine or an emulator says nothing about
a phone and gives another number each run. The number of waits is the same on
every machine, and every wait added is a delay on every phone.

## Measuring on a phone

```bash
fvm flutter devices
bash tools/measure_performance.sh <device id>
```

Use a mid-range phone (about 4 GB of memory), charged, with power saving off.
**The demo app's data on that phone is erased.** The script starts the mock
server inside the app, signs in and makes five sales, and fails when a number
is over its limit. On an iPhone it measures frames and memory; for the start
use Xcode (Product, Profile, App Launch).

From users: `TtiTracker` sends `tti_measured` with the time from `main()` to
the first usable screen. It does not include the time the system takes to load
the app before `main()`.

## Measurements

| Date | Device | Start | Frames late | Build p90 | Draw p90 | Memory |
|---|---|---|---|---|---|---|
| 2026-12-27 | Android emulator, demo app | 1258 ms (before the changes: 1333 ms) | 90.9 % | 1.5 ms | 44.5 ms | 261 MB |
| | **a mid-range phone: not measured yet** | | | | | |

The start is the median of 18 cold starts of each version, taken in turns. The
emulator draws without a graphics chip, so its drawing times and late frames
mean nothing. Until the last row is filled, the smoothness limits are a goal,
not a result.

Of the 29.1 MB, freeRASP (`flutter_base_security`) takes 12.5 MB. An app that
does not add that integration does not download it.

## The R8 rules

`apps/flutter_base_app/android/app/proguard-rules.pro` holds only what the
libraries do not say themselves. A missing rule fails at run time, not in the
build. Checked on an emulator with a staging release: start, sign in, the
session after a restart, and the background job after the process was killed.
Not checked: push messages and scheduled notifications, which need real
Firebase keys and a phone.
