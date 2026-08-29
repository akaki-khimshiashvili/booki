// lib/features/ai_chat/presentation/widgets/chat_history_drawer.dart
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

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

/// The end drawer BookiAI's chat screen opens for past conversations.
/// Header + a full-width glass "New chat" CTA (matching the rest of the
/// app's redesigned buttons) sit above a staggered-in list of rows, each
/// swipeable to reveal a delete affordance — the same gesture iOS Mail/
/// Messages use for exactly this list shape (apple-design §2/§10: direct
/// manipulation over a bolted-on kebab menu).
class ChatHistoryDrawer extends StatelessWidget {
  final List<ChatHistoryItem> history;
  final String? activeChatId;
  final ValueChanged<String> onSelectChat;
  final VoidCallback onNewChat;
  final ValueChanged<String> onDeleteChat;

  const ChatHistoryDrawer({
    super.key,
    required this.history,
    required this.onSelectChat,
    required this.onNewChat,
    required this.onDeleteChat,
    this.activeChatId,
  });

  Future<void> _confirmDelete(
    BuildContext context,
    ChatHistoryItem item,
  ) async {
    final l10n = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteChatConfirmTitle),
        content: Text(l10n.deleteChatConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      HapticsService.tap();
      onDeleteChat(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Drawer(
      width: 320,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  Text(
                    l10n.chatHistoryTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  PressFeedback(
                    child: IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonLabel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: GlassButton(
                height: 46,
                onPressed: () {
                  HapticsService.tap();
                  Navigator.of(context).pop();
                  onNewChat();
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text(l10n.newChat),
                  ],
                ),
              ),
            ),
            Expanded(
              child: history.isEmpty
                  ? _EmptyHistory(l10n: l10n)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      itemCount: history.length,
                      itemBuilder: (context, index) {
                        final item = history[index];
                        final isActive = item.id == activeChatId;

                        return _HistoryRow(
                          key: ValueKey(item.id),
                          index: index,
                          item: item,
                          isActive: isActive,
                          onTap: () {
                            HapticsService.tap();
                            Navigator.of(context).pop();
                            onSelectChat(item.id);
                          },
                          onDelete: () => _confirmDelete(context, item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  final AppLocalizations l10n;

  const _EmptyHistory({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.forum_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.noChatsYet,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.noChatsYetHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A single chat row. Materializes in with a short, staggered delay per
/// index on first build — a critically damped spring, same as every other
/// entrance in this app, so it never overshoots the list's bounds (design
/// system's "Stagger List" pattern) — then wraps a swipe-to-reveal delete
/// affordance around the normal tap-to-select row.
class _HistoryRow extends StatefulWidget {
  final int index;
  final ChatHistoryItem item;
  final bool isActive;
  final VoidCallback onTap;
  final Future<void> Function() onDelete;

  const _HistoryRow({
    super.key,
    required this.index,
    required this.item,
    required this.isActive,
    required this.onTap,
    required this.onDelete,
  });

  @override
  State<_HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<_HistoryRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterController =
      AnimationController.unbounded(vsync: this, value: 0);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _enterController.value = 1;
      return;
    }
    // Stagger by index, capped so a long history doesn't visibly trickle
    // in for seconds — each row still settles well under the 250–350ms
    // the design system calls for once its own animation starts.
    final delay = Duration(milliseconds: (widget.index * 35).clamp(0, 280));
    Future.delayed(delay, () {
      if (!mounted) return;
      _enterController.animateWith(SpringSimulation(appleSpring(), 0, 1, 0));
    });
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final item = widget.item;

    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        final t = _enterController.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Dismissible(
          key: ValueKey('swipe-${item.id}'),
          direction: DismissDirection.endToStart,
          // Swiping far enough surfaces the exact same confirmation a tap
          // on the row would need anyway for a destructive, irreversible
          // action (apple-design §16 — agency needs forgiveness, not a
          // silent swipe-to-delete) — the row then rubber-bands back into
          // place regardless of the answer. Its real removal happens the
          // same way it always has, once `onDeleteChat` resolves and the
          // parent's history no longer contains it — never by Dismissible
          // tearing itself out of a tree the backing data hasn't caught
          // up with yet.
          confirmDismiss: (_) async {
            await widget.onDelete();
            return false;
          },
          background: const _DeleteBackground(),
          child: PressFeedback(
            scale: 0.98,
            child: Material(
              color: widget.isActive
                  ? colorScheme.primary.withValues(alpha: isDark ? 0.20 : 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: widget.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      _LeadingIcon(active: widget.isActive),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatRelativeTime(context, item.updatedAt),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  final bool active;

  const _LeadingIcon({required this.active});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active
            ? colorScheme.primary.withValues(alpha: 0.16)
            : colorScheme.surfaceContainerHigh,
      ),
      child: Icon(
        Icons.chat_bubble_rounded,
        size: 16,
        color: active ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  static const _closedRed = Color(0xFFE85D5D);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: _closedRed.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.delete_outline_rounded, color: _closedRed),
    );
  }
}

String _formatRelativeTime(BuildContext context, DateTime dateTime) {
  final l10n = AppLocalizations.of(context)!;
  final diff = DateTime.now().difference(dateTime);

  if (diff.inMinutes < 1) return l10n.chatTimeJustNow;
  if (diff.inHours < 1) return l10n.chatTimeMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.chatTimeHoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.chatTimeDaysAgo(diff.inDays);
  return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
}
