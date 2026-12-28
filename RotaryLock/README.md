# RotaryLock

Classic brushed-metal rotary telephone dial lockscreen passcode tweak for jailbroken iOS 6.0–10.3 (`armv7` + `arm64`, `-fobjc-arc`, iPhone & iPad portrait/landscape).

## How Passcode Interception Works

- **iOS 6 (`IOS6Hooks`):** Hooks `SBDeviceLockViewWithKeypad` (guarded in `%ctor` via `objc_getClass` + `instancesRespondToSelector:`). Hides the standard 0–9 keypad buttons while keeping the top passcode dots and bottom Cancel / Emergency buttons visible, then feeds each dialed digit into `-[SBDeviceLockViewWithKeypad phonePad:appendString:]`.
- **iOS 7–10 (`IOS7To10Hooks`):** Hooks `SBUIPasscodeLockViewSimpleFixedDigitKeypad` (guarded in `%ctor`). Hides the standard `SBUIPasscodeLockNumberPad` / `TPNumberPad` digit buttons while preserving top passcode dots and bottom Cancel / Emergency buttons, then forwards each dialed digit to `passcodeLockNumberPad:keyDown:` / `keyUp:` (with safe fallbacks to `_numberPadButtonHit:` and `_entryField.appendString:`), so native unlock, wrong-passcode shake, and lockout behavior remain intact.
- **Safe Mode Prevention:** Hooks are strictly scoped to `com.apple.springboard`, isolated into version-specific `%group`s, and never create UI inside `%ctor`.

## Assets & Background Removal

Processed transparent RGBA PNGs live at:
- `RotaryLock/layout/Library/Application Support/RotaryLock/dial_wheel.png`
- `RotaryLock/layout/Library/Application Support/RotaryLock/dial_numbers.png`

Regenerate from white-background or RGBA source images:

```bash
python3 RotaryLock/scripts/remove_white_bg.py <wheel_src> <numbers_src> "RotaryLock/layout/Library/Application Support/RotaryLock" --size 1024
```

If PNGs are absent at runtime, `RotaryDialView` renders a clean CoreGraphics / `UILabel` programmatic fallback.

## Building (Theos)

Targets iOS SDK `10.3` with minimum deployment `6.0` for `armv7` and `arm64` (works with Theos Linux toolchain and `latest` on macOS):

```bash
cd RotaryLock && make clean package FINALPACKAGE=1
```

Package identifier: `com.retrobox.rotarylock` (`Version: 1.0.0`, `Depends: mobilesubstrate, firmware (>= 6.0)`).
