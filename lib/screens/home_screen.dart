import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../models/hatchi_models.dart';
import '../widgets/buddy_artwork.dart';
import '../widgets/dotted_background.dart';

enum _QuestFilter { all, active, overdue, completed }

class HomeScreen extends StatefulWidget {
  final String username;
  final PetModel pet;
  final int coins;
  final bool isRestDay;
  final List<QuestModel> quests;
  final bool checkedInToday;
  final ValueChanged<String>? onDailyCheckIn;
  final VoidCallback onDisableRestDay;
  final void Function(QuestModel newQuest) onAddQuest;
  final void Function(QuestModel updatedQuest)? onEditQuest;
  final void Function(QuestModel quest) onDeleteQuest;
  final void Function(QuestModel quest, {String? reflection}) onCompleteQuest;
  final void Function(QuestModel quest)? onUndoCompleteQuest;
  final void Function(QuestModel? linkedHardQuest) onOpenFocusTimer;

  const HomeScreen({
    super.key,
    required this.username,
    required this.pet,
    required this.coins,
    required this.isRestDay,
    required this.quests,
    this.checkedInToday = false,
    this.onDailyCheckIn,
    required this.onDisableRestDay,
    required this.onAddQuest,
    this.onEditQuest,
    required this.onDeleteQuest,
    required this.onCompleteQuest,
    this.onUndoCompleteQuest,
    required this.onOpenFocusTimer,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showAllActiveQuests = false;
  _QuestFilter _selectedFilter = _QuestFilter.active;

  // Immediate optimistic status/edit mirror keyed by quest id so sections move
  // instantaneously on toggle/edit while converging with `widget.quests` from Supabase.
  final Map<String, QuestModel> _pendingQuestsById = <String, QuestModel>{};
  final Set<String> _pendingDeletedQuestIds = <String>{};

  // Tracks quests that have already claimed rewards so they cannot be claimed twice.
  final Set<String> _claimedRewardQuestIds = <String>{};

  Timer? _quoteTimer;
  int _quoteIndex = 0;

  final List<String> _petQuotes = [
    'You can do it! One small step at a time! 🌱',
    'Remember to take breaks. You deserve rest too! 💚',
    'Every quest you complete is a little victory!',
    'Believe in yourself. I believe in you! ✨',
    'Progress is progress, no matter how small!',
    'You are doing better than you think! 🌷',
    'Keep going! Your hard work will bloom! 🌼',
    'It is okay to go slowly. Just do not give up!',
    'Today is another chance to grow! 🌿',
    'Let us make today a good one! 🐾',
    'Your efforts matter. I am proud of you!',
    'Rest when you need to. You are not behind! ☁️',
  ];

  @override
  void initState() {
    super.initState();
    _syncFromWidgetQuests();

    _quoteTimer = Timer.periodic(const Duration(seconds: 12), (timer) {
      if (!mounted) return;

      setState(() {
        _quoteIndex = (_quoteIndex + 1) % _petQuotes.length;
      });
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFromWidgetQuests();
  }

  void _syncFromWidgetQuests() {
    final incomingById = <String, QuestModel>{
      for (final q in widget.quests) q.id: q,
    };

    // Clear pending overrides once the parent/Supabase list reflects them or removes them.
    _pendingDeletedQuestIds.removeWhere((id) => !incomingById.containsKey(id));
    _pendingQuestsById.removeWhere((id, pending) {
      final serverQuest = incomingById[id];
      if (serverQuest == null) return true;
      return serverQuest.status == pending.status &&
          serverQuest.title == pending.title &&
          serverQuest.notes == pending.notes &&
          serverQuest.difficulty == pending.difficulty &&
          serverQuest.dueDate == pending.dueDate &&
          serverQuest.realWorldReward == pending.realWorldReward;
    });

    _claimedRewardQuestIds.removeWhere((id) => !incomingById.containsKey(id));
    for (final q in widget.quests) {
      if (q.status == QuestStatus.completed || q.rewardClaimed) {
        _claimedRewardQuestIds.add(q.id);
      }
    }
  }

  List<QuestModel> get _effectiveQuests {
    final merged = <QuestModel>[];
    final seenIds = <String>{};

    for (final q in widget.quests) {
      if (_pendingDeletedQuestIds.contains(q.id)) continue;
      seenIds.add(q.id);
      merged.add(_pendingQuestsById[q.id] ?? q);
    }

    for (final entry in _pendingQuestsById.entries) {
      if (!seenIds.contains(entry.key) &&
          !_pendingDeletedQuestIds.contains(entry.key)) {
        merged.add(entry.value);
      }
    }

    return merged;
  }

  bool _hasClaimedReward(QuestModel quest) {
    return quest.rewardClaimed || _claimedRewardQuestIds.contains(quest.id);
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _cardBg => _isDark ? HatchiColors.darkSurfaceCard : Colors.white;

  Color get _sageBg =>
      _isDark ? HatchiColors.darkSageCard : HatchiColors.sageCard;

  Color get _accentGreen =>
      _isDark ? HatchiColors.darkPrimaryGreen : HatchiColors.primaryGreen;

  Color get _primaryText =>
      _isDark ? HatchiColors.darkText : HatchiColors.textDark;

  Color get _secondaryText =>
      _isDark ? HatchiColors.darkTextMuted : HatchiColors.textMuted;

  Color get _borderCol =>
      _isDark ? HatchiColors.darkBorder : HatchiColors.borderSubtle;

  Color get _dangerText =>
      _isDark ? HatchiColors.darkRedText : HatchiColors.hardRedText;

  Color get _goldBadgeBg =>
      _isDark ? HatchiColors.darkSageCard : const Color(0xFFFDF0CA);

  Color get _goldBadgeText =>
      _isDark ? HatchiColors.darkGoldText : HatchiColors.goldDark;

  int get _effectiveStage => GameBalance.stageForLevel(widget.pet.level);

  String get _formattedDateLabel =>
      DateFormat('EEEE, MMM d').format(DateTime.now()).toUpperCase();

  void _selectFilter(_QuestFilter filter) {
    setState(() {
      if (_selectedFilter == filter && filter != _QuestFilter.all) {
        _selectedFilter = _QuestFilter.all;
      } else {
        _selectedFilter = filter;
      }
    });
  }

  Widget _buildPetSpeechBubble() {
    final bubbleBorder = _isDark
        ? HatchiColors.darkPrimaryGreen
        : HatchiColors.primaryGreen.withValues(alpha: 0.35);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: Container(
        key: ValueKey<int>(_quoteIndex),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: bubbleBorder, width: 1.3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _isDark ? 0.18 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.format_quote_rounded, color: _accentGreen, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _petQuotes[_quoteIndex],
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _primaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAddTaskFlow() async {
    if (widget.isRestDay == true) {
      final confirm = await showDialog<bool>(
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
            title: const Text('End Rest Day Early?'),
            content: const Text(
              'Rest Day Mode is currently active and pausing HP decay. '
              'Adding a new quest will end your Rest Day early. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Keep Resting'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('End Rest Day'),
              ),
            ],
          );
        },
      );

      if (confirm != true || !mounted) return;

      widget.onDisableRestDay();
    }

    if (!mounted) return;
    _showAddQuestSheet();
  }

  Future<void> _showDailyCheckInDialog() async {
    if (widget.checkedInToday == true) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final cardColor = isDark
            ? HatchiColors.darkSurfaceCard
            : HatchiColors.surfaceCard;
        final primaryText = isDark
            ? HatchiColors.darkText
            : HatchiColors.textDark;
        final secondaryText = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;
        final borderColor = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;
        final sageColor = isDark
            ? HatchiColors.darkSageCard
            : HatchiColors.sageCard;

        const moods = [
          (emoji: '😊', label: 'Energized'),
          (emoji: '😌', label: 'Calm'),
          (emoji: '😴', label: 'Tired'),
          (emoji: '😵‍💫', label: 'Stressed'),
        ];

        return AlertDialog(
          backgroundColor: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 20, 12, 0),
          contentPadding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Daily Check-In 🌿',
                  style: TextStyle(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(dialogContext),
                icon: Icon(Icons.close_rounded, color: secondaryText),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How are you feeling today? Log your mood to keep your streak '
                'alive (+5 XP, +3 Coins, +5 Trust).',
                style: TextStyle(
                  color: secondaryText,
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: moods.map((mood) {
                  return SizedBox(
                    width: 124,
                    child: Material(
                      color: sageColor,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.pop(dialogContext);
                          widget.onDailyCheckIn?.call(mood.label);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                mood.emoji,
                                style: const TextStyle(fontSize: 25),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                mood.label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: primaryText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddQuestSheet() {
    _showQuestEditorDialog(existingQuest: null);
  }

  void _showEditQuestSheet(QuestModel quest) {
    _showQuestEditorDialog(existingQuest: quest);
  }

  void _showQuestEditorDialog({required QuestModel? existingQuest}) {
    final isEditing = existingQuest != null;
    final titleCtrl = TextEditingController(text: existingQuest?.title ?? '');
    final notesCtrl = TextEditingController(text: existingQuest?.notes ?? '');
    final rewardCtrl = TextEditingController(
      text: existingQuest?.realWorldReward ?? '',
    );

    QuestDifficulty selectedDiff =
        existingQuest?.difficulty ?? QuestDifficulty.easy;
    DateTime? selectedDueDate = existingQuest?.dueDate;

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        final sheetBg = isDark
            ? HatchiColors.darkBackground
            : HatchiColors.background;

        final fieldFill = isDark ? HatchiColors.darkSurface : Colors.white;

        final chipFill = isDark ? HatchiColors.darkSurface : Colors.white;

        final chipSelectedFill = isDark
            ? HatchiColors.darkSageCard
            : HatchiColors.sageCard;

        final greenCol = isDark
            ? HatchiColors.darkPrimaryGreen
            : HatchiColors.primaryGreen;

        final primaryCol = isDark
            ? HatchiColors.darkText
            : HatchiColors.textDark;

        final mutedCol = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;

        final borderCol = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;

        final dangerCol = isDark
            ? HatchiColors.darkRedText
            : HatchiColors.hardRedText;

        return StatefulBuilder(
          builder: (ctx, setModalState) => Dialog(
            backgroundColor: sheetBg,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Quest' : 'New Quest',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: primaryCol,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, color: mutedCol),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'e.g., Read 10 pages',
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
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Notes (Optional)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: primaryCol,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Add key details, steps, or reminders...',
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
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Difficulty Tier',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: primaryCol,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: QuestDifficulty.values.map((diff) {
                        final isSelected = selectedDiff == diff;

                        final label = diff == QuestDifficulty.easy
                            ? 'Easy (+5 XP)'
                            : diff == QuestDifficulty.medium
                            ? 'Med (+10 XP)'
                            : 'Hard (+25 XP*)';

                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected ? primaryCol : mutedCol,
                                ),
                              ),
                              selected: isSelected == true,
                              selectedColor: chipSelectedFill,
                              backgroundColor: chipFill,
                              side: BorderSide(
                                color: isSelected ? greenCol : borderCol,
                              ),
                              onSelected: (_) {
                                setModalState(() {
                                  selectedDiff = diff;
                                });
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    if (selectedDiff == QuestDifficulty.hard)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '*Requires 1 completed 25-minute Pomodoro '
                          'session for full 25 XP and 12 Coins.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: dangerCol,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      'Deadline',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: primaryCol,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: fieldFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: chipSelectedFill,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.calendar_month_rounded,
                              color: greenCol,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () async {
                                final today = DateUtils.dateOnly(
                                  DateTime.now(),
                                );

                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: selectedDueDate ?? today,
                                  firstDate: today,
                                  lastDate: DateTime(2100),
                                  builder: (context, child) {
                                    final theme = Theme.of(context);

                                    final pickerDark =
                                        theme.brightness == Brightness.dark;

                                    final pickerPrimary = pickerDark
                                        ? HatchiColors.darkPrimaryGreen
                                        : HatchiColors.primaryGreen;

                                    final pickerSurface = pickerDark
                                        ? HatchiColors.darkSurfaceCard
                                        : HatchiColors.surfaceCard;

                                    final pickerHeaderBg = pickerDark
                                        ? HatchiColors.darkSageCard
                                        : HatchiColors.sageCard;

                                    final pickerText = pickerDark
                                        ? HatchiColors.darkText
                                        : HatchiColors.textDark;

                                    final pickerMuted = pickerDark
                                        ? HatchiColors.darkTextMuted
                                        : HatchiColors.textMuted;

                                    return Theme(
                                      data: theme.copyWith(
                                        colorScheme: theme.colorScheme.copyWith(
                                          primary: pickerPrimary,
                                          onPrimary: Colors.white,
                                          surface: pickerSurface,
                                          onSurface: pickerText,
                                        ),
                                        datePickerTheme: DatePickerThemeData(
                                          backgroundColor: pickerSurface,
                                          headerBackgroundColor: pickerHeaderBg,
                                          headerForegroundColor: pickerText,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                          ),
                                          weekdayStyle: TextStyle(
                                            color: pickerMuted,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          dayStyle: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );

                                if (picked != null) {
                                  setModalState(() {
                                    selectedDueDate = picked;
                                  });
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      selectedDueDate == null
                                          ? 'No deadline'
                                          : DateFormat('EEE, MMM d')
                                                .format(selectedDueDate!),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: primaryCol,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      selectedDueDate == null
                                          ? 'Tap to choose a date'
                                          : DateFormat('y')
                                                .format(selectedDueDate!),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: mutedCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (selectedDueDate != null)
                            IconButton(
                              tooltip: 'Remove deadline',
                              onPressed: () {
                                setModalState(() {
                                  selectedDueDate = null;
                                });
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                color: mutedCol,
                                size: 20,
                              ),
                            )
                          else
                            Icon(Icons.chevron_right_rounded, color: mutedCol),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Optional Real-World Reward',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: primaryCol,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: rewardCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'e.g., Watch an episode or get a treat',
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
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          final title = titleCtrl.text.trim();
                          if (title.isEmpty) return;

                          final trimmedNotes = notesCtrl.text.trim();
                          final nextNotes = trimmedNotes.isEmpty
                              ? null
                              : trimmedNotes;

                          final trimmedReward = rewardCtrl.text.trim();
                          final nextReward = trimmedReward.isEmpty
                              ? null
                              : trimmedReward;

                          if (isEditing) {
                            final updated = existingQuest.copyWith(
                              title: title,
                              notes: nextNotes,
                              clearNotes: nextNotes == null,
                              difficulty: selectedDiff,
                              dueDate: selectedDueDate,
                              clearDueDate: selectedDueDate == null,
                              realWorldReward: nextReward,
                              clearRealWorldReward: nextReward == null,
                            );
                            setState(() {
                              _pendingQuestsById[updated.id] = updated;
                            });
                            widget.onEditQuest?.call(updated);
                          } else {
                            final created = QuestModel(
                              id: generateQuestUuid(),
                              title: title,
                              notes: nextNotes,
                              difficulty: selectedDiff,
                              dueDate: selectedDueDate,
                              realWorldReward: nextReward,
                            );
                            setState(() {
                              _pendingQuestsById[created.id] = created;
                            });
                            widget.onAddQuest(created);
                          }

                          Navigator.pop(ctx);
                        },
                        child: Text(isEditing ? 'Save Changes' : 'Add Quest'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ).then((_) {
      titleCtrl.dispose();
      notesCtrl.dispose();
      rewardCtrl.dispose();
    });
  }

  void _applyQuestStatusChange(
    QuestModel quest,
    QuestStatus nextStatus, {
    bool? rewardClaimed,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    final updated = quest.copyWith(
      status: nextStatus,
      rewardClaimed: rewardClaimed ?? _hasClaimedReward(quest),
      completedAt: completedAt,
      clearCompletedAt: clearCompletedAt,
    );

    setState(() {
      _pendingQuestsById[quest.id] = updated;
      if (updated.rewardClaimed) {
        _claimedRewardQuestIds.add(quest.id);
      }
    });

    if (nextStatus == QuestStatus.completed) {
      widget.onEditQuest?.call(updated);
    } else if (widget.onUndoCompleteQuest != null) {
      widget.onUndoCompleteQuest!(updated);
    } else {
      widget.onEditQuest?.call(updated);
    }
  }

  void _handleCheckboxToggled(QuestModel quest, bool? checked) {
    final nextChecked = checked == true;

    if (nextChecked) {
      if (_hasClaimedReward(quest)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Moved to Completed (rewards already claimed).'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        _applyQuestStatusChange(
          quest,
          QuestStatus.completed,
          rewardClaimed: true,
          completedAt: quest.completedAt ?? DateTime.now(),
        );
        return;
      }

      _promptCompleteWithJournal(quest);
    } else {
      final restoredStatus =
          (quest.dueDate != null &&
              DateUtils.dateOnly(quest.dueDate!)
                  .isBefore(DateUtils.dateOnly(DateTime.now())))
          ? QuestStatus.overdue
          : QuestStatus.active;

      _applyQuestStatusChange(quest, restoredStatus, clearCompletedAt: true);
    }
  }

  void _promptCompleteWithJournal(QuestModel quest) {
    final reflectionCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final fieldFill = isDark ? HatchiColors.darkSurface : Colors.white;
        final borderCol = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;
        final mutedCol = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;

        return AlertDialog(
          backgroundColor: isDark
              ? HatchiColors.darkSurfaceCard
              : HatchiColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Quest Complete! 🎉'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Completed: "${quest.title}"',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (quest.realWorldReward != null &&
                    quest.realWorldReward!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Real-World Reward: 🎁 ${quest.realWorldReward}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _accentGreen,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Optional Growth Journal Note:',
                  style: TextStyle(fontSize: 12.5, color: mutedCol),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 84,
                  width: double.infinity,
                  child: TextField(
                    controller: reflectionCtrl,
                    maxLines: 3,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'How did this session feel?',
                      filled: true,
                      fillColor: fieldFill,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!_hasClaimedReward(quest)) {
                  final claimedQuest = quest.copyWith(
                    status: QuestStatus.completed,
                    rewardClaimed: true,
                    completedAt: DateTime.now(),
                  );
                  setState(() {
                    _claimedRewardQuestIds.add(quest.id);
                    _pendingQuestsById[quest.id] = claimedQuest;
                  });
                  widget.onCompleteQuest(
                    claimedQuest,
                    reflection: reflectionCtrl.text.trim().isEmpty
                        ? null
                        : reflectionCtrl.text.trim(),
                  );
                }

                Navigator.pop(ctx);
              },
              child: const Text('Claim Rewards'),
            ),
          ],
        );
      },
    ).then((_) {
      reflectionCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final allQuests = _effectiveQuests;
    final totalQuests = allQuests.length;

    final activeQuests = allQuests
        .where((q) => q.status == QuestStatus.active)
        .toList();
    final overdueQuests = allQuests
        .where((q) => q.status == QuestStatus.overdue)
        .toList();
    final completedQuests = allQuests
        .where((q) => q.status == QuestStatus.completed)
        .toList();

    final progressValue = totalQuests == 0
        ? 0.0
        : (completedQuests.length / totalQuests).clamp(0.0, 1.0);

    final percentText = '${(progressValue * 100).round()}%';

    return DottedBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;
          final horizontalPad = isWide ? 36.0 : 16.0;
          final verticalPad = isWide ? 32.0 : 12.0;
          final maxContentWidth = isWide ? 1120.0 : 440.0;

          final leftColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPetBannerCard(),
              const SizedBox(height: 14),
              _buildTodayProgressCard(
                completed: completedQuests.length,
                total: totalQuests,
                progress: progressValue,
                percentText: percentText,
              ),
              if (isWide) ...[
                const SizedBox(height: 14),
                _buildWebBuddySummaryCard(),
              ],
            ],
          );

          final rightColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildQuestFilterBar(
                activeCount: activeQuests.length,
                overdueCount: overdueQuests.length,
                completedCount: completedQuests.length,
              ),
              const SizedBox(height: 14),
              _buildQuestsSection(
                activeQuests: activeQuests,
                overdueQuests: overdueQuests,
                completedQuests: completedQuests,
              ),
              const SizedBox(height: 16),
              _buildBottomActionButtons(isWide: isWide),
            ],
          );

          final bodyContent = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 18),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: leftColumn),
                      const SizedBox(width: 24),
                      Expanded(flex: 6, child: rightColumn),
                    ],
                  )
                else ...[
                  leftColumn,
                  const SizedBox(height: 20),
                  rightColumn,
                ],
              ],
            ),
          );

          if (!isWide) {
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: verticalPad,
              ),
              child: Center(
                child: SizedBox(width: maxContentWidth, child: bodyContent),
              ),
            );
          }

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - verticalPad * 2).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(child: bodyContent),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuestFilterBar({
    required int activeCount,
    required int overdueCount,
    required int completedCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _sageBg.withValues(alpha: _isDark ? 0.85 : 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Row(
        children: [
          Expanded(
            child: _filterStatPill(
              filter: _QuestFilter.active,
              label: 'Active',
              value: '$activeCount',
              color: _accentGreen,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _filterStatPill(
              filter: _QuestFilter.overdue,
              label: 'Overdue',
              value: '$overdueCount',
              color: _dangerText,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _filterStatPill(
              filter: _QuestFilter.completed,
              label: 'Completed',
              value: '$completedCount',
              color: _primaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterStatPill({
    required _QuestFilter filter,
    required String label,
    required String value,
    required Color color,
  }) {
    final isSelected = _selectedFilter == filter;

    return Material(
      color: isSelected ? _cardBg : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectFilter(filter),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? color : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                  color: isSelected ? _primaryText : _secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _formattedDateLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: _secondaryText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Hello, ${widget.username}!',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: _primaryText,
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _goldBadgeBg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded, size: 16, color: _goldBadgeText),
              const SizedBox(width: 4),
              Text(
                '${widget.pet.xp} EXP',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _goldBadgeText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWebBuddySummaryCard() {
    final pet = widget.pet;
    final neededXp = GameBalance.xpRequiredForLevel(pet.level);
    final xpRemaining = (neededXp - pet.xp).clamp(0, neededXp);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Buddy Snapshot',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: _primaryText,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _goldBadgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${widget.coins} Coins',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _goldBadgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${pet.personality} · $xpRemaining XP to Level ${pet.level + 1}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _secondaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPetBannerCard() {
    final pet = widget.pet;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _sageBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: _isDark ? 0.18 : 0.5,
              child: Image.asset(
                'assets/background.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 28),
                    Expanded(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _borderCol),
                          ),
                          child: Text(
                            '${pet.name} · Level ${pet.level}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _accentGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.star_border_rounded,
                      size: 22,
                      color: _isDark
                          ? HatchiColors.darkGold
                          : const Color(0xFF8AA87E),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildPetSpeechBubble(),
                const SizedBox(height: 12),
                BuddyAvatar(
                  species: pet.species,
                  stage: _effectiveStage,
                  health: pet.health,
                  mood: pet.mood,
                  size: 132,
                  showLilypad: true,
                ),
                const SizedBox(height: 10),
                _labeledBar(
                  leftLabel: 'HP',
                  rightLabel: '${pet.hp}/100',
                  value: pet.hp / 100,
                  fillColor: const Color(0xFFD96459),
                ),
                const SizedBox(height: 8),
                _labeledBar(
                  leftLabel: 'TRUST',
                  rightLabel: '${pet.bond}/100',
                  value: pet.bond / 100,
                  fillColor: const Color(0xFF2D8CFF),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _labeledBar({
    required String leftLabel,
    required String rightLabel,
    required double value,
    required Color fillColor,
  }) {
    final barLabelColor = _isDark ? HatchiColors.darkText : Colors.white;

    final barTrackColor = _isDark
        ? HatchiColors.darkSurface.withValues(alpha: 0.75)
        : Colors.white.withValues(alpha: 0.55);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              leftLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: barLabelColor,
                letterSpacing: 0.5,
              ),
            ),
            Text(
              rightLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: barLabelColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: barTrackColor,
            valueColor: AlwaysStoppedAnimation(fillColor),
          ),
        ),
      ],
    );
  }

  Widget _buildTodayProgressCard({
    required int completed,
    required int total,
    required double progress,
    required String percentText,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.16 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 24,
            color: _isDark ? HatchiColors.darkGold : const Color(0xFFD69E2E),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Today',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _primaryText,
                  ),
                ),
                Text(
                  '$completed / $total complete',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: _isDark
                        ? HatchiColors.darkSurface
                        : const Color(0xFFE8ECE9),
                    valueColor: AlwaysStoppedAnimation(_accentGreen),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text(
            percentText,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: _accentGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: color ?? _primaryText,
        ),
      ),
    );
  }

  Widget _emptyQuestCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderCol),
      ),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: _secondaryText),
        ),
      ),
    );
  }

  Widget _buildQuestsSection({
    required List<QuestModel> activeQuests,
    required List<QuestModel> overdueQuests,
    required List<QuestModel> completedQuests,
  }) {
    final showActiveSection =
        _selectedFilter == _QuestFilter.all ||
        _selectedFilter == _QuestFilter.active;
    final showOverdueSection =
        _selectedFilter == _QuestFilter.all ||
        _selectedFilter == _QuestFilter.overdue;
    final showCompletedSection =
        _selectedFilter == _QuestFilter.all ||
        _selectedFilter == _QuestFilter.completed;

    final visibleActive = _showAllActiveQuests
        ? activeQuests
        : activeQuests.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showActiveSection) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Active quests (${activeQuests.length})',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _primaryText,
                    ),
                  ),
                  if (_selectedFilter == _QuestFilter.all) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () =>
                          setState(() => _selectedFilter = _QuestFilter.active),
                      child: Text(
                        'Active only',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _secondaryText,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (activeQuests.length > 2)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _showAllActiveQuests = !_showAllActiveQuests;
                    });
                  },
                  child: Text(
                    _showAllActiveQuests ? 'Show less' : 'See all',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _accentGreen,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (visibleActive.isEmpty)
            _emptyQuestCard('No active quests — tap Add task to get started!')
          else
            ...visibleActive.map(_buildQuestCard),
        ],

        if (showOverdueSection) ...[
          if (showActiveSection) const SizedBox(height: 16),
          _buildSectionTitle(
            'Overdue (${overdueQuests.length})',
            color: _dangerText,
          ),
          const SizedBox(height: 8),
          if (overdueQuests.isEmpty)
            _emptyQuestCard('No overdue quests — you are right on track!')
          else
            ...overdueQuests.map(_buildQuestCard),
        ],

        if (showCompletedSection) ...[
          if (showActiveSection || showOverdueSection)
            const SizedBox(height: 16),
          _buildSectionTitle(
            'Completed (${completedQuests.length})',
            color: _primaryText,
          ),
          const SizedBox(height: 8),
          if (completedQuests.isEmpty)
            _emptyQuestCard('No completed quests yet.')
          else
            ...completedQuests.map(_buildQuestCard),
        ],
      ],
    );
  }

  Future<void> _confirmDeleteQuest(QuestModel quest) async {
    final shouldDelete = await showDialog<bool>(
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
          title: const Text('Delete task?'),
          content: Text(
            '"${quest.title}" will be removed from your task list.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete'),
              style: TextButton.styleFrom(
                foregroundColor: isDark
                    ? HatchiColors.darkRedText
                    : HatchiColors.hardRedText,
              ),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true) {
      setState(() {
        _claimedRewardQuestIds.remove(quest.id);
        _pendingQuestsById.remove(quest.id);
        _pendingDeletedQuestIds.add(quest.id);
      });
      widget.onDeleteQuest(quest);
    }
  }

  Widget _buildQuestCard(QuestModel q) {
    final isCompleted = q.status == QuestStatus.completed;
    final rewardsAlreadyClaimed = _hasClaimedReward(q);

    final xpReward = GameBalance.xpForDifficulty(
      q.difficulty,
      pomodoroVerified: q.pomodoroVerified == true,
    );

    final coinReward = GameBalance.coinsForDifficulty(
      q.difficulty,
      pomodoroVerified: q.pomodoroVerified == true,
    );

    final statusLabel = q.status == QuestStatus.overdue
        ? 'OVERDUE'
        : isCompleted
        ? (rewardsAlreadyClaimed ? 'COMPLETED · CLAIMED' : 'COMPLETED')
        : 'ACTIVE';

    final statusColor = q.status == QuestStatus.overdue
        ? _dangerText
        : _accentGreen;

    final durationSubtitle = q.difficulty == QuestDifficulty.hard
        ? '25 min focus'
        : q.difficulty == QuestDifficulty.medium
        ? '20 min'
        : '15 min';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted ? _accentGreen.withValues(alpha: 0.5) : _borderCol,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.14 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showEditQuestSheet(q),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Theme(
                data: Theme.of(context).copyWith(
                  checkboxTheme: CheckboxThemeData(
                    fillColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return _accentGreen;
                      }
                      return Colors.transparent;
                    }),
                    checkColor: WidgetStateProperty.all(
                      _isDark ? HatchiColors.darkBackground : Colors.white,
                    ),
                    side: BorderSide(color: _accentGreen, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                child: Checkbox(
                  value: isCompleted == true,
                  onChanged: (val) => _handleCheckboxToggled(q, val),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _primaryText,
                        decoration: isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (q.notes != null && q.notes!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        q.notes!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: _secondaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      durationSubtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.4,
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (q.dueDate != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Due ${DateFormat('MMM d, y').format(q.dueDate!)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: q.status == QuestStatus.overdue
                              ? _dangerText
                              : _accentGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (q.realWorldReward != null &&
                        q.realWorldReward!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '🎁 ${q.realWorldReward}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _goldBadgeBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: _goldBadgeText,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          rewardsAlreadyClaimed ? 'Claimed' : '+$xpReward XP',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _goldBadgeText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.monetization_on_rounded,
                          size: 13,
                          color: _goldBadgeText,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          rewardsAlreadyClaimed
                              ? '0 coins'
                              : '+$coinReward coins',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: _goldBadgeText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit task',
                onPressed: () => _showEditQuestSheet(q),
                icon: Icon(
                  Icons.edit_outlined,
                  color: _secondaryText,
                  size: 19,
                ),
              ),
              IconButton(
                tooltip: 'Delete task',
                onPressed: () => _confirmDeleteQuest(q),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: _secondaryText,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomActionButtons({required bool isWide}) {
    final checkedIn = widget.checkedInToday == true;

    final dailyCheckInBtn = ElevatedButton(
      onPressed: checkedIn ? null : _showDailyCheckInDialog,
      style: ElevatedButton.styleFrom(
        backgroundColor: checkedIn ? _sageBg : _accentGreen,
        foregroundColor: checkedIn
            ? _accentGreen
            : (_isDark ? HatchiColors.darkBackground : Colors.white),
        disabledBackgroundColor: _sageBg,
        disabledForegroundColor: _accentGreen,
        elevation: 0,
        side: BorderSide(color: _accentGreen, width: checkedIn ? 1.5 : 0),
      ),
      child: Text(
        checkedIn
            ? (isWide ? '✓ Checked in today' : '✓ Checked in')
            : 'Daily check-in',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    final addTaskBtn = OutlinedButton.icon(
      onPressed: _handleAddTaskFlow,
      icon: const Icon(Icons.add_rounded, size: 20),
      label: const Text('Add task'),
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(child: dailyCheckInBtn),
          const SizedBox(width: 12),
          Expanded(child: addTaskBtn),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: dailyCheckInBtn),
        const SizedBox(width: 10),
        Expanded(child: addTaskBtn),
      ],
    );
  }

  String generateQuestUuid() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }
}
