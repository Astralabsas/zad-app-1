import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';

void main() {
  test('a turn the server refused for want of a model reads as busy', () {
    // What SupabaseAgentRemote throws for the server's
    // `{ok: false, error: "model_unavailable"}` done frame.
    final error = StateError('agent_turn refused: model_unavailable');

    expect(chatFailureReply(error), chatFailureReply(StateError('429')));
  });
}
