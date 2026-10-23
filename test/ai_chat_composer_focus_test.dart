// test/ai_chat_composer_focus_test.dart
//
// Sending a message from the AI chat composer must put the keyboard away
// and leave the input unfocused — both right after the tap and once
// BookiAI's reply lands.
import 'dart:async';

import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/data/chat_repository.dart';
import 'package:booki/features/ai_chat/presentation/providers/chat_provider.dart';
import 'package:booki/features/ai_chat/presentation/screens/ai_chat_screen.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Reply = ({
  String conversationId,
  String reply,
  List<RecommendedVenue> venues,
  SuggestedSeatInfo? suggestedSeat,
  SeatMapLink? seatMap,
  ChatBookingDraft? bookingDraft,
  ChatQuota? quota,
});

class _FakeChatRepository implements ChatRepository {
  final reply = Completer<_Reply>();

  @override
  Future<List<ChatConversationSummary>> fetchConversations() async => [];

  @override
  Future<ChatQuota?> fetchQuota() async => null;

  @override
  Future<_Reply> sendMessage({
    required String message,
    String? conversationId,
    required String languageCode,
    int? maxResults,
    Map<String, dynamic>? bookingRequest,
  }) => reply.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('sending closes the keyboard and unfocuses the input', (
    tester,
  ) async {
    final repo = _FakeChatRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          conversationsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          supportedLocales: supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const AiChatScreen(),
        ),
      ),
    );
    await tester.pump();

    final field = find.byType(TextField);
    await tester.tap(field);
    await tester.enterText(field, 'Somewhere cozy for dinner');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();

    EditableTextState editable() =>
        tester.state<EditableTextState>(find.byType(EditableText));
    expect(editable().widget.focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    // The reply arriving must not bring focus (or the keyboard) back.
    repo.reply.complete((
      conversationId: 'c1',
      reply: 'Try somewhere warm.',
      venues: const <RecommendedVenue>[],
      suggestedSeat: null,
      seatMap: null,
      bookingDraft: null,
      quota: null,
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(editable().widget.focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Somewhere cozy for dinner'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
