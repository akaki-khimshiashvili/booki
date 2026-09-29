// lib/features/ai_chat/presentation/providers/chat_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_repository.dart';
import '../../data/chat_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

final conversationsProvider =
    FutureProvider.autoDispose<List<ChatConversationSummary>>((ref) async {
      ref.watch(currentUserIdProvider);
      final repo = ref.watch(chatRepositoryProvider);
      return repo.fetchConversations();
    });

final messagesProvider = FutureProvider.autoDispose
    .family<List<StoredChatMessage>, String>((ref, conversationId) async {
      final repo = ref.watch(chatRepositoryProvider);
      return repo.fetchMessages(conversationId);
    });
