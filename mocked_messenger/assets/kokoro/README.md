# Kokoro TTS assets

This app is wired to use `kokoro_tts_flutter` locally, but the Kokoro model/voice files are not checked into this repo.

Place the following files in this folder:

- `kokoro-v1.0.onnx`
- `voices.json`

The app loads them from these exact asset paths:

- `assets/kokoro/kokoro-v1.0.onnx`
- `assets/kokoro/voices.json`

After adding the files, run:

`flutter pub get`

Then rebuild the Android app.

