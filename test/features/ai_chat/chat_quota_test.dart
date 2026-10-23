// test/features/ai_chat/chat_quota_test.dart
//
// The daily Booki AI allowance: the chat shows "used/limit", locks the
// composer once it's used up, and a day that has ended reads as reset.
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/data/chat_repository.dart';
import 'package:booki/features/ai_chat/presentation/providers/chat_provider.dart';
import 'package:booki/features/ai_chat/presentation/screens/ai_chat_screen.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _QuotaRepository implements ChatRepository {
  _QuotaRepository(this.quota);
  final ChatQuota quota;

  @override
  Future<ChatQuota?> fetchQuota() async => quota;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpChat(WidgetTester tester, ChatQuota quota) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(_QuotaRepository(quota)),
        conversationsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const AiChatScreen(),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  final tomorrow = DateTime.now().add(const Duration(hours: 5));

  testWidgets('shows how many of today\'s messages are used', (tester) async {
    await _pumpChat(
      tester,
      ChatQuota(used: 3, limit: 10, resetsAt: tomorrow),
    );

    expect(find.text('3/10 messages today'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isTrue);
  });

  testWidgets('locks the composer once the limit is reached', (tester) async {
    await _pumpChat(
      tester,
      ChatQuota(used: 10, limit: 10, resetsAt: tomorrow),
    );

    expect(find.text('10/10 messages today'), findsOneWidget);
    expect(find.text('Daily limit reached'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isFalse);
  });

  test('a day that has ended counts as reset', () {
    final now = DateTime.now();
    final quota = ChatQuota(
      used: 10,
      limit: 10,
      resetsAt: now.subtract(const Duration(minutes: 1)),
    );
    expect(quota.usedAt(now), 0);
    expect(quota.isExhaustedAt(now), isFalse);
  });

  test('parses both the reply shape and the RPC row shape', () {
    final fromReply = ChatQuota.fromJson({
      'used': 4,
      'limit': 10,
      'resetsAt': '2026-10-23T20:00:00+00:00',
    });
    final fromRpc = ChatQuota.fromJson({
      'used': 4,
      'daily_limit': 10,
      'resets_at': '2026-10-23T20:00:00+00:00',
    });
    expect(fromReply.limit, 10);
    expect(fromRpc.limit, 10);
    expect(fromRpc.resetsAt, fromReply.resetsAt);
  });
}
