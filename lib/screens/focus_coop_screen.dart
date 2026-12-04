import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/hatchi_models.dart';
import '../theme/app_theme.dart';
import '../widgets/buddy_artwork.dart';
import '../widgets/dotted_background.dart';

class _RoomMember {
  final String id;
  final String name;
  final String species;
  final int stage;
  final bool isPetAlive;
  final bool isOnline;
  final bool isFocusing;
  final bool isDistracted;
  final String bio;

  const _RoomMember({
    required this.id,
    required this.name,
    required this.species,
    required this.stage,
    required this.isPetAlive,
    required this.isOnline,
    required this.isFocusing,
    required this.isDistracted,
    this.bio = '',
  });

  factory _RoomMember.fromMap(Map<String, dynamic> map) {
    final level = (map['level'] as int?) ?? (map['pet_level'] as int?) ?? 1;
    final rawStage = (map['pet_stage'] as int?) ?? (map['stage'] as int?) ?? 0;
    final computedStage = GameBalance.stageForLevel(level);
    final effectiveStage = rawStage > computedStage ? rawStage : computedStage;

    return _RoomMember(
      id: (map['id'] ?? '').toString(),
      name: (map['username'] ?? 'Adventurer').toString(),
      species: GameBalance.normalizeSpecies(
        (map['pet_species'] ?? 'capybud').toString(),
      ),
      stage: effectiveStage,
      isPetAlive: (map['is_pet_alive'] as bool?) ?? true,
      isOnline: (map['is_online'] as bool?) ?? false,
      isFocusing: (map['is_focusing'] as bool?) ?? false,
      isDistracted: (map['is_distracted'] as bool?) ?? false,
      bio: (map['bio'] ?? '').toString().trim(),
    );
  }
}

class _CoopReaction {
  final String label;
  final String emoji;
  final String phrase;
  final String soundFile;

  const _CoopReaction({
    required this.label,
    required this.emoji,
    required this.phrase,
    required this.soundFile,
  });
}

class _RoomChatMessage {
  final String senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;

  const _RoomChatMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
  });
}

class FocusCoopScreen extends StatefulWidget {
  final String username;
  final String bio;
  final PetModel pet;
  final bool isPetAlive;
  final bool hasUnlockedPetChoice;
  final VoidCallback onAdoptPet;
  final QuestModel? linkedHardQuest;
  final void Function(
    int xpEarned,
    int coinsEarned,
    QuestModel? completedHardQuest,
  )
  onPomodoroCompleted;

  const FocusCoopScreen({
    super.key,
    this.username = 'Adventurer',
    this.bio = '',
    required this.pet,
    required this.isPetAlive,
    required this.hasUnlockedPetChoice,
    required this.onAdoptPet,
    this.linkedHardQuest,
    required this.onPomodoroCompleted,
  });

  static void resetSessionState() {
    _FocusCoopScreenState._resetSessionState();
  }

  @override
  State<FocusCoopScreen> createState() => _FocusCoopScreenState();
}

