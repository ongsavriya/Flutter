import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/hatchi_models.dart';
import '../theme/app_theme.dart';
import '../widgets/dotted_background.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({
    super.key,
    required this.quests,
    required this.pet,
    required this.coins,
  });

  final List<QuestModel> quests;
  final PetModel pet;
  final int coins;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _section = 0;
  int _currentLoginStreak = 0;
  int _longestLoginStreak = 0;
  List<Map<String, dynamic>> _achievements = const [];
  Object? _loadError;
  bool _loading = true;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _cardColor =>
      _isDark ? HatchiColors.darkSurfaceCard : HatchiColors.surfaceCard;

  Color get _primaryTextColor =>
      _isDark ? HatchiColors.darkText : HatchiColors.textDark;

  Color get _secondaryTextColor =>
      _isDark ? HatchiColors.darkTextMuted : HatchiColors.textMuted;

  Color get _borderColor =>
      _isDark ? HatchiColors.darkBorder : HatchiColors.borderSubtle;

  @override
  void initState() {
    super.initState();
    _loadProgressData();
  }

  Future<void> _loadProgressData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) throw StateError('Sign in to load progress.');

      await client.rpc('claim_progress_daily_login');
      final results = await Future.wait<dynamic>([
        client
            .from('progress_user_streaks')
            .select('current_streak, longest_streak')
            .eq('user_id', user.id)
            .maybeSingle(),
        client
            .from('progress_achievements')
            .select(
              'code, name, description, category, target_value, is_active',
            )
            .eq('is_active', true)
            .order('category')
            .order('target_value'),
      ]);

      final streak = results[0] as Map<String, dynamic>?;
      final rows = (results[1] as List<dynamic>)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _currentLoginStreak = (streak?['current_streak'] as num?)?.toInt() ?? 0;
        _longestLoginStreak = (streak?['longest_streak'] as num?)?.toInt() ?? 0;
        _achievements = rows;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.quests
        .where((quest) => quest.status == QuestStatus.completed)
        .length;
    final overdue = widget.quests
        .where((quest) => quest.status == QuestStatus.overdue)
        .length;
    final focusCompletions = widget.quests
        .where(
          (quest) =>
              quest.status == QuestStatus.completed && quest.pomodoroVerified,
        )
        .length;
    final total = widget.quests.length;
    final completionRate = total == 0 ? 0 : (completed / total * 100).round();
    final xpForLevel = GameBalance.xpRequiredForLevel(widget.pet.level);
    return DottedBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 700;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 32 : 18,
              vertical: 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color:
                                (_isDark
                                        ? HatchiColors.darkPrimaryGreen
                                        : HatchiColors.primaryGreen)
                                    .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: _isDark
                                ? HatchiColors.darkPrimaryGreen
                                : HatchiColors.primaryGreen,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Progress',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: _primaryTextColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Little steps, big adventures!',
                                style: TextStyle(color: _secondaryTextColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          label: Text('Statistics'),
                          icon: Icon(Icons.bar_chart_rounded),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text('Achievements'),
                          icon: Icon(Icons.emoji_events_outlined),
                        ),
                      ],
                      selected: {_section},
                      onSelectionChanged: (selection) =>
                          setState(() => _section = selection.first),
                      style: SegmentedButton.styleFrom(
                        backgroundColor: _cardColor,
                        foregroundColor: _primaryTextColor,
                        selectedBackgroundColor: _isDark
                            ? HatchiColors.darkPrimaryGreen
                            : HatchiColors.primaryGreen,
                        selectedForegroundColor: _isDark
                            ? HatchiColors.darkBackground
                            : Colors.white,
                        side: BorderSide(color: _borderColor),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_section == 0)
                      _statistics(
                        wide: wide,
                        completed: completed,
                        overdue: overdue,
                        total: total,
                        completionRate: completionRate,
                        focusCompletions: focusCompletions,
                        xpForLevel: xpForLevel,
                      )
                    else
                      _achievementList(
                        completed: completed,
                        focusCompletions: focusCompletions,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statistics({
    required bool wide,
    required int completed,
    required int overdue,
    required int total,
    required int completionRate,
    required int focusCompletions,
    required int xpForLevel,
  }) {
    final cards = [
      _stat('Coins', '${widget.coins}', Icons.monetization_on_outlined),
      _stat(
        'Login streak',
        _days(_currentLoginStreak),
        Icons.local_fire_department_rounded,
      ),
      _stat('Buddy level', '${widget.pet.level}', Icons.pets_rounded),
      _stat('Total quests', '$total', Icons.list_alt_rounded),
      _stat('Completed', '$completed', Icons.check_circle_outline_rounded),
      _stat('Overdue', '$overdue', Icons.schedule_rounded),
      _stat(
        'Completion rate',
        '$completionRate%',
        Icons.pie_chart_outline_rounded,
      ),
      _stat(
        'Best streak',
        _days(_longestLoginStreak),
        Icons.emoji_events_outlined,
      ),
      _stat(
        'XP this level',
        '${widget.pet.xp} / $xpForLevel',
        Icons.star_outline_rounded,
      ),
      _stat('Focus quests', '$focusCompletions', Icons.timer_outlined),
    ];

    return Column(
      children: [
        if (_loading)
          const LinearProgressIndicator(minHeight: 2)
        else if (_loadError != null)
          _loadMessage(
            'Could not load the daily streak or achievements. Run progress_tab.sql in Supabase.',
          ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: wide ? 3 : 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: wide ? 2.4 : 1.55,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cards,
        ),
      ],
    );
  }

  String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

  Widget _stat(String label, String value, IconData icon) {
    final accent = switch (label) {
      'Total quests' => const Color(0xFF4F8DF7),
      'Completed' => const Color(0xFF24A878),
      'Overdue' => const Color(0xFFEF6A73),
      'Completion rate' => const Color(0xFF9B68D8),
      'Login streak' => const Color(0xFFFF824F),
      'Best streak' => const Color(0xFFE8AE32),
      'Buddy level' => const Color(0xFF31A9B7),
      'XP this level' => const Color(0xFFDC76A8),
      'Coins' => const Color(0xFFC79524),
      _ => const Color(0xFF6378D8),
    };

    return Card(
      elevation: 3,
      color: _cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accent, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _secondaryTextColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _achievementList({
    required int completed,
    required int focusCompletions,
  }) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_loadError != null) {
      return Column(
        children: [
          _loadMessage(
            'Achievement milestones could not load. Run progress_tab.sql in Supabase.',
          ),
          TextButton.icon(
            onPressed: _loadProgressData,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      );
    }
    if (_achievements.isEmpty) {
      return _loadMessage('No achievements are configured yet.');
    }

    return Column(
      children: _achievements.map((achievement) {
        final category = achievement['category'].toString();
        final target = (achievement['target_value'] as num).toInt();
        final accent = switch (category) {
          'quests' => const Color(0xFF218C63),
          'level' => const Color(0xFF3977D5),
          'evolution' => const Color(0xFF8950C9),
          'streak' => const Color.fromARGB(255, 212, 83, 54),
          'focus' => const Color.fromARGB(255, 202, 129, 18),
          _ => const Color(0xFF3977D5),
        };
        final progress = _achievementProgress(
          category,
          completed: completed,
          focusCompletions: focusCompletions,
        ).clamp(0, target);
        final unlocked = progress >= target;

        return Card(
          elevation: unlocked ? 5 : 3,
          color: Color.alphaBlend(
            accent.withValues(alpha: unlocked ? 0.20 : 0.12),
            _cardColor,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: accent.withValues(alpha: unlocked ? 0.8 : 0.45),
              width: unlocked ? 2 : 1,
            ),
          ),
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              radius: 22,
              backgroundColor: unlocked
                  ? accent.withValues(alpha: 0.25)
                  : accent.withValues(alpha: 0.16),
              child: Icon(
                unlocked
                    ? Icons.emoji_events_rounded
                    : Icons.lock_outline_rounded,
                color: accent,
              ),
            ),
            title: Text(
              achievement['name'].toString(),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: _primaryTextColor,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement['description'].toString(),
                  style: TextStyle(color: _secondaryTextColor),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: target == 0 ? 0 : progress / target,
                    backgroundColor: accent.withValues(alpha: 0.18),
                    color: accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  unlocked ? 'Unlocked' : '$progress / $target',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  int _achievementProgress(
    String category, {
    required int completed,
    required int focusCompletions,
  }) {
    switch (category) {
      case 'quests':
        return completed;
      case 'level':
        return widget.pet.level;
      case 'evolution':
        return widget.pet.stage;
      case 'streak':
        return _currentLoginStreak;
      case 'focus':
        return focusCompletions;
      default:
        return 0;
    }
  }

  Widget _loadMessage(String text) => Padding(
    padding: const EdgeInsets.all(24),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
      ),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: _secondaryTextColor),
        ),
      ),
    ),
  );
}
