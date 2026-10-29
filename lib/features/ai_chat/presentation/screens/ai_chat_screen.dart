// lib/features/ai_chat/presentation/screens/ai_chat_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/chat_provider.dart';
import '../widgets/ai_rating_prompt.dart';
import '../widgets/booking_request_placeholder_card.dart';
import '../widgets/chat_formatted_text.dart';
import '../widgets/chat_help_sheet.dart';
import '../widgets/chat_history_drawer.dart';
import '../widgets/chat_message_segments.dart';
import '../widgets/chat_booking_form_sheet.dart';
import '../widgets/chat_copy.dart';
import '../widgets/chat_venue_card.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../widgets/chef_bot_avatar.dart';
import '../widgets/seat_map_link_card.dart';
import '../widgets/suggested_seat_card.dart';
import '../widgets/typing_indicator.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/chat_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../venues/presentation/widgets/randomizer_dialog.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final List<RecommendedVenue> venues;
  // The live, ephemeral seat suggestion — only ever populated for a reply
  // that just came back from a `sendMessage` call this session, never
  // reconstructed from history (see SuggestedSeatInfo).
  final SuggestedSeatInfo? suggestedSeat;
  // True if this message showed a booking suggestion at all, whether or
  // not `suggestedSeat` itself is still around to show. A message
  // restored from history that had one shows [BookingRequestPlaceholderCard]
  // instead of the (necessarily absent) live card.
  final bool hadSuggestedSeat;
  // The venue's live seat map, when the AI couldn't put a table on a card
  // (see SeatMapLink) — like suggestedSeat, only on a live reply.
  final SeatMapLink? seatMap;
  // False for messages restored in bulk when opening a past conversation —
  // those should just appear, not materialize one-by-one like a wall of
  // notifications. True (the default) for a genuinely new message: the
  // diner's own send, the AI's live reply, or the opening greeting.
  final bool animateIn;
  final ChefBotState chefState;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.venues = const [],
    this.suggestedSeat,
    bool? hadSuggestedSeat,
    this.seatMap,
    this.animateIn = true,
    this.chefState = ChefBotState.completed,
  }) : hadSuggestedSeat = hadSuggestedSeat ?? suggestedSeat != null;
}

class AiChatScreen extends ConsumerStatefulWidget {
  final String? initialMessage;

  /// Caps how many venues BookiAI hands back for [initialMessage] only
  /// (the randomizer passes 1 — a random pick should read as one
  /// confident answer, not a padded-out list). Later messages the diner
  /// types themselves are unaffected.
  final int? initialMessageMaxResults;

  /// A booking form filled in outside the chat (a venue's "Book a table"),
  /// sent as this conversation's first message so Booki AI goes straight
  /// to finding a matching table. Takes precedence over [initialMessage].
  final ({String venueTitle, ChatBookingFormResult form})? initialBooking;

  const AiChatScreen({
    super.key,
    this.initialMessage,
    this.initialMessageMaxResults,
    this.initialBooking,
  });

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  // Drives the composer's focus ring and the send button's enabled state —
  // both need to react the instant focus/text changes, not just on send
  // (apple-design §1 — respond on the input itself, not just its result).
  final FocusNode _inputFocusNode = FocusNode();

  String? _conversationId;
  ChatBookingDraft? _bookingDraft;
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  bool _greetingAdded = false;
  bool _initialMessageSent = false;
  bool _hasText = false;

  // "How is Booki AI doing?" — asked once a conversation reaches
  // [_ratingAfterMessages] diner messages, at most once per conversation and
  // at most once per [_ratingCooldown] overall (answered or dismissed), so
  // it never nags. Shown above the composer; after a vote the same spot
  // says thanks, then collapses on its own.
  static const _ratingAfterMessages = 3;
  static const _ratingCooldown = Duration(hours: 24);
  static const _ratingPromptedAtKey = 'ai_rating_prompted_at';
  bool _ratingVisible = false;
  bool _ratingThanked = false;
  final Set<String> _ratingSettledConversations = {};
  Timer? _ratingThanksTimer;

