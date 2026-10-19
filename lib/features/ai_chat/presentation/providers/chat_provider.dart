// lib/features/ai_chat/presentation/providers/chat_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_repository.dart';
import '../../data/chat_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

// Saved on the device per user: the history drawer opens with the last
// known list instantly, then refreshes.
final conversationsProvider =
    StreamProvider.autoDispose<List<ChatConversationSummary>>((ref) {
      final userId = ref.watch(currentUserIdProvider);
      final repo = ref.watch(chatRepositoryProvider);
      if (userId == null) return Stream.value(const []);
      return repo.watchConversations(userId);
    });

final messagesProvider = FutureProvider.autoDispose
    .family<List<StoredChatMessage>, String>((ref, conversationId) async {
      final repo = ref.watch(chatRepositoryProvider);
      return repo.fetchMessages(conversationId);
    });
