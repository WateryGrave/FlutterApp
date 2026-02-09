import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../llm/local_llm_service.dart';
import '../tts/kokoro_tts_service.dart';
import 'message.dart';

enum _MenuAction { installDemoModel, clearModel }

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <ChatMessage>[];
  final _composerController = TextEditingController();
  final _scrollController = ScrollController();
  final _llm = LocalLlmService.instance;
  final _tts = KokoroTtsService.instance;
  final _speech = SpeechToText();

  var _isResponding = false;
  var _isListening = false;
  var _speechReady = false;

  @override
  void dispose() {
    final stopFuture = _speech.stop();
    unawaited(stopFuture.catchError((_) {}));
    _composerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}';

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<bool> _ensureSpeechReady() async {
    if (_speechReady) return true;

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission is required for speech-to-text.')),
      );
      return false;
    }

    final ok = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'notListening' || status == 'done') {
          setState(() => _isListening = false);
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Speech error: ${error.errorMsg}')),
        );
      },
    );

    if (!mounted) return false;
    setState(() => _speechReady = ok);
    return ok;
  }

  Future<void> _toggleListening() async {
    if (_isResponding) return;

    if (_isListening) {
      await _speech.stop();
      if (!mounted) return;
      setState(() => _isListening = false);
      return;
    }

    final ready = await _ensureSpeechReady();
    if (!ready) return;

    setState(() => _isListening = true);
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _composerController.text = result.recognizedWords;
          _composerController.selection = TextSelection.collapsed(offset: _composerController.text.length);
        });
      },
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.confirmation,
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  Future<void> _sendCurrentText() async {
    final text = _composerController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        ChatMessage(
          id: _newId(),
          role: ChatRole.user,
          text: text,
          createdAt: DateTime.now(),
        ),
      );
      _composerController.clear();
      _isResponding = true;
    });
    _scrollToBottomSoon();

    try {
      final responseText = await _llm.respond(List.unmodifiable(_messages));
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            id: _newId(),
            role: ChatRole.assistant,
            text: responseText,
            createdAt: DateTime.now(),
          ),
        );
      });
      _scrollToBottomSoon();
    } finally {
      if (mounted) {
        setState(() => _isResponding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mocked Messenger'),
        actions: [
          ValueListenableBuilder(
            valueListenable: _llm.state,
            builder: (context, state, _) {
              final icon = state.status == LlmInstallStatus.downloading
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.downloading),
                        SizedBox.square(
                          dimension: 28,
                          child: CircularProgressIndicator(
                            value: state.progress,
                            strokeWidth: 2,
                          ),
                        ),
                      ],
                    )
                  : const Icon(Icons.more_vert);

              return PopupMenuButton<_MenuAction>(
                tooltip: 'Options',
                icon: icon,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _MenuAction.installDemoModel,
                    child: Text('Install demo LLM'),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.clearModel,
                    child: Text('Clear LLM model'),
                  ),
                ],
                onSelected: (action) async {
                  switch (action) {
                    case _MenuAction.installDemoModel:
                      await _llm.downloadDemoModel();
                      if (!context.mounted) return;
                      final msg = _llm.state.value.message;
                      if (msg != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      }
                      break;
                    case _MenuAction.clearModel:
                      await _llm.clearModel();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cleared LLM model (mock responses enabled).')),
                      );
                      break;
                  }
                },
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _messages.isEmpty
                  ? const _EmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        final isUser = msg.role == ChatRole.user;
                        return _ChatBubble(
                          message: msg,
                          alignEnd: isUser,
                          bubbleColor: isUser ? colorScheme.primaryContainer : colorScheme.surfaceContainerHighest,
                          textColor: isUser ? colorScheme.onPrimaryContainer : colorScheme.onSurface,
                          onSpeak: isUser
                              ? null
                              : () async {
                                  try {
                                    await _tts.speak(msg.text);
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('TTS error: $e')),
                                    );
                                  }
                                },
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _toggleListening,
                    icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                    color: _isListening ? colorScheme.primary : null,
                    tooltip: _isListening ? 'Stop listening' : 'Speech-to-text',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _composerController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendCurrentText(),
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      enabled: !_isResponding,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isResponding ? null : _sendCurrentText,
                    icon: _isResponding
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text('Send a message to start', style: textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.alignEnd,
    required this.bubbleColor,
    required this.textColor,
    this.onSpeak,
  });

  final ChatMessage message;
  final bool alignEnd;
  final Color bubbleColor;
  final Color textColor;
  final Future<void> Function()? onSpeak;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Text(message.text, style: TextStyle(color: textColor)),
              ),
            ),
          ),
          if (!alignEnd && onSpeak != null) ...[
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => onSpeak!.call(),
              tooltip: 'Speak',
              icon: const Icon(Icons.volume_up),
            ),
          ],
        ],
      ),
    );
  }
}