  // An opened past conversation: its saved copy, then the fresh one.
  // Cancelled as soon as the diner sends, starts a new chat or opens
  // another one, so a late refresh can never overwrite what's on screen.
  StreamSubscription<Object?>? _historySubscription;

  int get _userMessageCount => _messages.where((m) => m.isUser).length;

  // Today's Booki AI allowance ("3/10"), from the server: fetched on open,
  // then updated from every reply. The server enforces it either way; this
  // only drives the counter and locks the composer once it's used up.
  // Booking-form messages don't count and stay available.
  ChatQuota? _quota;
  // Fires at midnight Tbilisi so the counter clears while the chat is open.
  Timer? _quotaResetTimer;

  bool get _quotaExhausted => _quota?.isExhaustedAt(DateTime.now()) ?? false;

  Future<void> _loadQuota() async {
    try {
      final quota = await ref.read(chatRepositoryProvider).fetchQuota();
      if (mounted && quota != null) _setQuota(quota);
    } catch (e) {
      debugPrint('ai chat quota load failed: $e');
    }
  }

  void _setQuota(ChatQuota quota) {
    setState(() => _quota = quota);
    _quotaResetTimer?.cancel();
    final untilReset = quota.resetsAt.difference(DateTime.now());
    if (untilReset.isNegative) return;
    _quotaResetTimer = Timer(untilReset + const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {}); // usedAt() now reads 0.
      _loadQuota();
    });
  }

  void _addQuotaReachedMessage() {
    final limit = _quota?.limit ?? 10;
    _messages.add(
      ChatMessage(
        text: AppLocalizations.of(context)!.aiChatQuotaReached(limit),
        isUser: false,
      ),
    );
  }

  // Last seen keyboard height, so [didChangeMetrics] can tell the keyboard
  // opening (growing) from it closing.
  double _keyboardInset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inputFocusNode.addListener(() => setState(() {}));
    _controller.addListener(_handleTextChanged);
    _loadQuota();
  }

  // Back from the background (possibly on a new day): re-read the count.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadQuota();
  }

  void _handleTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  /// The Scaffold shrinks the conversation as the keyboard slides up, but
  /// the list keeps its scroll offset — so the newest messages would end up
  /// hidden behind the keyboard. While the keyboard is growing, keep the
  /// list pinned to its end every frame, so the latest message rides up
  /// with the keyboard and stays visible right above the composer.
  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    final inset = view.viewInsets.bottom / view.devicePixelRatio;
    final opening = inset > _keyboardInset;
    _keyboardInset = inset;
    if (!opening) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _historySubscription?.cancel();
    _ratingThanksTimer?.cancel();
    _quotaResetTimer?.cancel();
    _controller.removeListener(_handleTextChanged);
    _controller.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureGreeting() {
    if (_greetingAdded) return;
    final l10n = AppLocalizations.of(context)!;
    _messages.add(
      ChatMessage(
        text: l10n.aiGreeting,
        isUser: false,
        chefState: ChefBotState.welcome,
      ),
    );
    _greetingAdded = true;
  }

  void _maybeSendInitialMessage() {
    if (_initialMessageSent) return;
    final booking = widget.initialBooking;
    if (booking != null) {
      _initialMessageSent = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _sendBookingRequest(booking.venueTitle, booking.form),
      );
      return;
    }
    if (widget.initialMessage == null) return;
    _initialMessageSent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.text = widget.initialMessage!;
      _sendMessage(maxResults: widget.initialMessageMaxResults);
    });
  }

  /// Leaves nothing behind once a message is out: the composer loses focus
  /// (no focus ring, no caret), any copy/paste menu closes, and the
  /// platform keyboard is told to hide outright — some Android keyboards
  /// otherwise linger for a moment after the field detaches.
  void _dismissKeyboard() {
    _inputFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    ContextMenuController.removeAny();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  Future<void> _sendMessage({
    int? maxResults,
    String? textOverride,
    Map<String, dynamic>? bookingRequest,
  }) async {
    final text = (textOverride ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;

    // Out of messages for today (the randomizer, a tip or a message passed
    // in from another screen can still get here): say so instead of sending.
    // Booking-form messages don't count, so they always go through.
    if (bookingRequest == null && _quotaExhausted) {
      _dismissKeyboard();
      setState(_addQuotaReachedMessage);
      _scrollToBottom();
      return;
    }

    // Put the keyboard away on every send, so the reply (and its venue
    // cards) get the whole screen — on iPhone there's no other way to
    // collapse it once the message is out. Done before the composer is
    // cleared, so the clear isn't pushed to a still-attached keyboard.
    _dismissKeyboard();
    _historySubscription?.cancel();
    final sentMessage = ChatMessage(text: text, isUser: true);
    setState(() {
      _messages.add(sentMessage);
      _sending = true;
    });
    // A booking-form message never touches what's in the composer.
    if (textOverride == null) _controller.clear();
    _scrollToBottom();

    try {
      final repo = ref.read(chatRepositoryProvider);
      final locale = ref.read(localeControllerProvider) ?? const Locale('en');

      final result = await repo.sendMessage(
        message: text,
        conversationId: _conversationId,
        languageCode: locale.languageCode,
        maxResults: maxResults,
        bookingRequest: bookingRequest,
      );

      if (!mounted) return;
      setState(() {
        _conversationId = result.conversationId;
        if (result.bookingDraft case final draft? when !draft.isEmpty) {
          _bookingDraft = _bookingDraft?.merge(draft) ?? draft;
        }
        _messages.add(
          ChatMessage(
            text: result.reply,
            isUser: false,
            venues: result.venues,
            suggestedSeat: result.suggestedSeat,
            seatMap: result.seatMap,
          ),
        );
        _sending = false;
      });
      if (result.quota case final quota?) _setQuota(quota);
      final userId = ref.read(currentUserIdProvider);
      if (userId != null) {
        await repo.conversationChanged(userId, result.conversationId);
      }
      ref.invalidate(conversationsProvider);
      _scrollToBottom();
      _maybeAskForRating();
    } on ChatQuotaExceeded catch (e) {
      // The server turned it away, so it was never saved: take the
      // diner's bubble back off the screen and explain instead.
      if (!mounted) return;
      if (e.quota case final quota?) {
        _setQuota(quota);
      } else {
        _loadQuota();
      }
      setState(() {
        _messages.remove(sentMessage);
        _sending = false;
        _addQuotaReachedMessage();
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            text: AppLocalizations.of(context)!.aiChatErrorMessage,
            isUser: false,
          ),
        );
        _sending = false;
      });
      _scrollToBottom();
    }
  }

  Future<void> _maybeAskForRating() async {
    final conversationId = _conversationId;
    if (conversationId == null ||
        _ratingVisible ||
        _userMessageCount < _ratingAfterMessages ||
        _ratingSettledConversations.contains(conversationId)) {
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_ratingPromptedAtKey);
      if (lastMs != null &&
          DateTime.now().difference(
                DateTime.fromMillisecondsSinceEpoch(lastMs),
              ) <
              _ratingCooldown) {
        return;
      }
      // A conversation reopened from history may already have a rating.
      final repo = ref.read(chatRepositoryProvider);
      if (await repo.hasRatedConversation(conversationId)) {
        _ratingSettledConversations.add(conversationId);
        return;
      }
    } catch (_) {
      return; // Never worth an error for an optional question.
    }

    // Still on the same conversation, and nothing changed meanwhile.
    if (!mounted || _conversationId != conversationId || _ratingVisible) {
      return;
    }
    setState(() {
      _ratingThanked = false;
      _ratingVisible = true;
    });
  }

  /// Marks the current conversation as asked, and starts the global
  /// cooldown — whether the diner voted or dismissed.
  void _settleRating() {
    final conversationId = _conversationId;
    if (conversationId != null) {
      _ratingSettledConversations.add(conversationId);
    }
    SharedPreferences.getInstance().then(
      (prefs) => prefs.setInt(
        _ratingPromptedAtKey,
        DateTime.now().millisecondsSinceEpoch,
      ),
      onError: (_) => false,
    );
  }

  void _rateConversation(AiRating rating) {
    final conversationId = _conversationId;
    if (conversationId == null || _ratingThanked) return;
    setState(() => _ratingThanked = true);
    _settleRating();
    ref
        .read(chatRepositoryProvider)
        .rateConversation(
          conversationId: conversationId,
          rating: rating.value,
          userMessageCount: _userMessageCount,
        )
        .catchError((Object e) => debugPrint('ai rating failed: $e'));
    _ratingThanksTimer?.cancel();
    _ratingThanksTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _ratingVisible = false);
    });
  }

  void _dismissRating() {
    _settleRating();
    setState(() => _ratingVisible = false);
  }

  /// Hides the prompt instantly-but-animated when leaving a conversation,
  /// without counting it as asked.
  void _resetRatingPrompt() {
    _ratingThanksTimer?.cancel();
    _ratingVisible = false;
  }

  /// Book on a suggested venue card: instead of jumping to the seat map,
  /// the diner fills in a short form and Booki AI finds the table from
  /// exactly those answers (sent as a normal message, so the chat shows
  /// what was asked). The form can also open the live seat map.
  Future<void> _openBookingForm(String venueId, String venueTitle) async {
    _dismissKeyboard();
    final outcome = await showChatBookingForm(
      context,
      venueTitle: venueTitle,
      seats: ref.read(chatRepositoryProvider).fetchVenueSeatShapes(venueId),
      initialPartySize: _bookingDraft?.partySize,
      initialTime: _bookingDraft?.time,
      initialSeatPreference: _bookingDraft?.seatPreference,
    );
    if (outcome == null || !mounted) return;

    switch (outcome) {
      case ChatBookingFormOpenLiveSeats():
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                BookingScreen(venueId: venueId, venueTitle: venueTitle),
          ),
        );
      case ChatBookingFormSubmitted(:final form):
        await _sendBookingRequest(venueTitle, form);
    }
  }

  Future<void> _sendBookingRequest(
    String venueTitle,
    ChatBookingFormResult form,
  ) {
    return _sendMessage(
      textOverride: chatBookingMessage(
        AppLocalizations.of(context)!,
        venueTitle,
        form,
      ),
      bookingRequest: chatBookingRequest(venueTitle, form),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Mirrors [_openRandomizer]'s contract exactly: the tips sheet only
  /// ever hands back a prompt when the diner tapped one of its worked
  /// examples (closing it any other way resolves null), so that example
  /// lands in this same conversation as a real, sent message instead of
  /// staying inert instructional text.
  Future<void> _openChatHelp() async {
    final prompt = await showChatHelpSheet(context);
    if (prompt == null || !mounted) return;
    _controller.text = prompt;
    await _sendMessage();
  }

  Future<void> _copyConversation() async {
    final l10n = AppLocalizations.of(context)!;
    final transcript = buildChatTranscript(
      _messages.map(
        (message) => CopyableChatMessage(
          isUser: message.isUser,
          text: message.text,
          venueTitles: message.venues.map((venue) => venue.title).toList(),
        ),
      ),
      userLabel: l10n.chatSpeakerYou,
      assistantLabel: 'Booki AI',
    );
    if (transcript.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: transcript));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.chatCopied)));
  }

  /// The randomizer popup only composes a request — BookiAI does the
  /// actual picking (venue and, for Venue mode, what to eat there), using
  /// its normal recommendation pipeline. So rolling the dice here just
  /// stages that request into the input and sends it exactly like a
  /// diner-typed message, landing in this same conversation.
  Future<void> _openRandomizer() async {
    final prompt = await showRandomizer(context);
    if (prompt == null || !mounted) return;
    _controller.text = prompt;
    // A random pick should read as one confident answer, not a padded-out
    // recommendation list.
    await _sendMessage(maxResults: 1);
  }

  void _startNewChat() {
    final l10n = AppLocalizations.of(context)!;
    _historySubscription?.cancel();
    setState(() {
      _resetRatingPrompt();
      _conversationId = null;
      _bookingDraft = null;
      _messages.clear();
      _messages.add(
        ChatMessage(
          text: l10n.aiGreeting,
          isUser: false,
          chefState: ChefBotState.welcome,
        ),
      );
    });
  }

  /// Opens a past conversation. It's saved on the device, so the saved
  /// copy shows instantly (and offline); the fresh copy from the server
  /// then replaces it if anything changed.
  Future<void> _selectHistoryChat(String chatId) async {
    _historySubscription?.cancel();
    setState(() {
      _resetRatingPrompt();
      _conversationId = chatId;
      _bookingDraft = null;
      _messages.clear();
    });

    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final repo = ref.read(chatRepositoryProvider);
    final locale = ref.read(localeControllerProvider) ?? const Locale('en');
    var firstLoad = true;

    _historySubscription = repo
        .watchConversation(
          userId: userId,
          conversationId: chatId,
          languageCode: locale.languageCode,
        )
        .listen(
          (conversation) {
            if (!mounted || _conversationId != chatId) return;
            final venuesById = {for (final v in conversation.venues) v.id: v};
            setState(() {
              _messages
                ..clear()
                ..addAll(
                  conversation.messages.map(
                    (m) => ChatMessage(
                      text: m.content,
                      isUser: m.isUser,
                      venues: m.recommendedVenueIds
                          .map((id) => venuesById[id])
                          .whereType<RecommendedVenue>()
                          .toList(),
                      hadSuggestedSeat: m.hadSuggestedSeat,
                      animateIn: false,
                    ),
                  ),
                );
            });
            if (firstLoad) {
              firstLoad = false;
              _scrollToBottom();
            }
          },
          onError: (Object e) {
            // Only reached with nothing saved to fall back on.
            if (!mounted || _conversationId != chatId) return;
            setState(() {
              _messages.add(
                ChatMessage(
                  text: AppLocalizations.of(
                    context,
                  )!.aiChatLoadConversationFailed,
                  isUser: false,
                ),
              );
            });
          },
        );
  }

  Future<void> _deleteChat(String chatId) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final repo = ref.read(chatRepositoryProvider);
      await repo.deleteConversation(chatId);
      final userId = ref.read(currentUserIdProvider);
      if (userId != null) {
        await repo.forgetConversation(userId, chatId);
        await repo.forgetConversations(userId);
      }

      if (_conversationId == chatId) {
        _startNewChat();
      }

      ref.invalidate(conversationsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.chatDeleted)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.chatDeleteFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureGreeting();
    _maybeSendInitialMessage();

    final conversationsAsync = ref.watch(conversationsProvider);
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final quota = _quota;
    final quotaExhausted = _quotaExhausted;

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: conversationsAsync.when(
        data: (conversations) => ChatHistoryDrawer(
          history: conversations
              .map(
                (c) => ChatHistoryItem(
                  id: c.id,
                  title: c.title,
                  updatedAt: c.updatedAt,
                ),
              )
              .toList(),
          activeChatId: _conversationId,
          onSelectChat: _selectHistoryChat,
          onNewChat: _startNewChat,
          onDeleteChat: _deleteChat,
        ),
        loading: () => const Drawer(
          width: 300,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, _) => Drawer(
          width: 300,
          child: Center(child: Text(l10n.chatsLoadFailed)),
        ),
      ),
      appBar: AppBar(
        title: const Text('Booki AI'),
        actions: [
          PressFeedback(
            child: IconButton(
              icon: const Icon(Icons.copy_all_outlined),
              tooltip: l10n.copyConversationTooltip,
              onPressed: _messages.isEmpty ? null : _copyConversation,
            ),
          ),
          PressFeedback(
            child: IconButton(
              icon: const Icon(Icons.question_mark),
              tooltip: l10n.randomizerTooltip,
              onPressed: _openRandomizer,
            ),
          ),
          PressFeedback(
            child: IconButton(
              icon: const Icon(Icons.tips_and_updates_outlined),
              tooltip: l10n.chatHelpTitle,
              onPressed: _openChatHelp,
            ),
          ),
          PressFeedback(
            child: IconButton(
              icon: const Icon(Icons.menu_open),
              tooltip: l10n.previousChatsTooltip,
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
          ),
        ],
      ),
      body: ChatBookingScope(
        onBook: _openBookingForm,
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                // Scrolling the conversation also puts the keyboard away.
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final message = _messages[index];
                  // Keyed by the message's own identity, not its list
                  // position — so switching conversations (a full clear +
                  // bulk re-add) never lets a bubble's entrance-animation
                  // state leak onto different content that lands at the
                  // same index.
                  return _ChatBubble(key: ValueKey(message), message: message);
                },
              ),
            ),
            if (_sending)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ChefThinkingIndicator(),
              ),
            AiRatingPrompt(
              visible: _ratingVisible,
              thanked: _ratingThanked,
              onRate: _rateConversation,
              onDismiss: _dismissRating,
            ),
            if (quota != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    l10n.aiChatQuotaCounter(
                      quota.usedAt(DateTime.now()),
                      quota.limit,
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: quotaExhausted
                          ? colorScheme.error
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            // AiChatScreen is always pushed as its own standalone route now
            // (BookiAI isn't a bottom-nav tab anymore) — there's no floating
            // nav bar behind it to clear, so a plain SafeArea is what
            // actually pins this to the real bottom of the screen. The old
            // AppBottomNav.reservedHeight() padding here was a leftover from
            // when this screen used to live inside AppShell's tab stack —
            // it added a large empty gap below the composer with no nav bar
            // in it, which is why the input looked like it was floating.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(24),
                        // A quiet accent ring the instant the field is
                        // focused — the composer's own "respond on
                        // touch-down" cue, animated rather than popping (see
                        // GlassSurface.borderAnimationDuration).
                        borderColor: _inputFocusNode.hasFocus
                            ? colorScheme.primary.withValues(
                                alpha: isDark ? 0.6 : 0.5,
                              )
                            : null,
                        borderWidth: _inputFocusNode.hasFocus ? 1.5 : 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 120),
                          child: SingleChildScrollView(
                            reverse: true,
                            child: TextField(
                              controller: _controller,
                              focusNode: _inputFocusNode,
                              enabled: !quotaExhausted,
                              // Same cap as the ai-chat function's
                              // MAX_MESSAGE_CHARS.
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(2000),
                              ],
                              // Tapping anywhere outside the composer (the
                              // conversation, a card) closes the keyboard.
                              onTapOutside: (_) => _inputFocusNode.unfocus(),
                              minLines: 1,
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              style: TextStyle(color: colorScheme.onSurface),
                              decoration: InputDecoration(
                                hintText: quotaExhausted
                                    ? l10n.aiChatQuotaReachedHint
                                    : l10n.aiInputHint,
                                hintStyle: TextStyle(
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.8),
                                ),
                                filled: false,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Sending is a high-frequency action in this screen
                    // (tens of times per conversation) — the animate skill's
                    // frequency gate puts that at "near-imperceptible only,"
                    // so this stays a plain instant press dip, not a
                    // flourish like the Randomizer's one-shot dice roll.
                    // Disabled (dimmed, not hidden — apple-design §16,
                    // nothing should jump) until there's actually something
                    // to send.
                    GlassIconButton(
                      onPressed: (_sending || !_hasText || quotaExhausted)
                          ? null
                          : _sendMessage,
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wraps a bubble in a materialize entrance — scale + fade together off a
/// critically damped spring, growing from the bubble's own corner (bottom-
/// right for the diner's messages, bottom-left for BookiAI's), rather than
/// snapping into the list already fully formed (apple-design §12 —
/// materialize, don't just fade). Skipped for bulk-loaded history
/// ([ChatMessage.animateIn]) and under reduced motion.
class _ChatBubble extends StatefulWidget {
  final ChatMessage message;

  const _ChatBubble({super.key, required this.message});

  @override
  State<_ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<_ChatBubble>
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
    if (!widget.message.animateIn || reduceMotion) {
      _enterController.value = 1;
    } else {
      _enterController.animateWith(
        SpringSimulation(appleSpring(response: 0.4), 0, 1, 0),
      );
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.isUser;
    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        final t = _enterController.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: 0.94 + 0.06 * t,
            alignment: isUser ? Alignment.bottomRight : Alignment.bottomLeft,
            child: child,
          ),
        );
      },
      child: _ChatBubbleContent(message: widget.message),
    );
  }
}

