# Capture

Screenshot, screen recording, and text extraction tools.

| Command | Description |
|---------|-------------|
| `zanken-capture-android-emulator` | Open a widescreen share window for an Android emulator |
| `zanken-capture-screenrecording` | Choose a window or screen to record, or stop recording |
| `zanken-capture-screenshot` | Take a screenshot |
| `zanken-capture-text-extraction` | Extract text from a screenshot region with OCR |

## Capture one app window

To record, run `zanken screenrecord`. In the **Share Screen** dialog, open
**Window**, select the app window, and confirm. Run `zanken screenrecord` again
to stop and save the recording.

To share live in a browser or meeting app, start screen sharing from that app.
Choose **Window** or **Application Window** in the picker and select the window.

The window selection applies to video. For recordings without sound from other
apps, leave desktop audio off.

## Share a portrait Android emulator

With `adb` and a recent `scrcpy` installed, start the emulator and run
`zanken capture android-emulator`. Select **Android Emulator (Zanken Share)** in
the sharing or recording picker. This window fits the emulated display inside a
1280×720 frame with black padding. It mirrors the device display without the
emulator toolbar or device audio.

If more than one emulator is running, pass its ADB serial, for example
`zanken capture android-emulator emulator-5554`.
