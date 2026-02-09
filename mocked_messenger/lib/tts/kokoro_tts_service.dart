import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:kokoro_tts_flutter/kokoro_tts_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'wav_bytes.dart';

class KokoroTtsService {
  KokoroTtsService._();

  static final KokoroTtsService instance = KokoroTtsService._();

  static const defaultModelAssetPath = 'assets/kokoro/kokoro-v1.0.onnx';
  static const defaultVoicesAssetPath = 'assets/kokoro/voices.json';

  final AudioPlayer _player = AudioPlayer();

  Kokoro? _kokoro;
  String? _voiceId;

  Future<void> init() async {
    if (_kokoro != null) return;

    final kokoro = Kokoro(
      const KokoroConfig(
        modelPath: defaultModelAssetPath,
        voicesPath: defaultVoicesAssetPath,
      ),
    );
    await kokoro.initialize();
    _kokoro = kokoro;

    final voices = kokoro.getVoices();
    _voiceId = voices.isEmpty ? null : voices.first;
  }

  Future<void> speak(String text) async {
    await init();
    final kokoro = _kokoro!;
    final voice = _voiceId;
    if (voice == null) {
      throw StateError('No Kokoro voices available.');
    }

    final result = await kokoro.createTTS(
      text: text,
      voice: voice,
      speed: 1.0,
      lang: 'en-us',
      trim: true,
    );

    final pcm = result.toInt16PCM();
    final wav = wavBytesFromInt16PcmMono(pcm: pcm, sampleRate: result.sampleRate);

    final tmp = await getTemporaryDirectory();
    final file = File('${tmp.path}${Platform.pathSeparator}tts_${DateTime.now().microsecondsSinceEpoch}.wav');
    await file.writeAsBytes(wav, flush: true);

    await _player.setFilePath(file.path);
    await _player.play();
  }

  Future<void> stop() => _player.stop();
}