class _FocusCoopScreenState extends State<FocusCoopScreen>
    with WidgetsBindingObserver {
  static DateTime? _lockedFocusDeadline;
  static int _lockedFocusModeIndex = 0;
  static bool _pendingLockedFocusReward = false;

  static DateTime? _sessionTimerDeadline;
  static int _sessionTimerModeIndex = 0;
  static bool _sessionTimerRunning = false;
  static int _sessionFocusMins = 25;
  static int _sessionBreakMins = 5;
  static bool _pendingSessionReward = false;

  static bool _sessionInRoom = false;
  static int _sessionRoomIndex = 0;
  static String? _sessionUserId;

  static void _resetSessionState() {
    _sessionInRoom = false;
    _sessionRoomIndex = 0;
    _sessionUserId = null;
    _lockedFocusDeadline = null;
    _lockedFocusModeIndex = 0;
    _pendingLockedFocusReward = false;
    _sessionTimerDeadline = null;
    _sessionTimerModeIndex = 0;
    _sessionTimerRunning = false;
    _pendingSessionReward = false;
  }

  final SupabaseClient _supabase = Supabase.instance.client;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioPlayer _endTimerAudioPlayer = AudioPlayer();

  final List<String> _rooms = ['Sunny Meadow', 'Cozy Café', 'Quiet Library'];
  final List<String> _roomCodes = ['HQ-08', 'HQ-12', 'HQ-19'];
  int _roomIndex = 0;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? HatchiColors.darkSurfaceCard : Colors.white;
  Color get _subtleSurfaceBg =>
      _isDark ? HatchiColors.darkSurface : const Color(0xFFEFF3EE);
  Color get _sageBg =>
      _isDark ? HatchiColors.darkSageCard : HatchiColors.sageCard;
  Color get _accentGreen => _isDark
      ? const Color.fromARGB(255, 144, 218, 163)
      : HatchiColors.primaryGreen;
  Color get _timerColor => _isDark
      ? const Color.fromARGB(255, 211, 255, 218)
      : HatchiColors.primaryGreen;
  Color get _primaryText =>
      _isDark ? HatchiColors.darkText : HatchiColors.textDark;
  Color get _secondaryText =>
      _isDark ? HatchiColors.darkTextMuted : HatchiColors.textMuted;
  Color get _borderCol =>
      _isDark ? HatchiColors.darkBorder : HatchiColors.borderSubtle;
  Color get _dangerText => _isDark
      ? const Color.fromARGB(255, 250, 131, 116)
      : const Color.fromARGB(255, 192, 62, 47);

  int get _effectivePetStage {
    final byLevel = GameBalance.stageForLevel(widget.pet.level);
    return widget.pet.stage > byLevel ? widget.pet.stage : byLevel;
  }

  static const List<_CoopReaction> _reactions = [
    _CoopReaction(
      label: 'Coffee',
      emoji: '☕',
      phrase: 'sent a coffee ☕',
      soundFile: 'coffee.mp3',
    ),
    _CoopReaction(
      label: 'Sparkle',
      emoji: '✨',
      phrase: 'sent a sparkle ✨',
      soundFile: 'sparkle.mp3',
    ),
    _CoopReaction(
      label: 'Wave',
      emoji: '👋',
      phrase: 'sent a wave 👋',
      soundFile: 'wave.mp3',
    ),
    _CoopReaction(
      label: 'Heart',
      emoji: '❤️',
      phrase: 'sent a heart ❤️',
      soundFile: 'bubble.mp3',
    ),
    _CoopReaction(
      label: 'High Five',
      emoji: '🙌',
      phrase: 'sent a high five 🙌',
      soundFile: 'wave.mp3',
    ),
    _CoopReaction(
      label: 'Star',
      emoji: '⭐',
      phrase: 'sent a star ⭐',
      soundFile: 'sparkle.mp3',
    ),
    _CoopReaction(
      label: 'Bubble',
      emoji: '🫧',
      phrase: 'sent a bubble 🫧',
      soundFile: 'bubble.mp3',
    ),
    _CoopReaction(
      label: 'Pizza',
      emoji: '🍕',
      phrase: 'sent a pizza 🍕',
      soundFile: 'pizza.mp3',
    ),
  ];

  // false = Chat Room (may chat & reactions)
  // true  = Focus Room (distraction-free, screen-locked kapag running, may private local sensor)
  bool _isFocusRoomMode = false;
  late bool _isInRoom;
  bool _privateSensorEnabled = true;
  bool _isUserActivelyFocused = true;
  int _awaySeconds = 0;

  int _modeIndex = 0;
  int _focusMinutes = 25;
  int _breakMinutes = 5;
  int _completedCycles = 1;
  static const int _targetCycles = 4;

  late int _remainingSeconds;
  bool _isRunning = false;
  bool _shouldSuggestBreak = false;
  bool _endTimerSoundPlayed = false;
  bool _isEndTimerSoundPlaying = false;
  Timer? _timer;
  int _reactionCooldownSeconds = 0;
  Timer? _reactionCooldownTimer;

  final TextEditingController _chatCtrl = TextEditingController();
  List<_RoomChatMessage> _roomMessages = [];
  String? _latestReactionBanner;
  List<_RoomMember> _roomMembers = [];
  int _scenePageIndex = 0;
  static const int _scenePageSize = 4;
  RealtimeChannel? _membersChannel;
  RealtimeChannel? _messagesChannel;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<void>? _endTimerCompletionSubscription;
  OverlayEntry? _notificationEntry;
  Timer? _notificationTimer;
  String? _presenceUserId;
  bool _hasMarkedOffline = false;

  String get _currentRoomName => _rooms[_roomIndex];

  bool get _isPresenceDistracted =>
      _isRunning &&
      _modeIndex != 1 &&
      _privateSensorEnabled &&
      !_isUserActivelyFocused;

  String get _currentActorName {
    if (widget.username.trim().isNotEmpty) {
      return widget.username.trim();
    }
    final emailName = _supabase.auth.currentUser?.email?.split('@').first;
    if (emailName != null && emailName.trim().isNotEmpty) {
      return emailName.trim();
    }
    return 'You';
  }

  Future<void> _playSound(String fileName) async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(AssetSource('sounds/$fileName'));
    } catch (_) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> _playEndTimerSound() async {
    _isEndTimerSoundPlaying = true;
    try {
      await _endTimerAudioPlayer.setVolume(0.1);
      if (!_isEndTimerSoundPlaying) return;
      await _endTimerAudioPlayer.play(AssetSource('sounds/end_timer.mp3'));
    } catch (_) {
      _isEndTimerSoundPlaying = false;
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> _stopEndTimerSound() async {
    await _endTimerAudioPlayer.stop();
    if (mounted) {
      setState(() => _isEndTimerSoundPlaying = false);
    }
  }

  Widget _buildStopEndTimerSoundButton() {
    if (!_isEndTimerSoundPlaying) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: _stopEndTimerSound,
      icon: const Icon(Icons.volume_off_rounded, size: 18),
      label: const Text('Stop sound'),
    );
  }

  void _showCuteNotification(String message, {String emoji = '🌿'}) {
    _showTopNotification(
      Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: _primaryText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTopNotification(Widget content) {
    _notificationTimer?.cancel();
    _notificationEntry?.remove();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _notificationEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 8,
        left: 16,
        right: 16,
        child: SafeArea(
          child: Material(
            color: _sageBg,
            elevation: 4,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _borderCol),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
    overlay.insert(_notificationEntry!);
    _notificationTimer = Timer(const Duration(seconds: 3), () {
      _notificationEntry?.remove();
      _notificationEntry = null;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _endTimerCompletionSubscription = _endTimerAudioPlayer.onPlayerComplete
        .listen((_) {
          if (mounted) {
            setState(() => _isEndTimerSoundPlaying = false);
          } else {
            _isEndTimerSoundPlaying = false;
          }
        });
    final currentUser = _supabase.auth.currentUser;
    _presenceUserId = currentUser?.id;
    final canResumeRoomSession =
        currentUser != null &&
        currentUser.id == _presenceUserId &&
        currentUser.id == _sessionUserId &&
        _sessionInRoom;
    if (!canResumeRoomSession) {
      _resetSessionState();
    }
    _roomIndex = canResumeRoomSession
        ? _sessionRoomIndex.clamp(0, _rooms.length - 1).toInt()
        : 0;
    _isInRoom = canResumeRoomSession;
    _focusMinutes = _sessionFocusMins;
    _breakMinutes = _sessionBreakMins;
    _modeIndex = _sessionTimerModeIndex;
    _remainingSeconds = _activeDurationSeconds;
    final lockedDeadline = _lockedFocusDeadline;
    if (lockedDeadline != null) {
      _isFocusRoomMode = true;
      _modeIndex = _lockedFocusModeIndex;
      final secondsLeft = lockedDeadline.difference(DateTime.now()).inSeconds;
      if (secondsLeft > 0) {
        _isRunning = true;
        _remainingSeconds = secondsLeft;
        _startTimerTicker();
      } else {
        _lockedFocusDeadline = null;
        _pendingLockedFocusReward = _lockedFocusModeIndex != 1;
        _shouldSuggestBreak = _lockedFocusModeIndex != 1;
        _sessionTimerRunning = false;
        _sessionTimerDeadline = null;
        unawaited(_playEndTimerSound());
        if (_shouldSuggestBreak) {
          _modeIndex = 1;
          _sessionTimerModeIndex = 1;
          _remainingSeconds = _breakMinutes * 60;
        } else {
          _remainingSeconds = _activeDurationSeconds;
        }
      }
    } else if (_sessionTimerRunning && _sessionTimerDeadline != null) {
      _isFocusRoomMode = false;
      _modeIndex = _sessionTimerModeIndex;
      final secondsLeft = _sessionTimerDeadline!
          .difference(DateTime.now())
          .inSeconds;
      if (secondsLeft > 0) {
        _isRunning = true;
        _remainingSeconds = secondsLeft;
        _startTimerTicker();
      } else {
        _sessionTimerRunning = false;
        _sessionTimerDeadline = null;
        unawaited(_playEndTimerSound());
        if (_sessionTimerModeIndex != 1) {
          _pendingSessionReward = true;
          _completedCycles = (_completedCycles % _targetCycles) + 1;
          _modeIndex = 1;
          _sessionTimerModeIndex = 1;
          _remainingSeconds = _breakMinutes * 60;
          _shouldSuggestBreak = true;
        } else {
          _modeIndex = 0;
          _sessionTimerModeIndex = 0;
          _remainingSeconds = _focusMinutes * 60;
        }
      }
    }
    _authSubscription = _supabase.auth.onAuthStateChange.listen((data) {
      final currentUser = _supabase.auth.currentUser;
      if (data.event == AuthChangeEvent.signedOut ||
          currentUser == null ||
          currentUser.id != _presenceUserId) {
        unawaited(_returnToGatewayAfterAuthChange(currentUser?.id));
      }
    });
    if (canResumeRoomSession && _isInRoom) {
      unawaited(_resumeRoomSession());
    }
    if (_pendingLockedFocusReward || _pendingSessionReward) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_pendingLockedFocusReward || _pendingSessionReward) {
          final shouldSuggestBreak = _shouldSuggestBreak;
          _shouldSuggestBreak = false;
          _pendingLockedFocusReward = false;
          _pendingSessionReward = false;
          _grantSessionReward();
          if (shouldSuggestBreak) unawaited(_showBreakSuggestion());
        }
      });
    }
  }

  Future _resumeRoomSession() async {
    _hasMarkedOffline = false;
    await _upsertPresence();
    await _loadRoomMembers();
    await _loadRoomMessages();
    _subscribeToRoom();
  }

  Future _returnToGatewayAfterAuthChange(String? nextUserId) async {
    _hasMarkedOffline = false;
    final markOffline = _leaveRoomAndGoOffline();
    _timer?.cancel();
    _resetSessionState();
    _shouldSuggestBreak = false;
    unawaited(_membersChannel?.unsubscribe());
    unawaited(_messagesChannel?.unsubscribe());
    if (mounted) {
      setState(() {
        _isInRoom = false;
        _isRunning = false;
        _isFocusRoomMode = false;
        _roomIndex = 0;
        _modeIndex = 0;
        _remainingSeconds = _focusMinutes * 60;
        _roomMembers = [];
        _scenePageIndex = 0;
        _roomMessages = [];
        _latestReactionBanner = null;
      });
    }
    await markOffline;
    _presenceUserId = nextUserId;
    _hasMarkedOffline = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final isReturning = state == AppLifecycleState.resumed;
    final wasDistracted = _isPresenceDistracted;
    setState(() {
      _isUserActivelyFocused = isReturning;
    });
    if (!isReturning &&
        state != AppLifecycleState.detached &&
        _isInRoom &&
        wasDistracted != _isPresenceDistracted) {
      unawaited(_upsertPresence());
    }
    if (isReturning && _isInRoom) {
      _hasMarkedOffline = false;
      unawaited(_upsertPresence());
      if (_isRunning) {
        final activeDeadline = _isFocusRoomMode
            ? _lockedFocusDeadline
            : _sessionTimerDeadline;
        if (activeDeadline != null) {
          final left = activeDeadline.difference(DateTime.now()).inSeconds;
          if (left <= 0) {
            _tickTimer();
          } else {
            setState(() => _remainingSeconds = left);
          }
        }
      }
    } else if (state == AppLifecycleState.detached) {
      unawaited(_leaveRoomAndGoOffline());
    }
  }

  @override
  void didUpdateWidget(covariant FocusCoopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentUser = _supabase.auth.currentUser;
    if (currentUser?.id != _presenceUserId) {
      unawaited(_returnToGatewayAfterAuthChange(currentUser?.id));
      return;
    }
    if (_isInRoom &&
        (oldWidget.pet.species != widget.pet.species ||
            oldWidget.pet.stage != widget.pet.stage ||
            oldWidget.pet.level != widget.pet.level ||
            oldWidget.pet.name != widget.pet.name ||
            oldWidget.username != widget.username ||
            oldWidget.bio != widget.bio ||
            oldWidget.isPetAlive != widget.isPetAlive ||
            oldWidget.hasUnlockedPetChoice != widget.hasUnlockedPetChoice)) {
      unawaited(_upsertPresence());
    }
  }

  Future _syncPresenceAndSubscribe() async {
    _hasMarkedOffline = false;
    await _upsertPresence(notifyOnFailure: true);
    await _loadRoomMembers();
    await _loadRoomMessages();
    _subscribeToRoom();
    await _recordRoomEvent(_currentRoomName, 'joined the room');
  }

  Future _recordRoomEvent(String roomName, String event) async {
    try {
      await _supabase.from('room_messages').insert({
        'room_name': roomName,
        'sender_id': _presenceUserId ?? _supabase.auth.currentUser?.id,
        'sender_name': _currentActorName,
        'message': event,
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to record room event: $error\n$stackTrace');
    }
  }

  Future _upsertPresence({bool notifyOnFailure = false}) async {
    final user = _supabase.auth.currentUser;
    debugPrint(
      'Presence upsert start: _isInRoom=$_isInRoom, '
      'currentUser=${user == null ? 'null' : 'id=${user.id}'}',
    );
    if (!_isInRoom) return;
    if (user == null) return;
    _presenceUserId = user.id;
    final isDistracted = _isPresenceDistracted;
    final isFocusing = _isRunning && _modeIndex != 1 && _isUserActivelyFocused;
    final payload = <String, dynamic>{
      'id': user.id,
      'username': _currentActorName,
      'bio': widget.bio,
      'current_room': _currentRoomName,
      'is_online': true,
      'is_focusing': isFocusing,
      'is_distracted': isDistracted,
      'pet_species': widget.pet.species,
      'pet_stage': _effectivePetStage,
      'is_pet_alive': widget.isPetAlive,
      'has_unlocked_pet_choice': widget.hasUnlockedPetChoice,
    };
    debugPrint('Upserting profiles payload: $payload');
    try {
      await _supabase.from('profiles').upsert(payload);
    } catch (error, stackTrace) {
      debugPrint('Failed to upsert profile presence: $error\n$stackTrace');
      if (notifyOnFailure && mounted) {
        _showCuteNotification(
          'Could not update your room presence.',
          emoji: '⚠️',
        );
      }
    }
  }

  Future _leaveRoomAndGoOffline() async {
    if (_hasMarkedOffline) return;
    _hasMarkedOffline = true;
    final userId = _presenceUserId ?? _supabase.auth.currentUser?.id;
    if (userId != null) {
      try {
        await _supabase
            .from('profiles')
            .update({
              'is_online': false,
              'is_focusing': false,
              'is_distracted': false,
            })
            .eq('id', userId);
      } catch (error, stackTrace) {
        debugPrint('Failed to mark profile offline: $error\n$stackTrace');
      }
    }
  }

  Future _exitPublicRoom() async {
    if (!_isInRoom || _isRunning) return;
    _sessionInRoom = false;
    await _recordRoomEvent(_currentRoomName, 'left the room');
    await _leaveRoomAndGoOffline();
    unawaited(_membersChannel?.unsubscribe());
    unawaited(_messagesChannel?.unsubscribe());
    if (mounted) {
      setState(() {
        _isInRoom = false;
        _roomMembers = [];
        _scenePageIndex = 0;
      });
    }
  }

  Future _enterPublicRoom({int? roomIndex}) async {
    if (_isRunning) return;
    setState(() {
      if (roomIndex != null && roomIndex >= 0 && roomIndex < _rooms.length) {
        _roomIndex = roomIndex;
      }
      _sessionRoomIndex = _roomIndex;
      _roomMessages = [];
      _latestReactionBanner = null;
      _scenePageIndex = 0;
      _isInRoom = true;
      _sessionInRoom = true;
      _sessionUserId = _supabase.auth.currentUser?.id;
    });
    await _syncPresenceAndSubscribe();
  }

  Future _loadRoomMembers() async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select()
          .eq('current_room', _currentRoomName)
          .eq('is_online', true);
      if (!mounted) return;
      final list = (rows as List)
          .map((e) => _RoomMember.fromMap(Map<String, dynamic>.from(e as Map)))
          .where((m) => m.isOnline && m.id.isNotEmpty)
          .toList();
      final activeUserId = _presenceUserId ?? _supabase.auth.currentUser?.id;
      final participantCount =
          1 +
          list
              .where(
                (member) => activeUserId == null || member.id != activeUserId,
              )
              .length;
      setState(() {
        _roomMembers = list;
        _clampScenePageIndex(participantCount);
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load room members: $error\n$stackTrace');
    }
  }

  Future _loadRoomMessages() async {
    try {
      final rows = await _supabase
          .from('room_messages')
          .select()
          .eq('room_name', _currentRoomName)
          .order('created_at', ascending: false)
          .limit(10);
      if (!mounted) return;
      final msgs = (rows as List)
          .map((e) => _chatMessageFromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      setState(() => _roomMessages = msgs);
    } catch (_) {}
  }

  _RoomChatMessage _chatMessageFromMap(Map<String, dynamic> map) {
    return _RoomChatMessage(
      senderId: (map['sender_id'] ?? '').toString(),
      senderName: (map['sender_name'] ?? 'Friend').toString(),
      text: (map['message'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((map['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Color _chatNameColor(_RoomChatMessage message) {
    if (DateTime.now().difference(message.createdAt) >
        const Duration(minutes: 30)) {
      return _primaryText;
    }
    final palette = _isDark
        ? const [
            Color(0xFF7CC0FF),
            Color(0xFFD6A4FF),
            Color(0xFFFFA870),
            Color(0xFF72E0BE),
            Color(0xFFFF8EB0),
          ]
        : const [
            Color(0xFF2878C7),
            Color(0xFF8A4FB2),
            Color(0xFFDB6B32),
            Color(0xFF27856A),
            Color(0xFFD04F75),
          ];
    final key = '${message.senderId}:$_currentRoomName'.codeUnits.fold(
      0,
      (value, character) => (value * 31 + character) & 0x7fffffff,
    );
    return palette[key % palette.length];
  }

  Widget _chatMessageText(_RoomChatMessage message, {TextStyle? style}) {
    final lowerText = message.text.toLowerCase().trim();
    final isRoomEvent =
        lowerText == 'joined the room' || lowerText == 'left the room';
    final isReaction = lowerText.startsWith('sent a ');
    return RichText(
      softWrap: true,
      text: TextSpan(
        style: style ?? TextStyle(fontSize: 12.5, color: _primaryText),
        children: [
          TextSpan(
            text: isReaction || isRoomEvent
                ? '${message.senderName} '
                : '${message.senderName}: ',
            style: TextStyle(
              color: isRoomEvent ? _secondaryText : _chatNameColor(message),
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(
            text: message.text,
            style: isRoomEvent
                ? TextStyle(color: _secondaryText)
                : TextStyle(color: style?.color ?? _primaryText),
          ),
        ],
      ),
    );
  }

  void _showIncomingChatNotification(_RoomChatMessage message) {
    if (_isFocusRoomMode || !_isInRoom) return;
    _showTopNotification(
      _chatMessageText(
        message,
        style: TextStyle(color: _primaryText, fontWeight: FontWeight.w700),
      ),
    );
  }

  void _subscribeToRoom() {
    unawaited(_membersChannel?.unsubscribe());
    unawaited(_messagesChannel?.unsubscribe());
    _membersChannel = _supabase
        .channel('public:profiles:$_currentRoomName')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) => unawaited(_loadRoomMembers()),
        )
        .subscribe();
    _messagesChannel = _supabase
        .channel('public:room_messages:$_currentRoomName')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'room_messages',
          callback: (payload) {
            final record = payload.newRecord;
            if (record['room_name']?.toString() != _currentRoomName) return;
            final message = _chatMessageFromMap(record);
            if (!mounted) return;
            final lowerText = message.text.toLowerCase();
            final isFromOtherUser =
                message.senderId !=
                (_presenceUserId ?? _supabase.auth.currentUser?.id);
            setState(() {
              if (_roomMessages.isEmpty ||
                  _roomMessages.first.senderId != message.senderId ||
                  _roomMessages.first.text != message.text) {
                _roomMessages.insert(0, message);
              }
              if (lowerText.startsWith('sent a ')) {
                _latestReactionBanner = '${message.senderName} ${message.text}';
              }
            });
            if (isFromOtherUser && !_isFocusRoomMode && _isInRoom) {
              if (lowerText.contains('coffee')) {
                _playSound('coffee.mp3');
              } else if (lowerText.contains('sparkle')) {
                _playSound('sparkle.mp3');
              } else if (lowerText.contains('wave')) {
                _playSound('wave.mp3');
              }
              _showIncomingChatNotification(message);
            }
          },
        )
        .subscribe();
  }

  Future _switchRoom(int roomIndex) async {
    if (_isRunning || roomIndex == _roomIndex) return;
    if (!_isInRoom) {
      await _enterPublicRoom(roomIndex: roomIndex);
      return;
    }
    await _recordRoomEvent(_currentRoomName, 'left the room');
    setState(() {
      _roomIndex = roomIndex;
      _sessionRoomIndex = roomIndex;
      _roomMessages = [];
      _latestReactionBanner = null;
      _scenePageIndex = 0;
    });
    await _syncPresenceAndSubscribe();
  }

  Future _showInviteDialog() async {
    final codeController = TextEditingController();
    final result = await showDialog(
      context: context,
      builder: (dialogContext) {
        String? errorText;
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final dialogBg = isDark
            ? HatchiColors.darkSurfaceCard
            : HatchiColors.surfaceCard;
        final mutedCol = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;
        final fieldFill = isDark ? HatchiColors.darkSurface : Colors.white;
        final borderCol = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;
        final greenCol = isDark
            ? HatchiColors.darkPrimaryGreen
            : HatchiColors.primaryGreen;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: dialogBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: const Text('Join a friends room'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter a room code to study together, or share your code below.',
                  style: TextStyle(color: mutedCol, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    final index = _roomCodes.indexWhere(
                      (code) =>
                          code.toUpperCase() ==
                          codeController.text.trim().toUpperCase(),
                    );
                    if (index >= 0) {
                      Navigator.pop(dialogContext, index);
                    } else {
                      setDialogState(
                        () => errorText = 'That room code was not found.',
                      );
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Room code',
                    hintText: 'e.g. HQ-08',
                    prefixIcon: Icon(Icons.tag_rounded, color: greenCol),
                    errorText: errorText,
                    filled: true,
                    fillColor: fieldFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: borderCol),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: borderCol),
                    ),
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _roomCodes[_roomIndex]),
                  );
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, -1);
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: const Text('Copy my code'),
              ),
              ElevatedButton(
                onPressed: () {
                  final index = _roomCodes.indexWhere(
                    (code) =>
                        code.toUpperCase() ==
                        codeController.text.trim().toUpperCase(),
                  );
                  if (index < 0) {
                    setDialogState(
                      () => errorText = 'That room code was not found.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, index);
                },
                child: const Text('Join room'),
              ),
            ],
          ),
        );
      },
    );
    codeController.dispose();
    if (!mounted || result == null) return;
    if (result == -1) {
      _showCuteNotification(
        'Invite code ${_roomCodes[_roomIndex]} copied!',
        emoji: '✨',
      );
    } else if (!_isInRoom) {
      await _enterPublicRoom(roomIndex: result);
    } else {
      await _switchRoom(result);
    }
  }

  Future _sendReaction(_CoopReaction reaction) async {
    if (_reactionCooldownSeconds > 0) {
      _showCuteNotification(
        'Please wait $_reactionCooldownSeconds seconds before sending another reaction.',
        emoji: '⏳',
      );
      return;
    }
    _playSound(reaction.soundFile);
    final actor = _currentActorName;
    final line = '$actor ${reaction.phrase}';
    setState(() {
      _reactionCooldownSeconds = 30;
      _latestReactionBanner = line;
      _roomMessages.insert(
        0,
        _RoomChatMessage(
          senderId: _presenceUserId ?? _supabase.auth.currentUser?.id ?? '',
          senderName: actor,
          text: reaction.phrase,
          createdAt: DateTime.now(),
        ),
      );
    });
    _reactionCooldownTimer?.cancel();
    _reactionCooldownTimer = Timer.periodic(const Duration(seconds: 1), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _reactionCooldownSeconds--;
        if (_reactionCooldownSeconds <= 0) {
          _reactionCooldownSeconds = 0;
          timer.cancel();
        }
      });
    });
    try {
      await _supabase.from('room_messages').insert({
        'room_name': _currentRoomName,
        'sender_id': _presenceUserId ?? _supabase.auth.currentUser?.id,
        'sender_name': actor,
        'message': reaction.phrase,
      });
    } catch (_) {}
    if (!mounted) return;
    _showCuteNotification(line, emoji: reaction.emoji);
  }

  int get _activeDurationSeconds {
    if (_modeIndex == 1) return _breakMinutes * 60;
    return _focusMinutes * 60;
  }

  void _selectMode(int index) {
    if (_isRunning) return;
    setState(() {
      _modeIndex = index;
      _sessionTimerModeIndex = index;
      _remainingSeconds = _activeDurationSeconds;
    });
  }

  Future _editTimerSettings() async {
    if (_isRunning) return;
    final focusCtrl = TextEditingController(text: '$_focusMinutes');
    final breakCtrl = TextEditingController(text: '$_breakMinutes');
    final saved = await showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark
              ? HatchiColors.darkSurfaceCard
              : HatchiColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Edit Timer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: focusCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Focus minutes',
                  filled: true,
                  fillColor: isDark ? HatchiColors.darkSurface : Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: breakCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Break minutes',
                  filled: true,
                  fillColor: isDark ? HatchiColors.darkSurface : Colors.white,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (saved == true && mounted) {
      final newFocus =
          int.tryParse(focusCtrl.text.trim())?.clamp(1, 120) ?? _focusMinutes;
      final newBreak =
          int.tryParse(breakCtrl.text.trim())?.clamp(1, 60) ?? _breakMinutes;
      setState(() {
        _focusMinutes = newFocus;
        _breakMinutes = newBreak;
        _sessionFocusMins = newFocus;
        _sessionBreakMins = newBreak;
        _remainingSeconds = _activeDurationSeconds;
      });
    }
  }

  void _toggleTimer() {
    if (_isRunning) {
      showDialog(
        context: context,
        builder: (ctx) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDark
                ? HatchiColors.darkSurfaceCard
                : HatchiColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: const Text('Cancel Focus Session?'),
            content: const Text(
              'Stopping a Pomodoro early resets the timer and awards 0 XP & 0 Coins.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Keep Focusing'),
              ),
              ElevatedButton(
                onPressed: () {
                  _timer?.cancel();
                  setState(() {
                    _isRunning = false;
                    _awaySeconds = 0;
                    _remainingSeconds = _activeDurationSeconds;
                  });
                  _lockedFocusDeadline = null;
                  _sessionTimerRunning = false;
                  _sessionTimerDeadline = null;
                  unawaited(_upsertPresence());
                  Navigator.pop(ctx);
                },
                child: const Text('Reset Timer'),
              ),
            ],
          );
        },
      );
    } else {
      final targetDeadline = DateTime.now().add(
        Duration(seconds: _remainingSeconds),
      );
      setState(() {
        _isRunning = true;
        _awaySeconds = 0;
        _isUserActivelyFocused = true;
      });
      _endTimerSoundPlayed = false;
      _sessionTimerRunning = true;
      _sessionTimerModeIndex = _modeIndex;
      _sessionTimerDeadline = targetDeadline;
      if (_isFocusRoomMode) {
        _lockedFocusModeIndex = _modeIndex;
        _lockedFocusDeadline = targetDeadline;
      }
      unawaited(_upsertPresence());
      _startTimerTicker();
    }
  }

  void _startTimerTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), _tickTimer);
  }

  void _tickTimer([Timer? timer]) {
    if (!mounted) return;
    setState(() {
      if (_privateSensorEnabled && !_isUserActivelyFocused) {
        _awaySeconds++;
      }
      final activeDeadline = _isFocusRoomMode
          ? _lockedFocusDeadline
          : _sessionTimerDeadline;
      if (activeDeadline != null) {
        final secsLeft = activeDeadline.difference(DateTime.now()).inSeconds;
        if (secsLeft > 0 && secsLeft <= 2 && !_endTimerSoundPlayed) {
          _endTimerSoundPlayed = true;
          unawaited(_playEndTimerSound());
        }
        if (secsLeft > 0) {
          _remainingSeconds = secsLeft;
          return;
        }
        _remainingSeconds = 0;
      } else if (_remainingSeconds > 1) {
        if (_remainingSeconds <= 2 && !_endTimerSoundPlayed) {
          _endTimerSoundPlayed = true;
          unawaited(_playEndTimerSound());
        }
        _remainingSeconds--;
        return;
      }
      if (!_endTimerSoundPlayed) {
        _endTimerSoundPlayed = true;
        unawaited(_playEndTimerSound());
      }
      if (_modeIndex != 1) {
        _completedCycles = (_completedCycles % _targetCycles) + 1;
        _grantSessionReward();
        (timer ?? _timer)?.cancel();
        _isRunning = false;
        _lockedFocusDeadline = null;
        _sessionTimerRunning = false;
        _sessionTimerDeadline = null;
        _modeIndex = 1;
        _sessionTimerModeIndex = 1;
        _remainingSeconds = _breakMinutes * 60;
        unawaited(_upsertPresence());
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showBreakSuggestion());
        });
      } else {
        (timer ?? _timer)?.cancel();
        _isRunning = false;
        _lockedFocusDeadline = null;
        _sessionTimerRunning = false;
        _sessionTimerDeadline = null;
        unawaited(_upsertPresence());
        _modeIndex = 0;
        _sessionTimerModeIndex = 0;
        _remainingSeconds = _focusMinutes * 60;
      }
    });
  }

  void _grantSessionReward() {
    if (widget.linkedHardQuest != null) {
      widget.onPomodoroCompleted(25, 12, widget.linkedHardQuest);
    } else {
      widget.onPomodoroCompleted(
        GameBalance.standalonePomodoroXp,
        GameBalance.standalonePomodoroCoins,
        null,
      );
    }
    _showCuteNotification(
      'Focus complete! XP & Coins awarded to your buddy!',
      emoji: '🎉',
    );
  }

  Future _showBreakSuggestion() async {
    final startBreak = await showDialog(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark
              ? HatchiColors.darkSurfaceCard
              : HatchiColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Time for a break?'),
          content: Text(
            'Your focus session is complete. Take a $_breakMinutes-minute break?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Not now'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Start break'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    if (startBreak == true) {
      _toggleTimer();
    } else {
      setState(() {
        _modeIndex = 0;
        _sessionTimerModeIndex = 0;
        _remainingSeconds = _focusMinutes * 60;
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty || text.length > 200) return;

    final senderName = _currentActorName;

    setState(() {
      _roomMessages.insert(
        0,
        _RoomChatMessage(
          senderId: _presenceUserId ?? _supabase.auth.currentUser?.id ?? '',
          senderName: senderName,
          text: text,
          createdAt: DateTime.now(),
        ),
      );
      _chatCtrl.clear();
    });

    try {
      await _supabase.from('room_messages').insert({
        'room_name': _currentRoomName,
        'sender_id': _presenceUserId ?? _supabase.auth.currentUser?.id,
        'sender_name': senderName,
        'message': text,
      });
    } catch (_) {}

    if (!mounted) return;
    _showCuteNotification(
      '$senderName sent "$text" to $_currentRoomName',
      emoji: '💌',
    );
  }

  Future<void> _showMobileChatDialog() async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: _isDark ? 0.55 : 0.28),
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final sheetBg = isDark
            ? HatchiColors.darkSurfaceCard
            : const Color(0xFFFFFBF7);
        final listBg = isDark
            ? HatchiColors.darkSurface
            : const Color(0xFFF4F7EF);
        final itemBg = isDark ? HatchiColors.darkSurfaceCard : Colors.white;
        final primaryCol = isDark
            ? HatchiColors.darkText
            : HatchiColors.textDark;
        final mutedCol = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;
        final greenCol = isDark
            ? HatchiColors.darkPrimaryGreen
            : HatchiColors.primaryGreen;
        final sageCol = isDark
            ? HatchiColors.darkSageCard
            : HatchiColors.sageCard;
        final borderCol = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;

        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 24,
            ),
            backgroundColor: sheetBg,
            surfaceTintColor: Colors.transparent,
            elevation: 12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: greenCol.withValues(alpha: 0.25)),
            ),
            titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            title: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        greenCol.withValues(alpha: 0.95),
                        greenCol.withValues(alpha: 0.72),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: greenCol.withValues(alpha: 0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.chat_bubble_rounded,
                    color: isDark ? HatchiColors.darkBackground : Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'World',
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          color: primaryCol,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$_currentRoomName · public chat',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: mutedCol,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close chat',
                  onPressed: () => Navigator.pop(dialogContext),
                  style: IconButton.styleFrom(
                    backgroundColor: sageCol,
                    foregroundColor: mutedCol,
                    minimumSize: const Size(36, 36),
                    maximumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            contentPadding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            content: SizedBox(
              width: 420,
              height: MediaQuery.sizeOf(context).height * 0.42,
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: listBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: borderCol.withValues(alpha: 0.7),
                        ),
                      ),
                      child: _roomMessages.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: itemBg,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: greenCol.withValues(
                                            alpha: 0.12,
                                          ),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      Icons.favorite_rounded,
                                      color: greenCol,
                                      size: 28,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Say hello to your study buddies!',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              reverse: true,
                              padding: const EdgeInsets.fromLTRB(
                                10,
                                10,
                                10,
                                10,
                              ),
                              itemCount: _roomMessages.length,
                              itemBuilder: (context, index) {
                                final message = _roomMessages[index];
                                final isMine =
                                    message.senderId ==
                                    (_presenceUserId ??
                                        _supabase.auth.currentUser?.id);
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                    horizontal: 2,
                                  ),
                                  child: Align(
                                    alignment: isMine
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 320,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMine ? sageCol : itemBg,
                                          borderRadius: BorderRadius.only(
                                            topLeft: const Radius.circular(18),
                                            topRight: const Radius.circular(18),
                                            bottomLeft: Radius.circular(
                                              isMine ? 18 : 6,
                                            ),
                                            bottomRight: Radius.circular(
                                              isMine ? 6 : 18,
                                            ),
                                          ),
                                          border: Border.all(
                                            color: isMine
                                                ? greenCol.withValues(
                                                    alpha: 0.28,
                                                  )
                                                : borderCol.withValues(
                                                    alpha: 0.65,
                                                  ),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: greenCol.withValues(
                                                alpha: isDark ? 0.08 : 0.05,
                                              ),
                                              blurRadius: 8,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: _chatMessageText(
                                          message,
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.3,
                                            color: primaryCol,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: itemBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: greenCol.withValues(alpha: 0.25),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: greenCol.withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _chatCtrl,
                      maxLength: 200,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) async {
                        await _sendMessage();
                        if (dialogContext.mounted) setDialogState(() {});
                      },
                      decoration: InputDecoration(
                        hintText: 'Send a sweet little message...',
                        hintStyle: TextStyle(fontSize: 12, color: mutedCol),
                        filled: true,
                        fillColor: Colors.transparent,
                        contentPadding: const EdgeInsets.fromLTRB(
                          16,
                          14,
                          8,
                          14,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        suffixIcon: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 5, 6, 5),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: greenCol,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: greenCol.withValues(alpha: 0.22),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                Icons.send_rounded,
                                color: isDark
                                    ? HatchiColors.darkBackground
                                    : Colors.white,
                                size: 19,
                              ),
                              onPressed: () async {
                                await _sendMessage();
                                if (dialogContext.mounted) {
                                  setDialogState(() {});
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: FilledButton.styleFrom(
                  backgroundColor: greenCol,
                  foregroundColor: isDark
                      ? HatchiColors.darkBackground
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String get _formattedTime {
    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  void deactivate() {
    if (_isInRoom) {
      unawaited(_leaveRoomAndGoOffline());
    }
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _endTimerCompletionSubscription?.cancel();
    if (_isRunning) {
      final activeDeadline = DateTime.now().add(
        Duration(seconds: _remainingSeconds),
      );
      _sessionTimerRunning = true;
      _sessionTimerModeIndex = _modeIndex;
      _sessionTimerDeadline = activeDeadline;
      if (_isFocusRoomMode && _lockedFocusDeadline == null) {
        _lockedFocusModeIndex = _modeIndex;
        _lockedFocusDeadline = activeDeadline;
      }
    }
    _timer?.cancel();
    _reactionCooldownTimer?.cancel();
    _notificationTimer?.cancel();
    _notificationEntry?.remove();
    _chatCtrl.dispose();
    unawaited(_membersChannel?.unsubscribe());
    unawaited(_messagesChannel?.unsubscribe());
    _audioPlayer.dispose();
    _endTimerAudioPlayer.dispose();
    super.dispose();
  }

  Widget _buildCenteredGateway() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _borderCol, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isDark ? 0.22 : 0.06),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: _sageBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.meeting_room_rounded,
                  color: _accentGreen,
                  size: 30,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Study Room',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _primaryText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'You are currently outside the room. Jump into $_currentRoomName (${_roomCodes[_roomIndex]}) or join with a room code.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: _secondaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => unawaited(_enterPublicRoom()),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 19),
                  label: const Text('Enter public room'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => unawaited(_showInviteDialog()),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.tag_rounded, size: 18),
                  label: const Text('Enter code'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInRoom) {
      return DottedBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (!widget.isPetAlive) ...[
                  _buildPetAdoptionPrompt(),
                  const SizedBox(height: 12),
                ],
                Expanded(child: Center(child: _buildCenteredGateway())),
              ],
            ),
          ),
        ),
      );
    }
    final activeUserId = _presenceUserId ?? _supabase.auth.currentUser?.id;
    final otherFriends = _roomMembers
        .where(
          (m) => m.isOnline && (activeUserId == null || m.id != activeUserId),
        )
        .toList();
    return Stack(
      children: [
        DottedBackground(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              final maxContentWidth = isWide ? 1480.0 : 440.0;
              if (!isWide) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: SizedBox(
                      width: constraints.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTopBar(),
                          const SizedBox(height: 8),
                          _buildRoomModeHeader(),
                          if (!widget.isPetAlive) ...[
                            const SizedBox(height: 8),
                            _buildPetAdoptionPrompt(),
                          ],
                          const SizedBox(height: 8),
                          Expanded(child: _buildWorldSceneCard(otherFriends)),
                          const SizedBox(height: 8),
                          _buildCompactStudyTimerCard(),
                          const SizedBox(height: 4),
                          if (_isFocusRoomMode)
                            _buildPrivateFocusSensorCard(compact: true)
                          else
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: _showMobileChatDialog,
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(44),
                                        backgroundColor: const Color.fromARGB(
                                          255,
                                          255,
                                          225,
                                          238,
                                        ),
                                        foregroundColor: const Color(
                                          0xFF8A4566,
                                        ),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          side: const BorderSide(
                                            color: Color.fromARGB(
                                              255,
                                              255,
                                              185,
                                              219,
                                            ),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.chat_bubble_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Chat together'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _showInviteDialog,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(44),
                                        foregroundColor: const Color.fromARGB(
                                          255,
                                          92,
                                          143,
                                          82,
                                        ),
                                        backgroundColor: const Color.fromARGB(
                                          255,
                                          244,
                                          254,
                                          234,
                                        ),
                                        side: const BorderSide(
                                          color: Color.fromARGB(
                                            255,
                                            174,
                                            214,
                                            141,
                                          ),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                      ),
                                      label: const Text('Invite a friend'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              final leftSide = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopBar(),
                  const SizedBox(height: 12),
                  _buildRoomModeHeader(),
                  if (!widget.isPetAlive) ...[
                    const SizedBox(height: 12),
                    _buildPetAdoptionPrompt(),
                  ],
                  const SizedBox(height: 14),
                  _buildWorldSceneCard(otherFriends),
                  const SizedBox(height: 12),
                  if (_isFocusRoomMode)
                    _buildPrivateFocusSensorCard()
                  else
                    _buildReactionsBar(),
                ],
              );
              final rightSide = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: isWide ? 32 : 24),
                    child: _buildStudyTimerCard(),
                  ),
                  const SizedBox(height: 12),
                  _buildOnlineFriendsStrip(otherFriends),
                  if (!_isFocusRoomMode) ...[
                    if (_roomMessages.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 132),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _borderCol),
                        ),
                        child: ListView(
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          padding: EdgeInsets.zero,
                          children: _roomMessages
                              .take(10)
                              .toList()
                              .reversed
                              .map(
                                (msg) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: _chatMessageText(
                                    msg,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _primaryText,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _buildMessageAndInviteRow(),
                  ],
                ],
              );
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 32 : 20,
                    vertical: 20,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxContentWidth),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(flex: 6, child: leftSide),
                              const SizedBox(width: 24),
                              Expanded(flex: 5, child: rightSide),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              leftSide,
                              const SizedBox(height: 14),
                              rightSide,
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_isFocusRoomMode && _isRunning) _buildLockedFocusOverlay(),
      ],
    );
  }

  Widget _buildPrivateFocusSensorCard({bool compact = false}) {
    if (_modeIndex == 1) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 8 : 12,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _borderCol),
        ),
        child: Text(
          'BREAK START',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
            color: _accentGreen,
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 14,
        vertical: compact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 34 : 38,
            height: compact ? 34 : 38,
            decoration: BoxDecoration(
              color: _sageBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _privateSensorEnabled
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              color: _accentGreen,
              size: compact ? 18 : 20,
            ),
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Focus Sensor (On-Device)',
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    fontWeight: FontWeight.w800,
                    color: _primaryText,
                  ),
                ),
                Text(
                  _privateSensorEnabled
                      ? (_isUserActivelyFocused
                            ? 'Status: Focused on task · Shared with room'
                            : 'Status: Away from task · Shared with room')
                      : 'Sensor paused · Screen lock active during timer',
                  style: TextStyle(
                    fontSize: compact ? 10.5 : 11.5,
                    fontWeight: FontWeight.w600,
                    color: _secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _privateSensorEnabled,
            activeThumbColor: _accentGreen,
            materialTapTargetSize: compact
                ? MaterialTapTargetSize.shrinkWrap
                : null,
            onChanged: _isRunning
                ? null
                : (val) => setState(() => _privateSensorEnabled = val),
          ),
        ],
      ),
    );
  }

  Widget _buildPetAdoptionPrompt() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _sageBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderCol),
      ),
      child: Row(
        children: [
          Icon(Icons.favorite_border_rounded, color: _accentGreen, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Your buddy is remembered in the Pet Journal.',
              maxLines: 2,
              style: TextStyle(
                color: _primaryText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(onPressed: widget.onAdoptPet, child: const Text('Adopt')),
        ],
      ),
    );
  }

  Widget _buildRoomModeHeader() {
    final isFocusRoom = _isFocusRoomMode;
    final headerBg = isFocusRoom ? HatchiColors.primaryGreen : _cardBg;
    final headerIconBg = isFocusRoom
        ? Colors.white.withValues(alpha: 0.16)
        : _sageBg;
    final headerIconColor = isFocusRoom ? Colors.white : _accentGreen;
    final headerTitleColor = isFocusRoom ? Colors.white : _primaryText;
    final headerSubColor = isFocusRoom
        ? Colors.white.withValues(alpha: 0.88)
        : _secondaryText;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: headerBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: headerIconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isFocusRoom
                  ? Icons.lock_clock_rounded
                  : Icons.chat_bubble_rounded,
              color: headerIconColor,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFocusRoom ? 'FOCUS ROOM' : 'CHAT ROOM',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: headerTitleColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isFocusRoom
                      ? 'Quiet co-working · chat and reactions are hidden'
                      : 'Chat, send reactions, and study together',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: headerSubColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _isRunning
                ? null
                : () => setState(() => _isFocusRoomMode = !isFocusRoom),
            style: TextButton.styleFrom(
              foregroundColor: isFocusRoom ? Colors.white : _accentGreen,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              backgroundColor: isFocusRoom
                  ? Colors.white.withValues(alpha: 0.14)
                  : _sageBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isFocusRoom ? 'Go to Chat' : 'Go to Focus',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedFocusOverlay() {
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final statusLabel = !_privateSensorEnabled
        ? 'Screen locked until timer ends'
        : _isUserActivelyFocused
        ? 'Private Focus Sensor: Actively Focused ✓'
        : 'Private Focus Sensor: Distracted / Away ($_awaySeconds s)';
    return Positioned.fill(
      child: PopScope(
        canPop: false,
        child: Material(
          color: const Color(0xFF141E18).withValues(alpha: 0.96),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isWide ? 520 : 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 1.05,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_modeIndex == 1) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF3B3320),
                                  borderRadius: BorderRadius.circular(28),
                                ),
                                child: const Text(
                                  'BREAK START',
                                  style: TextStyle(
                                    color: Color(0xFFFFD56A),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF26372E),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_rounded,
                                    size: 18,
                                    color: Color(0xFF9FD3A8),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'FOCUS LOCK ACTIVE',
                                    style: TextStyle(
                                      color: Color(0xFF9FD3A8),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            BuddyAvatar(
                              species: widget.pet.species,
                              stage: _effectivePetStage,
                              size: 88,
                              showLilypad: true,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _formattedTime,
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 1.5,
                              ),
                            ),
                            _buildStopEndTimerSoundButton(),
                            const SizedBox(height: 6),
                            Text(
                              _modeIndex == 1
                                  ? 'Enjoy your break!'
                                  : widget.linkedHardQuest != null
                                  ? 'Working on: ${widget.linkedHardQuest!.title}'
                                  : 'Stay on task until your session finishes!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFD0DDD4),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_modeIndex == 1)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF26372E),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.coffee_rounded,
                                      color: Color(0xFFFFD56A),
                                      size: 20,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'ON A BREAK...',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            'Rest and recharge before your next focus session',
                                            style: TextStyle(
                                              color: Color(0xFFA7B8AE),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF26372E),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _isUserActivelyFocused
                                          ? Icons.verified_user_rounded
                                          : Icons.warning_amber_rounded,
                                      color: _isUserActivelyFocused
                                          ? const Color(0xFF9FD3A8)
                                          : const Color(0xFFFFD56A),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            statusLabel,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const Text(
                                            'Focus status is detected on your device and stays private.',
                                            style: TextStyle(
                                              color: Color(0xFFA7B8AE),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final shouldExit = await showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (dialogContext) {
                                final isDark =
                                    Theme.of(dialogContext).brightness ==
                                    Brightness.dark;
                                return AlertDialog(
                                  backgroundColor: isDark
                                      ? HatchiColors.darkSurfaceCard
                                      : HatchiColors.surfaceCard,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  title: const Text('End this focus session?'),
                                  content: const Text(
                                    'Are you sure you want to end this session? You will lose your current time progress, and no XP or Coins will be awarded.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Keep Focusing'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(dialogContext, true);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark
                                            ? const Color.fromARGB(
                                                255,
                                                238,
                                                81,
                                                60,
                                              )
                                            : const Color.fromARGB(
                                                255,
                                                214,
                                                62,
                                                46,
                                              ),
                                      ),
                                      child: const Text('End Session'),
                                    ),
                                  ],
                                );
                              },
                            );
                            if (shouldExit != true || !mounted) return;
                            _timer?.cancel();
                            setState(() {
                              _isRunning = false;
                              _awaySeconds = 0;
                              _modeIndex = 0;
                              _sessionTimerModeIndex = 0;
                              _remainingSeconds = _focusMinutes * 60;
                            });
                            _lockedFocusDeadline = null;
                            _sessionTimerRunning = false;
                            _sessionTimerDeadline = null;
                            _pendingLockedFocusReward = false;
                            _pendingSessionReward = false;
                            unawaited(_upsertPresence());
                          },
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Exit focus lock'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color.fromARGB(
                              255,
                              248,
                              53,
                              53,
                            ),
                            side: const BorderSide(
                              color: Color.fromARGB(255, 248, 53, 53),
                            ),
                            minimumSize: const Size.fromHeight(44),
                          ),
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

  Widget _buildReactionsBar() {
    const lightReactionColors = [
      Color(0xFFFFF1D6),
      Color(0xFFF3E9FF),
      Color(0xFFE6F4EA),
      Color(0xFFFFE8EF),
      Color(0xFFE8F2FF),
      Color(0xFFFFF6D8),
    ];
    const darkReactionColors = [
      Color(0xFF433822),
      Color(0xFF392B47),
      Color(0xFF283F30),
      Color(0xFF452934),
      Color(0xFF26384A),
      Color(0xFF423C24),
    ];
    final reactionColors = _isDark ? darkReactionColors : lightReactionColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.favorite_rounded, size: 17, color: _accentGreen),
              const SizedBox(width: 7),
              Text(
                'Send a little encouragement',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _primaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_reactionCooldownSeconds > 0) ...[
            Text(
              'Reactions available in ${_reactionCooldownSeconds}s',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _secondaryText,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(_reactions.length, (index) {
              final reaction = _reactions[index];
              final isLocked = _reactionCooldownSeconds > 0;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isLocked ? null : () => _sendReaction(reaction),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isLocked
                          ? (_isDark
                                ? HatchiColors.darkSurface
                                : const Color(0xFFE5E7E5))
                          : reactionColors[index % reactionColors.length],
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _borderCol.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          reaction.emoji,
                          style: TextStyle(
                            fontSize: 16,
                            color: isLocked ? _secondaryText : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          reaction.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isLocked ? _secondaryText : _primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
          if (_latestReactionBanner != null) ...[
            const SizedBox(height: 8),
            Text(
              _latestReactionBanner!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _accentGreen,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        PopupMenuButton(
          enabled: !_isRunning,
          onSelected: _switchRoom,
          offset: const Offset(0, 48),
          elevation: 8,
          color: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: _borderCol),
          ),
          itemBuilder: (context) => List.generate(_rooms.length, (index) {
            final selected = index == _roomIndex;
            final icons = [
              Icons.wb_sunny_rounded,
              Icons.local_cafe_rounded,
              Icons.local_library_rounded,
            ];
            return PopupMenuItem(
              value: index,
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected ? _sageBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: selected ? _accentGreen : _subtleSurfaceBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icons[index],
                        size: 19,
                        color: selected
                            ? (_isDark
                                  ? HatchiColors.darkBackground
                                  : Colors.white)
                            : _accentGreen,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _rooms[index],
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: selected ? _accentGreen : _primaryText,
                            ),
                          ),
                          Text(
                            _roomCodes[index],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.favorite_rounded,
                        size: 18,
                        color: _accentGreen,
                      ),
                  ],
                ),
              ),
            );
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _sageBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _isDark ? 0.2 : 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_horiz_rounded, size: 16, color: _accentGreen),
                const SizedBox(width: 6),
                Text(
                  'Switch room',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _accentGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _sageBg.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: _accentGreen),
                  const SizedBox(width: 5),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _accentGreen,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _isRunning ? null : () => unawaited(_exitPublicRoom()),
              icon: const Icon(Icons.logout_rounded, size: 15),
              label: const Text('Exit room'),
              style: OutlinedButton.styleFrom(
                backgroundColor: _cardBg,
                foregroundColor: _dangerText,
                side: BorderSide(color: _borderCol),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _clampScenePageIndex(int participantCount) {
    final pageCount = participantCount < 1
        ? 1
        : (participantCount + _scenePageSize - 1) ~/ _scenePageSize;
    _scenePageIndex = _scenePageIndex.clamp(0, pageCount - 1).toInt();
  }

  Widget _buildWorldSceneCard(
    List<_RoomMember> otherFriends, {
    double? height = 280,
  }) {
    final isWide = MediaQuery.sizeOf(context).width >= 700;
    final onlineCount = otherFriends.length + 1;
    final avatarSize = isWide
        ? (onlineCount <= 5 ? 82.0 : 76.0)
        : onlineCount <= 2
        ? 48.0
        : onlineCount <= 5
        ? 46.0
        : 42.0;
    final roomBackground = _roomIndex == 1
        ? 'assets/cozy_cafe.png'
        : _roomIndex == 2
        ? 'assets/quiet_library.jpeg'
        : 'assets/sunny_meadow.png';
    final participants = [
      _buddySpot(
        name: _currentActorName,
        species: widget.pet.species,
        stage: _effectivePetStage,
        health: widget.isPetAlive ? widget.pet.health : PetHealth.dead,
        size: avatarSize,
        isSelf: true,
        isFocusing: _isRunning && _modeIndex != 1 && _isUserActivelyFocused,
        isWide: isWide,
        bio: widget.bio,
        enableHoverBio: true,
      ),
      ...otherFriends.map(
        (friend) => _buddySpot(
          name: friend.name,
          species: friend.species,
          stage: friend.stage,
          health: friend.isPetAlive ? PetHealth.healthy : PetHealth.dead,
          size: avatarSize,
          isSelf: false,
          isFocusing: friend.isFocusing,
          isDistracted: friend.isDistracted,
          isWide: isWide,
          bio: friend.bio,
          enableHoverBio: true,
        ),
      ),
    ];
    _clampScenePageIndex(participants.length);
    final pageCount =
        (participants.length + _scenePageSize - 1) ~/ _scenePageSize;
    final pageIndex = _scenePageIndex;
    final visibleParticipants = participants
        .skip(pageIndex * _scenePageSize)
        .take(_scenePageSize)
        .toList();
    final firstRow = visibleParticipants.take(2).toList();
    final secondRow = visibleParticipants.skip(2).take(2).toList();
    final sceneHeight = isWide ? (pageCount > 1 ? 370.0 : 350.0) : height;
    Widget participantRow(List rowParticipants) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var index = 0; index < rowParticipants.length; index++) ...[
            if (index > 0) SizedBox(width: isWide ? 96 : 24),
            rowParticipants[index],
          ],
        ],
      );
    }

    return Container(
      width: double.infinity,
      height: sceneHeight,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(roomBackground),
          fit: BoxFit.cover,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderCol, width: 1.5),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: _accentGreen),
                  const SizedBox(width: 6),
                  Text(
                    '$onlineCount online',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _primaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            top: isWide ? 42 : 48,
            left: 8,
            right: 8,
            bottom: pageCount > 1 ? (isWide ? 38 : 46) : (isWide ? 8 : 10),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  participantRow(firstRow),
                  if (secondRow.isNotEmpty) ...[
                    SizedBox(height: isWide ? 22 : 4),
                    participantRow(secondRow),
                  ],
                ],
              ),
            ),
          ),
          if (pageCount > 1)
            Positioned(
              right: 12,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: _cardBg.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _borderCol),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: _isDark ? 0.2 : 0.1,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pageIndex > 0)
                      IconButton(
                        tooltip: 'Previous page',
                        onPressed: () {
                          setState(() => _scenePageIndex = pageIndex - 1);
                        },
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        splashRadius: 18,
                        icon: const Icon(Icons.chevron_left_rounded, size: 20),
                        color: _primaryText,
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${pageIndex + 1} / $pageCount',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _primaryText,
                        ),
                      ),
                    ),
                    if (pageIndex < pageCount - 1)
                      IconButton(
                        tooltip: 'Next page',
                        onPressed: () {
                          setState(() => _scenePageIndex = pageIndex + 1);
                        },
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        splashRadius: 18,
                        icon: const Icon(Icons.chevron_right_rounded, size: 20),
                        color: _primaryText,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompactStudyTimerCard() {
    const labels = ['Focus', 'Break'];
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 216),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(labels.length, (index) {
              final selected = _modeIndex == index;
              return Expanded(
                child: InkWell(
                  onTap: () => _selectMode(index),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    decoration: BoxDecoration(
                      color: selected ? _accentGreen : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      labels[index],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? (_isDark
                                  ? HatchiColors.darkBackground
                                  : Colors.white)
                            : _secondaryText,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Text(
                  _formattedTime,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 42,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: _timerColor,
                  ),
                ),
              ),
              _buildStopEndTimerSoundButton(),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _editTimerSettings,
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  side: BorderSide(color: _accentGreen),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Edit time'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _toggleTimer,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(36),
                backgroundColor: _isRunning ? _dangerText : _accentGreen,
              ),
              child: Text(
                _isRunning
                    ? 'Reset'
                    : (_isFocusRoomMode ? 'Lock & focus' : 'Start timer'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buddySpot({
    required String name,
    required String species,
    required int stage,
    required PetHealth health,
    required double size,
    required bool isSelf,
    required bool isFocusing,
    bool isDistracted = false,
    bool isWide = false,
    String bio = '',
    bool enableHoverBio = false,
  }) {
    final isOnBreak = isSelf && _isRunning && _modeIndex == 1;
    final isLocallyDetectedSelfDistraction =
        isSelf &&
        _isRunning &&
        _modeIndex != 1 &&
        _privateSensorEnabled &&
        !_isUserActivelyFocused;
    final effectiveIsDistracted =
        !isOnBreak && (isDistracted || isLocallyDetectedSelfDistraction);
    final blinkOn = _awaySeconds.isEven;
    final buddyAvatar = BuddyAvatar(
      species: species,
      stage: stage,
      health: health,
      size: size,
      showLilypad: false,
    );
    final spot = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isFocusing && !effectiveIsDistracted)
          Container(
            margin: EdgeInsets.only(bottom: isWide ? 3 : 2),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: _accentGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '📖 Focusing',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: _isDark ? HatchiColors.darkBackground : Colors.white,
              ),
            ),
          ),
        if (isOnBreak)
          Container(
            margin: EdgeInsets.only(bottom: isWide ? 3 : 2),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: _sageBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _accentGreen, width: 1.5),
            ),
            child: Text(
              '☕ On a break',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: _accentGreen,
              ),
            ),
          )
        else if (effectiveIsDistracted)
          Container(
            margin: EdgeInsets.only(bottom: isWide ? 3 : 2),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: blinkOn ? _dangerText : _cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _dangerText, width: 1.5),
            ),
            child: Text(
              '⚠️ Distracted',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: blinkOn
                    ? (_isDark ? HatchiColors.darkBackground : Colors.white)
                    : _dangerText,
              ),
            ),
          ),
        enableHoverBio
            ? _HoverKeeperCard(
                name: name,
                species: species,
                stage: stage,
                isFocusing: isFocusing,
                bio: bio,
                child: buddyAvatar,
              )
            : buddyAvatar,
        SizedBox(height: isWide ? 4 : 2),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 116 : 96),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: isWide ? 3 : 2,
            ),
            decoration: BoxDecoration(
              color: effectiveIsDistracted && blinkOn ? _dangerText : _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: effectiveIsDistracted
                  ? Border.all(color: _dangerText, width: 2)
                  : isFocusing
                  ? Border.all(color: _accentGreen, width: 2)
                  : Border.all(color: _borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _isDark ? 0.18 : 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isWide ? 13 : 12,
                fontWeight: FontWeight.w800,
                color: effectiveIsDistracted && blinkOn
                    ? (_isDark ? HatchiColors.darkBackground : Colors.white)
                    : effectiveIsDistracted
                    ? _dangerText
                    : _primaryText,
              ),
            ),
          ),
        ),
      ],
    );
    return spot;
  }

  Widget _buildStudyTimerCard() {
    final labels = ['Focus', 'Break'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.16 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isFocusRoomMode ? 'Deep focus timer' : 'Study timer',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _primaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _subtleSurfaceBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: List.generate(labels.length, (idx) {
                final selected = _modeIndex == idx;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: () => _selectMode(idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: selected ? _accentGreen : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Text(
                        labels[idx],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? (_isDark
                                    ? HatchiColors.darkBackground
                                    : Colors.white)
                              : _secondaryText,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.linkedHardQuest != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Linked: ${widget.linkedHardQuest!.title}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _dangerText,
                ),
              ),
            ),
          Text(
            _formattedTime,
            style: TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w800,
              color: _timerColor,
              letterSpacing: 1,
            ),
          ),
          _buildStopEndTimerSoundButton(),
          const SizedBox(height: 2),
          Text(
            '$_focusMinutes min focus · $_breakMinutes min break',
            style: TextStyle(
              fontSize: 12.5,
              color: _secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  onPressed: _toggleTimer,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isRunning ? _dangerText : _accentGreen,
                  ),
                  child: Text(
                    _isRunning
                        ? 'Reset'
                        : (_isFocusRoomMode ? 'Lock & focus' : 'Start timer'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _editTimerSettings,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isDark
                        ? HatchiColors.darkSageCard
                        : const Color(0xFFFDF0CA),
                    foregroundColor: _isDark
                        ? HatchiColors.darkGoldText
                        : HatchiColors.goldDark,
                  ),
                  child: const Text('Edit time'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOnlineFriendsStrip(List<_RoomMember> otherFriends) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.14 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: otherFriends.isEmpty
          ? Text(
              'No other Keepers online in this room yet. Share your room code to study together!',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _secondaryText,
              ),
            )
          : Wrap(
              spacing: 14,
              runSpacing: 8,
              children: otherFriends
                  .map(
                    (friend) => _friendBadge(
                      friend.name,
                      friend.species,
                      friend.stage,
                      friend.isDistracted
                          ? '⚠️ Distracted'
                          : friend.isFocusing
                          ? 'Focusing'
                          : 'Online',
                      isDistracted: friend.isDistracted,
                    ),
                  )
                  .toList(),
            ),
    );
  }

  Widget _friendBadge(
    String name,
    String species,
    int stage,
    String statusText, {
    required bool isDistracted,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _sageBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: BuddyAvatar(
              species: species,
              stage: stage,
              size: 32,
              showLilypad: false,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: _primaryText,
              ),
            ),
            Text(
              statusText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDistracted ? _dangerText : _accentGreen,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessageAndInviteRow() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _chatCtrl,
            maxLength: 200,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            onSubmitted: (_) => _sendMessage(),
            decoration: InputDecoration(
              hintText: 'Message friends...',
              hintStyle: TextStyle(fontSize: 13.5, color: _secondaryText),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: _borderCol, width: 1.3),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: _accentGreen, width: 1.8),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: _showInviteDialog,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Invite'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(104, 52),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
        ),
      ],
    );
  }
}

