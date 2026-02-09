# Mocked Messenger (Flutter)

A small Flutter chat UI that:

- sends messages in a simple bubble UI
- supports speech-to-text (mic button)
- can use an on-device LLM via `llama_sdk` (menu â†’ Install demo LLM)
- can read assistant replies aloud using Kokoro TTS (speaker button on replies)

## Run

This repo keeps a local Flutter SDK in `flutter_sdk/` for convenience, but it is ignored by git. You can also use your own Flutter install.

```powershell
cd mocked_messenger
..\flutter_sdk\flutter\bin\flutter.bat pub get
..\flutter_sdk\flutter\bin\flutter.bat run
```

## Android setup notes

Flutter on Windows may require:

- enabling Windows Developer Mode (symlink support)
- updating Android SDK / accepting licenses (`flutter doctor` will tell you whatâ€™s missing)

## Kokoro assets (required for TTS)

Add these files to `mocked_messenger/assets/kokoro/` (not committed):

- `kokoro-v1.0.onnx`
- `voices.json`

See `mocked_messenger/assets/kokoro/README.md` for the exact expected paths.

