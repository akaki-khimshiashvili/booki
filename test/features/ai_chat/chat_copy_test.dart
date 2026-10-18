import 'package:booki/features/ai_chat/presentation/widgets/chat_copy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'copies the user-visible venue headings instead of transport markers',
    () {
      final transcript = buildChatTranscript(
        const [
          CopyableChatMessage(isUser: true, text: 'Find pizza in Vake.'),
          CopyableChatMessage(
            isUser: false,
            text: 'First description.\n§NEXTVENUE§\nSecond description.',
            venueTitles: ['Little Roma', 'Piano'],
          ),
        ],
        userLabel: 'You',
        assistantLabel: 'Booki AI',
      );

      expect(transcript, contains('You:\nFind pizza in Vake.'));
      expect(transcript, contains('Little Roma\nFirst description.'));
      expect(transcript, contains('Piano\nSecond description.'));
      expect(transcript, isNot(contains('NEXTVENUE')));
    },
  );

  test('keeps a closing follow-up after all venue descriptions', () {
    final visible = visibleChatMessageText(
      'One. §NEXTVENUE§ Two. §NEXTVENUE§ Which do you prefer?',
      const ['A', 'B'],
    );
    expect(visible, 'A\nOne.\n\nB\nTwo.\n\nWhich do you prefer?');
  });
}
