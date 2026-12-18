# Mana for macOS

Open **Mana** in your user Applications folder. You can dictate while the sidebar says **Warming up**. If you release early, the recording waits in memory for the speech engine. The three sample buttons use bundled audio.

1. Choose **Allow** beside Microphone. Use **Enable** beside Accessibility to allow insertion into other apps. If macOS asks to relaunch, quit Mana from its fireball menu and open it again.
2. Put the cursor in a text field, hold **Control + Option**, speak and release either key. You can also click the small widget and finish with the checkmark. Esc cancels. A third key during a shortcut recording cancels the take. If VoiceOver or another app uses these keys, change the pair in Settings.
3. Choose **Kaomoji**, **Emphasis** or **Plain**. Transcription begins after release. Each take is limited to 20 seconds of English audio. The waveform responds to your voice. It does not show a live transcript.
4. Closing the window leaves the menu bar app running. If you switch fields before transcription finishes, focus the intended field and click **Click to insert** on the widget. The fireball menu also opens Recents, Settings and Quit.

## Startup and microphone

The microphone normally starts on demand. **Settings → Keep microphone warm** is off by default. Turning it on keeps the mic active between takes and buffers the last 450 ms in memory so a shortcut recording can include the beginning of your first word. macOS may show its microphone indicator throughout. Clicking Record skips the lead-in. Switch it off to stop idle capture.

Mana warms the local models at launch. After a minute without inference it asks the worker to warm up during your next recording. After five minutes of inactivity it releases the weights and stops the local language model server. After 30 minutes it closes the worker. The next shortcut starts it again while you speak. Sleep and screen lock cancel pending work and stop capture.

## Local processing

The installed app uses this machine's existing ProDictate folder, virtual environment, locally cached weights, Homebrew Python 3.12 and llama-server. Keep the project folder in place. A private subprocess reads microphone samples from a pipe. Audio is resampled in memory. Qwen runs on the loopback interface. Dictation does not call a cloud provider. Text and expression choices for the last 20 dictations stay in the app's memory until cleared or quit. Audio is not written to history.

Mana inserts at the cursor or replaces selected text through macOS Accessibility. For editors that reject direct insertion, it can send Unicode keystrokes to the same focused field. For Codex, Mana requests the editor’s accessibility tree on activation and uses Unicode input. While the tree loads, Mana checks that the window stayed focused and no intervening clicks or keystrokes occurred. Only an explicit Copy action changes the clipboard. Password fields are excluded. Some editors may reject typing or hide their focused field. Samples stay in Mana.

## Development

From this directory, run `xcrun swiftc Destination.swift tests/main.swift -o build/test-insertion && build/test-insertion` to exercise text insertion in an isolated AppKit editor.

Run `./build.sh` from this directory on an Apple Silicon Mac with macOS 14 or later and an Apple Development signing identity in Keychain. Keep the same signing team and bundle identifier across rebuilds so macOS can recognize the app. The first signed build needs its own Accessibility and Microphone approvals. The build uses an absolute path to the existing model directory. It is a local test build and has not been notarized for distribution. Review upstream model licenses before sharing.

For native fixture checks, run the built executable with MANA_FIXTURE set to an existing, writable screenshot directory. This renders the app's own views, feeds the synthetic “We won” clip through the audio buffer during startup and checks the result without recording or typing into another app.

Run the following from the project root for the lifecycle tests, audio checks and local benchmark.

```sh
xcrun swiftc -swift-version 5 -parse-as-library mac/Engine.swift mac/Capture.swift mac/Destination.swift mac/Model.swift mac/tests/Lifecycle.swift -o mac/build/test-lifecycle
mac/build/test-lifecycle
export SPEECH_FP16=1 HF_HUB_OFFLINE=1 PYTORCH_ENABLE_MPS_FALLBACK=1
.venv/bin/python -Bu mac/test_engine.py
.venv/bin/python -Bu mac/tests/cold.py
.venv/bin/python -Bu mac/benchmark.py
```

The benchmark measures receipt of a complete worker reply for each audio packet. Hardware microphone startup and insertion into an editor are outside that interval.


## Codex-style editor regression

The Electron test uses an isolated, offline contenteditable field. Run these commands from mac/ with Node and a test environment authorized for Accessibility. Each run brings a temporary test window to the front. The driver checks that its parent owns that window, and verifies Unicode input, clipboard preservation and zero Return events.

```sh
mkdir -p build
npm install --prefix build --no-save --no-package-lock electron@43.8.13
xcrun swiftc -swift-version 5 -parse-as-library Destination.swift tests/Composer.swift -o build/test-composer
export MANA_DRIVER="$PWD/build/test-composer"
build/node_modules/.bin/electron tests/composer.cjs
MANA_TEST_AX=1 build/node_modules/.bin/electron tests/composer.cjs
MANA_TEST_AX=1 MANA_SWITCH=1 build/node_modules/.bin/electron tests/composer.cjs
```
