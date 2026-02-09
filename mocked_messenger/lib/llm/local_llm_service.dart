import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:llama_sdk/llama_sdk.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/message.dart';

enum LlmInstallStatus { notInstalled, downloading, ready, error }

class LlmState {
  const LlmState({
    required this.status,
    this.progress,
    this.message,
    this.modelPath,
  });

  final LlmInstallStatus status;
  final double? progress; // 0..1
  final String? message;
  final String? modelPath;

  LlmState copyWith({
    LlmInstallStatus? status,
    double? progress,
    String? message,
    String? modelPath,
  }) {
    return LlmState(
      status: status ?? this.status,
      progress: progress,
      message: message ?? this.message,
      modelPath: modelPath ?? this.modelPath,
    );
  }
}

class LocalLlmService {
  LocalLlmService._();

  static final LocalLlmService instance = LocalLlmService._();

  static const _prefsKeyModelPath = 'llm_model_path';

  static final Uri demoModelUrl = Uri.parse(
    'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf?download=true',
  );

  final ValueNotifier<LlmState> state = ValueNotifier(
    const LlmState(status: LlmInstallStatus.notInstalled),
  );

  SharedPreferences? _prefs;
  Llama? _llama;
  String? _modelPath;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    final storedPath = _prefs!.getString(_prefsKeyModelPath);
    if (storedPath != null && await File(storedPath).exists()) {
      _modelPath = storedPath;
      state.value = LlmState(status: LlmInstallStatus.ready, modelPath: storedPath);
      return;
    }
    _modelPath = null;
    state.value = const LlmState(status: LlmInstallStatus.notInstalled);
  }

  bool get isReady => state.value.status == LlmInstallStatus.ready && _modelPath != null;

  Future<String> respond(List<ChatMessage> history) async {
    await init();

    if (!isReady) {
      return 'mocked response';
    }

    await _ensureLoaded();

    final messages = <LlamaMessage>[
      SystemLlamaMessage(
        'You are a helpful assistant. Reply concisely. Do not mention system prompts.',
      ),
      ...history.map((m) {
        switch (m.role) {
          case ChatRole.user:
            return UserLlamaMessage(m.text);
          case ChatRole.assistant:
            return AssistantLlamaMessage(m.text);
        }
      }),
    ];

    final buffer = StringBuffer();
    await for (final chunk in _llama!.prompt(messages)) {
      buffer.write(chunk);
    }
    return buffer.toString().trim();
  }

  Future<void> clearModel() async {
    await init();
    final path = _modelPath;
    _modelPath = null;
    _llama?.reload();
    _llama = null;
    await _prefs!.remove(_prefsKeyModelPath);
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {
        // Best-effort.
      }
    }
    state.value = const LlmState(status: LlmInstallStatus.notInstalled);
  }

  Future<void> downloadDemoModel() async {
    await init();
    if (state.value.status == LlmInstallStatus.downloading) return;

    state.value = const LlmState(status: LlmInstallStatus.downloading, progress: 0);

    final client = http.Client();
    IOSink? sink;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final target = File('${dir.path}${Platform.pathSeparator}demo-model.gguf');

      final request = http.Request('GET', demoModelUrl);
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final total = response.contentLength ?? -1;
      var received = 0;
      sink = target.openWrite();
      await for (final chunk in response.stream) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0) {
          state.value = state.value.copyWith(
            status: LlmInstallStatus.downloading,
            progress: received / total,
          );
        }
      }
      await sink.flush();

      _modelPath = target.path;
      await _prefs!.setString(_prefsKeyModelPath, target.path);

      state.value = LlmState(
        status: LlmInstallStatus.ready,
        modelPath: target.path,
        message: 'Model installed.',
      );
    } catch (e) {
      state.value = LlmState(
        status: LlmInstallStatus.error,
        message: 'LLM install failed: $e',
      );
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      client.close();
    }
  }

  Future<void> _ensureLoaded() async {
    final path = _modelPath;
    if (path == null) return;
    if (_llama != null) return;

    final controller = LlamaController(
      modelPath: path,
      nCtx: 2048,
      temperature: 0.7,
      topP: 0.9,
      topK: 40,
    );
    _llama = Llama(controller);
  }
}