class _ChatBubbleContent extends StatelessWidget {
  final ChatMessage message;

  const _ChatBubbleContent({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final hasVenues = !isUser && message.venues.isNotEmpty;
    final screenWidth = MediaQuery.of(context).size.width;

    // Each recommended restaurant's own paragraph sits directly above its
    // own full-bubble-width card — a description, then that restaurant's
    // widget, then the next restaurant's description, then its widget —
    // rather than one block of text with a detached row of cards below
    // it. No ranking is implied by this order (see ai-chat's system
    // prompt); it's simply the order the diner reads them in.
    final segments = isUser
        ? const <ChatMessageSegment>[]
        : buildChatMessageSegments(message.text, message.venues);

    final messageContent = Column(
      crossAxisAlignment: isUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(
              // The assistant bubble now doubles as each venue card's own
              // frame when it has any — widened so a full-width card
              // actually reads as a real card, not a cropped sliver.
              maxWidth: screenWidth * (hasVenues ? 0.92 : 0.78),
            ),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: isUser
                  ? theme.colorScheme.primary
                  : theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isUser ? 16 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 16),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: isUser
                  ? [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Text(
                          message.text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ]
                  : [
                      for (var i = 0; i < segments.length; i++)
                        if (segments[i].text != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              14,
                              i == 0 ? 10 : 12,
                              14,
                              8,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (segments[i].title != null) ...[
                                  Text(
                                    segments[i].title!,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                ],
                                ChatFormattedText(
                                  text: segments[i].text!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              14,
                              0,
                              14,
                              i == segments.length - 1 ? 12 : 4,
                            ),
                            child: ChatVenueCard(venue: segments[i].venue!),
                          ),
                    ],
            ),
          ),
        ),
        if (!isUser && message.suggestedSeat != null)
          Align(
            alignment: Alignment.centerLeft,
            child: SuggestedSeatCard(info: message.suggestedSeat!),
          )
        else if (!isUser && message.hadSuggestedSeat)
          const Align(
            alignment: Alignment.centerLeft,
            child: BookingRequestPlaceholderCard(),
          )
        else if (!isUser && message.seatMap != null)
          Align(
            alignment: Alignment.centerLeft,
            child: SeatMapLinkCard(link: message.seatMap!),
          ),
      ],
    );

    if (isUser) return SelectionArea(child: messageContent);

    final avatarSize = screenWidth < 360 ? 40.0 : 48.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChefBotAvatar(state: message.chefState, size: avatarSize),
        const SizedBox(width: 8),
        Flexible(child: SelectionArea(child: messageContent)),
      ],
    );
  }
}
