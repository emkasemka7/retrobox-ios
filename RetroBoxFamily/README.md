# RetroBox Family

Lightweight parental control and screen time tweak for jailbroken iOS 6.0–10.3 (`armv7`, `armv7s`, `arm64`).

## Architecture Overview

- **`Tweak.x`** — MobileSubstrate hooks split into two groups:
  - `SpringBoardHooks` (`com.apple.springboard`): starts `RBFTimeManager` on launch, swallows Home button presses while `RBFLockOverlayWindow` is visible, prompts for parent PIN on app uninstall (`blockUninstall`), and gates launching restricted bundle IDs (`blockedBundleIDs`).
  - `PreferencesHooks` (`com.apple.Preferences`): prompts for parent PIN when opening Date & Time / Time Zone settings (`blockDateTime`) or `RBFPrefsRootListController`.
- **`RBFConfigManager.{h,m}`** — Loads `/var/mobile/Library/Preferences/com.retrobox.family.plist`, listens for Darwin notification `com.retrobox.family/reload`, validates the SHA-256 `pinHash`, and provides a fail-safe `isActive` check (inactive if plist is missing, `enabled` is `NO`, or no valid 64-char SHA-256 `pinHash` is set).
- **`RBFTimeManager.{h,m}`** — Tracks daily usage using `CLOCK_MONOTONIC` (immune to wall-clock changes), enforces `dailyLimitMinutes` and `scheduleEnabled` (`allowedStartHour`–`allowedEndHour`), shows a 5-minute warning `UIAlertView`, and resets daily counters at midnight.
- **`RBFLockOverlayWindow.{h,m}`** — Full-screen lock overlay window with PIN unlock support (extend or unlock for today).
- **`RetroBoxFamilyPrefs/`** — PreferenceLoader settings bundle (`RetroBoxFamilyPrefs.bundle`) providing `RBFPrefsRootListController`, `entry.plist`, and `Resources/Root.plist`.

## Preferences Plist Schema

File path: `/var/mobile/Library/Preferences/com.retrobox.family.plist`
Reload notification: `com.retrobox.family/reload` (Darwin notification center)

| Key | Type | Default | Description |
| --- | --- | --- | --- |
| `enabled` | `BOOL` | `NO` | Master toggle (tweak stays passive unless `YES` and `pinHash` is valid) |
| `pinHash` | `NSString` | `nil` | Lowercase hex SHA-256 digest (64 chars) of the 4-digit parent PIN (never stored in plaintext) |
| `dailyLimitMinutes` | `NSInteger` | `0` | Daily screen time limit in minutes (`0` disables daily limit) |
| `scheduleEnabled` | `BOOL` | `NO` | Enables allowed hours schedule |
| `allowedStartHour` | `NSInteger` | `8` | Start hour of allowed window (`0`–`23`) |
| `allowedEndHour` | `NSInteger` | `21` | End hour of allowed window (`0`–`23`) |
| `blockUninstall` | `BOOL` | `YES` | Requires parent PIN before uninstalling apps from SpringBoard |
| `blockDateTime` | `BOOL` | `YES` | Requires parent PIN to open Date & Time / Time Zone settings |
| `blockedBundleIDs` | `NSArray<NSString *>` | `[]` | Additional blocked app bundle IDs (`com.saurik.Cydia` and `com.tigisoftware.Filza` are always included when active) |
| `blockedBundleIDsText` | `NSString` | `""` | Comma/newline-separated editor text synced into `blockedBundleIDs` by Preferences |

## Build Commands (Theos)

Targets iOS SDK `10.3` with minimum deployment `6.0` for `armv7`, `armv7s`, and `arm64`:

```bash
cd RetroBoxFamily && make clean package
```

The resulting `.deb` package (`com.retrobox.family`) is written to `RetroBoxFamily/packages/`.

## Real-Device Test Checklist (iOS 6–10)

- [ ] Install `.deb` via Cydia/Filza/dpkg and respring; verify **Settings → RetroBox Family** loads cleanly.
- [ ] Confirm **fail-safe**: with no plist or `enabled = NO` (or empty `pinHash`), apps, uninstall, and Date & Time work normally.
- [ ] Set a 4-digit PIN; verify `pinHash` (64 hex chars) is saved in `/var/mobile/Library/Preferences/com.retrobox.family.plist` and no plaintext PIN exists.
- [ ] Try an invalid PIN (e.g., 3 digits or letters); verify rejection alert appears.
- [ ] Enable protection and add a test app Bundle ID in `blockedBundleIDsText`; verify `blockedBundleIDs` array updates and launching the app prompts for PIN.
- [ ] Test `blockUninstall` (attempt to delete an app on Home screen) and `blockDateTime` (open Settings → General → Date & Time).
- [ ] Set `dailyLimitMinutes` to a low value and verify the lock overlay triggers and swallows the Home button until unlocked with the parent PIN.
- [ ] Toggle `scheduleEnabled` with a window excluding the current hour and verify immediate lock after reload notification.
- [ ] Confirm **Safe Mode recovery**: hold Volume Up while booting (Substrate Safe Mode), verify device boots cleanly and `RetroBoxFamily` can be removed or disabled via Cydia.
