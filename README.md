# Mocked Messenger (Flutter)

A Flutter chat-style demo app that includes:

- Chat UI with message bubbles
- Speech-to-text (mic button next to the composer)
- Optional on-device LLM replies (menu -> "Install demo LLM")
- Optional local Kokoro TTS playback (speaker button on assistant replies)

Repo layout:

- `mocked_messenger/` - Flutter app

## Prerequisites

Install Flutter for your OS:

- Flutter SDK install: https://docs.flutter.dev/get-started/install
- Android setup on Windows: https://docs.flutter.dev/get-started/install/windows/mobile

On Windows, Flutter may require enabling Developer Mode (symlink support).

## Install dependencies (the "requirements.txt" equivalent)

Flutter uses:

- `mocked_messenger/pubspec.yaml` - declared dependencies
- `mocked_messenger/pubspec.lock` - resolved versions (lockfile)

Install deps:

```powershell
cd mocked_messenger
flutter pub get
```

## Run

```powershell
cd mocked_messenger
flutter run
```

## Android notes

If `flutter doctor` reports Android issues, run:

```powershell
flutter doctor -v
flutter doctor --android-licenses
```

## On-device LLM (optional)

The app is wired to use `llama_sdk` (llama.cpp under the hood).

- In the app: menu -> "Install demo LLM"
- The model is downloaded at runtime to the app's documents directory (not committed to git)
- If no model is installed, the app falls back to returning exactly: `mocked response`

## Kokoro TTS (optional, local)

Kokoro TTS runs locally via `kokoro_tts_flutter`, but the Kokoro model/voice assets are not included in this repo.

Place these files into `mocked_messenger/assets/kokoro/`:

- `kokoro-v1.0.onnx`
- `voices.json`

See `mocked_messenger/assets/kokoro/README.md` for the exact expected asset paths.