class _HoverKeeperCard extends StatelessWidget {
  final String name;
  final String species;
  final int stage;
  final bool isFocusing;
  final String bio;
  final Widget child;
  const _HoverKeeperCard({
    required this.name,
    required this.species,
    required this.stage,
    required this.isFocusing,
    required this.bio,
    required this.child,
  });

  String get _stageLabel {
    if (stage >= 2) return 'Full Bloom';
    if (stage == 1) return 'Bloom';
    return 'Sprout';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? HatchiColors.darkSurfaceCard
        : const Color(0xFFFFFEF8);
    final primaryCol = isDark ? HatchiColors.darkText : HatchiColors.textDark;
    final mutedCol = isDark
        ? HatchiColors.darkTextMuted
        : HatchiColors.textMuted;
    final borderCol = isDark
        ? HatchiColors.darkBorder
        : HatchiColors.borderSubtle;
    final greenCol = isDark
        ? HatchiColors.darkPrimaryGreen
        : HatchiColors.primaryGreen;
    final bioText = bio.trim().isNotEmpty
        ? bio.trim()
        : (isFocusing
              ? 'In a focus session right now'
              : 'Hanging out in the room');
    return Tooltip(
      preferBelow: false,
      waitDuration: const Duration(milliseconds: 250),
      showDuration: const Duration(seconds: 5),
      verticalOffset: 12,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.14),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      richMessage: TextSpan(
        children: [
          TextSpan(
            text: '$name\n',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: primaryCol,
            ),
          ),
          TextSpan(
            text:
                '${isFocusing ? 'Focusing' : 'Online'} · $species '
                '($_stageLabel)\n',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: isFocusing ? greenCol : mutedCol,
            ),
          ),
          TextSpan(
            text: bioText,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: primaryCol,
            ),
          ),
        ],
      ),
      child: MouseRegion(cursor: SystemMouseCursors.help, child: child),
    );
  }
}
