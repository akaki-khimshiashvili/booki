// lib/features/ai_chat/presentation/widgets/chat_history_drawer.dart
import 'package:flutter/material.dart';

class ChatHistoryItem {
  final String id;
  final String title;
  final DateTime updatedAt;

  ChatHistoryItem({
    required this.id,
    required this.title,
    required this.updatedAt,
  });
}

class ChatHistoryDrawer extends StatelessWidget {
  final List<ChatHistoryItem> history;
  final String? activeChatId;
  final ValueChanged<String> onSelectChat;
  final VoidCallback onNewChat;

  const ChatHistoryDrawer({
    super.key,
    required this.history,
    required this.onSelectChat,
    required this.onNewChat,
    this.activeChatId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Drawer(
      width: 300,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Chats',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onNewChat();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New chat'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            Expanded(
              child: history.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No previous chats yet',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: history.length,
                      itemBuilder: (context, index) {
                        final item = history[index];
                        final isActive = item.id == activeChatId;

                        return ListTile(
                          selected: isActive,
                          selectedTileColor: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.4),
                          leading: Icon(
                            Icons.chat_bubble_outline,
                            size: 20,
                            color: isActive
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                          subtitle: Text(
                            _formatRelativeTime(item.updatedAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            onSelectChat(item.id);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }
}
