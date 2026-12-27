# Base Galaxy S24 layout checks

T3 `device_list` identifies the dedicated AVD as host `local`, device `Duolingo_Galaxy_S24`. The profile helper neither boots nor shuts down the AVD and uses no emulator or ADB commands.

## Verify or provision

From the repository root on an Apple Silicon Mac with JDK 21, Android SDK Command-line Tools 19.0 and the installed API 36 Google Play ARM64 image, run the offline check below. It uses the SDK libraries bundled with [avdmanager](https://developer.android.com/tools/avdmanager). The check leaves the hardware profile and AVD configuration unchanged. The SDK's `getPrefsLocation()` may create the preferences directory (normally `~/.android/`) if it is missing.

```sh
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
s24_profile() {
  "$JAVA_HOME/bin/java" -cp "$ANDROID_HOME/cmdline-tools/latest/lib/avdmanager-classpath.jar" \
    verification/device/GalaxyS24.java "$@"
}
s24_profile check
```

On a fresh host, use `s24_profile create` once after defining the function. This generates the hardware profile with the SDK's device writer, calls `avdmanager create avd` without force and then performs the same checks. The exact package is `system-images;android-36;google_apis_playstore;arm64-v8a` (revision 7 here). The helper installs nothing.

The default SDK locations are `~/.android/devices.xml` for hardware profiles and `~/.android/avd/` for AVDs. The helper creates the registry only if absent. With an existing registry, it requires an already compatible `duolingo_galaxy_s24` profile. It refuses to replace either an existing AVD directory or registration. Leave any existing profiles, devices and sessions in place. Confirm the exact host and device ID with T3 `device_list`. No launch is required.

## What the profile reproduces

- [Samsung's base S24 specifications](https://news.samsung.com/global/enter-the-new-era-of-mobile-ai-with-samsung-galaxy-s24-series) give a 6.2-inch full rectangle, reduced by rounded corners and the camera opening. The SDK profile uses the nominal diagonal and 1080 × 2340 portrait pixels, about 416 physical ppi.
- [Measured S24 display metrics](https://windowinsets.info/galaxy-s24) give 480 logical dpi (xxhdpi), or 3 px per dp under [Android's scaling rule](https://developer.android.com/training/multiscreen/screendensities). The full screen is 360 × 780 dp before insets. The reported 103 px top and 144 px bottom insets are reference measurements only.
- [Samsung defaults to on-screen buttons](https://www.samsung.com/latin_en/support/mobile-devices/optimized-navigation-bar-functions-on-galaxy-devices/). The SDK's soft buttons setting (`hw.mainKeys=no`) excludes physical Home and Back keys. Android chooses the navigation mode at runtime.

## Observed on the dedicated AVD

The booted AVD reported 1080 × 2340 px at 480 dpi and a 72 px top inset. After switching to **3-button navigation** in the dedicated AVD's Settings UI, the bottom inset was 144 px. The buttons followed Google's stock order, **Back, Home, Recents** from left to right. These are runtime observations. Recheck the navigation mode and insets after a reset or image change.

## Limits

This is a stock Google API 36 ARM64 image without Samsung One UI. The SDK profile label does not reproduce Samsung's fonts, button order, status bar, camera cutout, corner masking or exact safe area. The AVD uses SDK defaults of 60 Hz and 2 GiB RAM. Its Google Play image tag and the separate `PlayStore.enabled=no` flag are both present. Offline checks verify the registered profile, AVD configuration and image path only. They do not test app rendering, performance, navigation mode or Play services behavior.
