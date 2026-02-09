import 'message.dart';

abstract class ChatResponder {
  Future<String> respond(List<ChatMessage> history);
}

class MockResponder implements ChatResponder {
  const MockResponder();

  @override
  Future<String> respond(List<ChatMessage> history) async {
    return 'mocked response';
  }
}

