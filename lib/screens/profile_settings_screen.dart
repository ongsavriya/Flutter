import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../models/hatchi_models.dart';
import '../widgets/buddy_artwork.dart';
import '../widgets/dotted_background.dart';

class _PetJournalEntry {
  final String species;
  final String name;
  final bool isPremium;
  final Color cardTint;

  const _PetJournalEntry({
    required this.species,
    required this.name,
    required this.isPremium,
    required this.cardTint,
  });
}

class ProfileScreen extends StatefulWidget {
  final String username;
  final String bio;
  final PetModel pet;
  final List<QuestModel> quests;
  final List<JournalEntry> journalEntries;
  final bool isPetAlive;
  final bool hasUnlockedPetChoice;
  final int recoveryStreak;
  final List<PetMemorial> memorialPets;
  final bool dailyReminders;
  final bool restDayMode;
  final bool buddySounds;
  final bool darkMode;

  final Set<String>? ownedSpecies;
  final Set<String>? discoveredSpecies;

  final ValueChanged<bool> onToggleReminders;
  final ValueChanged<bool> onToggleRestDay;
  final ValueChanged<bool> onToggleSounds;
  final ValueChanged<bool> onToggleDarkMode;

  final ValueChanged<String>? onUsernameChanged;
  final ValueChanged<String>? onBioChanged;
  final VoidCallback onAdoptPet;
  final VoidCallback onPetDied;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.username,
    this.bio = '',
    required this.pet,
    required this.quests,
    required this.journalEntries,
    required this.isPetAlive,
    required this.hasUnlockedPetChoice,
    required this.recoveryStreak,
    this.memorialPets = const [],
    required this.dailyReminders,
    required this.restDayMode,
    required this.buddySounds,
    required this.darkMode,
    this.ownedSpecies,
    this.discoveredSpecies,
    required this.onToggleReminders,
    required this.onToggleRestDay,
    required this.onToggleSounds,
    required this.onToggleDarkMode,
    this.onUsernameChanged,
    this.onBioChanged,
    required this.onAdoptPet,
    required this.onPetDied,
    required this.onLogout,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const List<_PetJournalEntry> _journalCatalog = [
    _PetJournalEntry(
      species: 'dragon',
      name: 'Foxleaf',
      isPremium: true,
      cardTint: Color(0xFFE3F2D3),
    ),
    _PetJournalEntry(
      species: 'bunny',
      name: 'Gummyho',
      isPremium: true,
      cardTint: Color.fromARGB(255, 248, 226, 235),
    ),
    _PetJournalEntry(
      species: 'quacklet',
      name: 'Quacklet',
      isPremium: false,
      cardTint: Color(0xFFE3F2D3),
    ),
    _PetJournalEntry(
      species: 'skunkid',
      name: 'Skunkid',
      isPremium: false,
      cardTint: Color(0xFFE7EDE4),
    ),
    _PetJournalEntry(
      species: 'capybud',
      name: 'Capybud',
      isPremium: false,
      cardTint: Color(0xFFE7EDE4),
    ),
  ];

  bool _showingSettings = false;
  bool _showingJournal = false;
  int _journalFilterIndex = 0;

  late String _displayUsername;
  late String _displayBio;

  bool get _isDark => widget.darkMode;

  Color get _surface => _isDark ? const Color(0xFF242C27) : Colors.white;

  Color get _text => _isDark ? const Color(0xFFF1F5EF) : HatchiColors.textDark;

  Color get _muted =>
      _isDark ? const Color(0xFFB5C0B6) : HatchiColors.textMuted;

  Color get _border =>
      _isDark ? const Color(0xFF465349) : HatchiColors.borderSubtle;

  Color get _sage => _isDark ? const Color(0xFF344438) : HatchiColors.sageCard;

  Color get _softGreen =>
      _isDark ? const Color(0xFF354A39) : const Color(0xFFE3F2D3);

  Color get _iconAccent =>
      _isDark ? const Color(0xFFA8D5A2) : HatchiColors.primaryGreen;

  int get _effectiveStage {
    final byLevel = GameBalance.stageForLevel(widget.pet.level);
    return widget.pet.stage > byLevel ? widget.pet.stage : byLevel;
  }

  Set<String> get _resolvedOwnedSpecies {
    final active = GameBalance.normalizeSpecies(widget.pet.species);

    return {
      if (active.isNotEmpty) active,
      ...?widget.ownedSpecies?.map(GameBalance.normalizeSpecies),
      ...widget.memorialPets.map(
        (memorial) => GameBalance.normalizeSpecies(memorial.species),
      ),
    };
  }

  Set<String> get _resolvedDiscoveredSpecies {
    final owned = _resolvedOwnedSpecies;

    return {
      ...owned,
      'duck',
      'dragon',
      'bunny',
      ...?widget.discoveredSpecies?.map(GameBalance.normalizeSpecies),
      ...widget.memorialPets.map(
        (memorial) => GameBalance.normalizeSpecies(memorial.species),
      ),
    };
  }

  String _speciesDisplayName(String species) {
    final normalizedSpecies = GameBalance.normalizeSpecies(species);
    for (final entry in _journalCatalog) {
      if (entry.species == normalizedSpecies) return entry.name;
    }
    if (normalizedSpecies.isEmpty) return normalizedSpecies;
    return '${normalizedSpecies[0].toUpperCase()}${normalizedSpecies.substring(1)}';
  }

  @override
  void initState() {
    super.initState();
    _displayUsername = widget.username;
    _displayBio = widget.bio;
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.username != widget.username) {
      _displayUsername = widget.username;
    }

    if (oldWidget.bio != widget.bio) {
      _displayBio = widget.bio;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DottedBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;

          final maxContentWidth = _showingSettings
              ? (isWide ? 600.0 : 420.0)
              : (_showingJournal
                    ? (isWide ? 720.0 : 420.0)
                    : (isWide ? 1200.0 : 420.0));

          final verticalPad = isWide ? 28.0 : 16.0;

          final content = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: KeyedSubtree(
              key: ValueKey(
                _showingSettings
                    ? 'profile_settings'
                    : (_showingJournal ? 'profile_journal' : 'profile_main'),
              ),
              child: _showingSettings
                  ? _buildSettingsSubpage()
                  : (_showingJournal
                        ? _buildPetJournalSubpage(isWide: isWide)
                        : _buildProfileMain(isWide: isWide)),
            ),
          );

          return SingleChildScrollView(
            physics: (isWide || _showingJournal)
                ? const AlwaysScrollableScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 32 : 20,
              vertical: verticalPad,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - verticalPad * 2).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(child: content),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileMain({required bool isWide}) {
    final completedCount = widget.quests
        .where((q) => q.status == QuestStatus.completed)
        .length;

    final activeStage = _effectiveStage;

    final discoveredCount = _journalCatalog
        .where((e) => _resolvedDiscoveredSpecies.contains(e.species))
        .length;

    final headerBlock = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: _softGreen,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: BuddyAvatar(
                species: widget.pet.species,
                stage: activeStage,
                health: widget.isPetAlive ? widget.pet.health : PetHealth.dead,
                size: 62,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _displayUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: _text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        onPressed: _editProfile,
                        tooltip: 'Edit profile',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: _iconAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '• Adventurer (${widget.pet.personality})',
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
                if (_displayBio.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _displayBio,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _text,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final statsRow = Row(
      children: [
        Expanded(
          child: _statTile(
            Icons.assignment_turned_in_outlined,
            '$completedCount',
            'Quests',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            Icons.local_fire_department_outlined,
            '${widget.recoveryStreak}',
            'Streak',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            Icons.star_border_rounded,
            'Lv.${widget.pet.level}',
            'Level',
          ),
        ),
      ],
    );

    final buddyEvolutionCard = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your Buddy',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: _text,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _evolutionStageItem('Sprout', 0, activeStage >= 0),
              Icon(Icons.arrow_forward_rounded, color: _muted),
              _evolutionStageItem('Bloom', 1, activeStage >= 1),
              Icon(Icons.arrow_forward_rounded, color: _muted),
              _evolutionStageItem('Full Bloom', 2, activeStage >= 2),
            ],
          ),
        ),
      ],
    );

    final journalSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: _sage,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: () => setState(() => _showingJournal = true),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.menu_book_rounded, color: _iconAccent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pet Journal',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: _text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$discoveredCount / ${_journalCatalog.length} Buddies Discovered',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: _iconAccent),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (widget.journalEntries.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              'Complete a quest to record your first scrapbook memory!',
              style: TextStyle(color: _text),
            ),
          )
        else
          ...widget.journalEntries
              .take(2)
              .map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: _sage,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            entry.emojiBadge,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.questTitle,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.reflection.isEmpty
                                  ? 'Completed quest milestone!'
                                  : entry.reflection,
                              style: TextStyle(fontSize: 12.5, color: _muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ],
    );

    final petLifecyclePrompt =
        (!widget.isPetAlive || widget.hasUnlockedPetChoice)
        ? Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _sage,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Icon(
                  widget.isPetAlive
                      ? Icons.swap_horiz_rounded
                      : Icons.favorite_border_rounded,
                  color: _iconAccent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.isPetAlive
                        ? 'Choose a different buddy when you are ready.'
                        : 'Your buddy is remembered in the Pet Journal. Meet a new one?',
                    style: TextStyle(
                      color: _text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: widget.onAdoptPet,
                  child: Text(widget.isPetAlive ? 'Choose' : 'Adopt'),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Profile',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _text,
              ),
            ),
            SizedBox(
              width: 135,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _showingSettings = true),
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Settings'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerBlock,
                    petLifecyclePrompt,
                    const SizedBox(height: 14),
                    statsRow,
                    const SizedBox(height: 20),
                    buddyEvolutionCard,
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(flex: 5, child: journalSection),
            ],
          )
        else ...[
          headerBlock,
          petLifecyclePrompt,
          const SizedBox(height: 14),
          statsRow,
          const SizedBox(height: 20),
          buddyEvolutionCard,
          const SizedBox(height: 20),
          journalSection,
        ],
      ],
    );
  }

  Widget _statTile(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          const Icon(Icons.circle, color: Colors.transparent, size: 0),
          Icon(icon, color: _iconAccent, size: 22),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: _text,
            ),
          ),
          Text(label, style: TextStyle(fontSize: 12, color: _muted)),
        ],
      ),
    );
  }

  Widget _evolutionStageItem(String label, int stage, bool unlocked) {
    return Opacity(
      opacity: unlocked ? 1.0 : 0.4,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BuddyAvatar(
              species: widget.pet.species,
              stage: stage,
              size: 58,
              showLilypad: false,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _text,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsSubpage() {
    final hasOverdue = widget.quests.any(
      (q) => q.status == QuestStatus.overdue,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: _surface),
                icon: Icon(Icons.arrow_back_rounded, color: _iconAccent),
                onPressed: () => setState(() => _showingSettings = false),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: _text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // DARK MODE
        _settingsSwitchRow('Dark Mode', widget.darkMode, (enabled) {
          widget.onToggleDarkMode(enabled);
          setDarkMode(enabled);
        }, highlight: true),
        const SizedBox(height: 10),

        _settingsSwitchRow(
          'Daily reminders',
          widget.dailyReminders,
          widget.onToggleReminders,
          highlight: false,
        ),
        const SizedBox(height: 10),

        _settingsSwitchRow('Rest Day Mode', widget.restDayMode, (val) {
          if (val && hasOverdue) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Cannot activate Rest Day Mode retroactively while overdue quests exist.',
                ),
              ),
            );
            return;
          }
          widget.onToggleRestDay(val);
        }, highlight: true),
        const SizedBox(height: 10),

        _settingsSwitchRow(
          'Buddy sounds',
          widget.buddySounds,
          widget.onToggleSounds,
          highlight: false,
        ),
        const SizedBox(height: 14),

        if (kDebugMode) ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.onPetDied,
              icon: const Icon(Icons.bug_report_rounded),
              label: const Text('Debug: Kill Pet'),
            ),
          ),
          const SizedBox(height: 10),
        ],

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.onLogout,
            child: const Text('Log out'),
          ),
        ),
      ],
    );
  }

  Future<void> setDarkMode(bool enabled) async {
    themeModeNotifier.value = enabled ? ThemeMode.dark : ThemeMode.light;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'is_dark_mode': enabled})
          .eq('id', user.id);
    } catch (_) {}
  }

  Future<void> _editProfile() async {
    final nameCtrl = TextEditingController(text: _displayUsername);
    final bioCtrl = TextEditingController(text: _displayBio);

    final result = await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: _iconAccent.withValues(alpha: 0.35)),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _softGreen,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.favorite_rounded, color: _iconAccent, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Edit profile',
                    style: TextStyle(
                      color: _text,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'A little about you ✿',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(color: _text),
              decoration: InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                  color: _iconAccent,
                ),
                labelStyle: TextStyle(color: _muted),
                filled: true,
                fillColor: _softGreen.withValues(alpha: _isDark ? 0.38 : 0.55),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _border.withValues(alpha: 0.7)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _iconAccent, width: 1.6),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bioCtrl,
              maxLength: 100,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: _text),
              decoration: InputDecoration(
                labelText: 'Bio / What are you focusing on?',
                alignLabelWithHint: true,
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(bottom: 26),
                  child: Icon(Icons.auto_awesome_outlined, color: _iconAccent),
                ),
                labelStyle: TextStyle(color: _muted),
                hintText: 'e.g., Reviewing Flutter & studying 25m blocks',
                hintStyle: TextStyle(color: _muted),
                filled: true,
                fillColor: _softGreen.withValues(alpha: _isDark ? 0.38 : 0.55),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _border.withValues(alpha: 0.7)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _iconAccent, width: 1.6),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(
              foregroundColor: _muted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop({
              'username': nameCtrl.text.trim(),
              'bio': bioCtrl.text.trim(),
            }),
            style: ElevatedButton.styleFrom(
              backgroundColor: _iconAccent,
              foregroundColor: _isDark ? const Color(0xFF161E19) : Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    bioCtrl.dispose();

    if (!mounted || result == null) return;

    final newName = (result['username'] ?? '').trim();
    final newBio = (result['bio'] ?? '').trim();

    setState(() {
      if (newName.isNotEmpty) {
        _displayUsername = newName;
      }
      _displayBio = newBio;
    });

    if (newName.isNotEmpty) {
      widget.onUsernameChanged?.call(newName);
    }

    widget.onBioChanged?.call(newBio);
  }

  Widget _buildPetJournalSubpage({required bool isWide}) {
    final activeSpecies = widget.pet.species.trim().toLowerCase();
    final ownedSet = _resolvedOwnedSpecies;
    final discoveredSet = _resolvedDiscoveredSpecies;

    final totalCount = _journalCatalog.length;

    final ownedCount = _journalCatalog
        .where((item) => ownedSet.contains(item.species))
        .length;

    final discoveredCount = _journalCatalog
        .where((item) => discoveredSet.contains(item.species))
        .length;

    final premiumCount = _journalCatalog.where((item) => item.isPremium).length;

    final filteredItems = _journalCatalog.where((item) {
      if (_journalFilterIndex == 1) {
        return ownedSet.contains(item.species);
      }
      if (_journalFilterIndex == 2) {
        return item.isPremium;
      }
      return true;
    }).toList();

    final filterChips = [
      ('All $totalCount', 0),
      ('Owned $ownedCount', 1),
      ('Premium $premiumCount', 2),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _showingJournal = false),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _softGreen,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 16, color: _text),
                const SizedBox(width: 6),
                Text(
                  'Profile',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _text,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Pet Journal',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _text,
              ),
            ),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
              ),
              child: Icon(
                Icons.menu_book_rounded,
                color: _iconAccent,
                size: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _softGreen,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$discoveredCount / $totalCount discovered',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _text,
                    ),
                  ),
                  Text(
                    '$ownedCount owned',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: totalCount == 0
                      ? 0
                      : (discoveredCount / totalCount).clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: _surface,
                  valueColor: AlwaysStoppedAnimation(_iconAccent),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Row(
          children: List.generate(filterChips.length, (i) {
            final (label, index) = filterChips[i];
            final selected = _journalFilterIndex == index;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: i < filterChips.length - 1 ? 8 : 0,
                ),
                child: InkWell(
                  onTap: () => setState(() => _journalFilterIndex = index),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: selected ? _iconAccent : _surface,
                      borderRadius: BorderRadius.circular(14),
                      border: selected ? null : Border.all(color: _border),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? (_isDark ? const Color(0xFF161E19) : Colors.white)
                            : _muted,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filteredItems.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? 3 : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: isWide ? 0.9 : 0.82,
          ),
          itemBuilder: (context, index) {
            final entry = filteredItems[index];
            final isActiveBuddy = entry.species == activeSpecies;
            final isOwned = ownedSet.contains(entry.species);
            final isDiscovered = discoveredSet.contains(entry.species);

            return _buildJournalBuddyCard(
              entry: entry,
              isActiveBuddy: isActiveBuddy,
              isOwned: isOwned,
              isDiscovered: isDiscovered,
              isWide: isWide,
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Icon(Icons.local_florist_rounded, color: _iconAccent, size: 21),
            const SizedBox(width: 8),
            Text(
              'Pet Memorial',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.memorialPets.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDark
                  ? const Color(0xFF302C3B)
                  : const Color(0xFFF3EDF8),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isDark
                    ? const Color(0xFF514761)
                    : const Color(0xFFE7DDF0),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.nightlight_round,
                  color: _isDark
                      ? const Color(0xFFD4C2F3)
                      : const Color(0xFF8A6AB5),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No buddies to memorialize yet. Every companion will be remembered here.',
                    style: TextStyle(
                      color: _text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...widget.memorialPets.map(_buildPetMemorialCard),
      ],
    );
  }

  Widget _buildJournalBuddyCard({
    required _PetJournalEntry entry,
    required bool isActiveBuddy,
    required bool isOwned,
    required bool isDiscovered,
    required bool isWide,
  }) {
    final avatarSize = isWide ? 112.0 : 88.0;
    final displayName = isDiscovered
        ? (isActiveBuddy && widget.pet.name.trim().isNotEmpty
              ? widget.pet.name.trim()
              : entry.name)
        : '???';

    final statusText = isActiveBuddy
        ? (widget.isPetAlive ? 'Your buddy' : 'Remembered · choose a buddy')
        : !isDiscovered
        ? 'Undiscovered'
        : isOwned
        ? 'Owned'
        : (entry.isPremium ? 'Premium · Not owned' : 'Not owned');

    final statusColor = isActiveBuddy
        ? _iconAccent
        : (isDiscovered && entry.isPremium && !isOwned)
        ? (_isDark ? const Color(0xFFFFD978) : HatchiColors.goldDark)
        : _muted;

    final undiscoveredBg = _isDark
        ? const Color(0xFF2D3A30)
        : const Color(0xFFEAEFE6);

    final canOpenProfile = isOwned || isActiveBuddy;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canOpenProfile
            ? () => _showPetEvolutionShowcase(
                name: displayName,
                species: entry.species,
                status: isActiveBuddy
                    ? widget.isPetAlive
                          ? 'Active Buddy'
                          : 'Remembered Companion'
                    : 'Owned Companion',
                highestStage: isActiveBuddy ? _effectiveStage : 0,
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActiveBuddy ? _iconAccent : _border,
              width: isActiveBuddy ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: isDiscovered ? entry.cardTint : undiscoveredBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: isDiscovered
                        ? BuddyAvatar(
                            species: entry.species,
                            stage: isActiveBuddy ? _effectiveStage : 0,
                            size: avatarSize,
                            showLilypad: isActiveBuddy,
                          )
                        : ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Color(0xFFACB6A5),
                              BlendMode.srcIn,
                            ),
                            child: BuddyAvatar(
                              species: entry.species,
                              stage: 0,
                              size: avatarSize,
                              showLilypad: false,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDiscovered ? _text : _muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                statusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPetMemorialCard(PetMemorial memorial) {
    final cardBg = _isDark ? const Color(0xFF302C3B) : const Color(0xFFF3EDF8);
    final memorialAccent = _isDark
        ? const Color(0xFFD4C2F3)
        : const Color(0xFF8A6AB5);
    final reachedStage = memorial.highestStage.clamp(0, 2).toInt();
    final dateLabel = DateFormat('MMM d, yyyy').format(memorial.passedAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showPetEvolutionShowcase(
            name: memorial.name,
            species: memorial.species,
            status: 'Pet Memorial',
            highestStage: reachedStage,
            memoryNote: memorial.memoryNote,
            passedAt: memorial.passedAt,
          ),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: memorialAccent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: memorialAccent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.local_florist_rounded,
                    color: memorialAccent,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        memorial.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _text,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_speciesDisplayName(memorial.species)} · ${_stageNames[reachedStage]} reached',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 11.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        memorial.memoryNote.isEmpty
                            ? dateLabel
                            : '$dateLabel · ${memorial.memoryNote}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: memorialAccent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const List<String> _stageNames = ['Sprout', 'Bloom', 'Full Bloom'];

  Future<void> _showPetEvolutionShowcase({
    required String name,
    required String species,
    required String status,
    required int highestStage,
    String memoryNote = '',
    DateTime? passedAt,
  }) async {
    final reachedStage = highestStage.clamp(0, 2).toInt();
    final headerColors = _isDark
        ? [const Color(0xFF354438), const Color(0xFF39334C)]
        : [const Color(0xFFE2F2DC), const Color(0xFFEDE5F5)];
    final stageFill = _isDark
        ? const Color(0xFF2C352F)
        : const Color(0xFFF7FAF5);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _isDark ? 0.3 : 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(25),
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: headerColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: 2,
                            top: 0,
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              size: 25,
                              color: memorialAccentColor.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 38,
                            bottom: 1,
                            child: Icon(
                              Icons.eco_rounded,
                              size: 22,
                              color: _iconAccent.withValues(alpha: 0.65),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _text,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _speciesDisplayName(species),
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _surface.withValues(alpha: 0.84),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          color: _iconAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              BuddyAvatar(
                                species: species,
                                stage: reachedStage,
                                size: 76,
                                showLilypad: status == 'Active Buddy',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A little journey of growth',
                          style: TextStyle(
                            color: _text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: List.generate(3, (stage) {
                            final isReached = stage <= reachedStage;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: stage < 2 ? 7 : 0,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isReached ? _softGreen : stageFill,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isReached ? _iconAccent : _border,
                                      width: isReached ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Opacity(
                                        opacity: isReached ? 1 : 0.38,
                                        child: BuddyAvatar(
                                          species: species,
                                          stage: stage,
                                          size: 58,
                                          showLilypad: isReached,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        _stageNames[stage],
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        style: TextStyle(
                                          color: isReached ? _text : _muted,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Icon(
                                        isReached
                                            ? Icons.check_circle_rounded
                                            : Icons.lock_outline_rounded,
                                        size: 15,
                                        color: isReached ? _iconAccent : _muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        if (memoryNote.isNotEmpty || passedAt != null) ...[
                          const SizedBox(height: 13),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _isDark
                                  ? const Color(0xFF302C3B)
                                  : const Color(0xFFF3EDF8),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Text(
                              [
                                if (passedAt != null)
                                  DateFormat('MMMM d, yyyy').format(passedAt),
                                if (memoryNote.isNotEmpty) memoryNote,
                              ].join(' · '),
                              style: TextStyle(
                                color: _text,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Close'),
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
    );
  }

  Color get memorialAccentColor =>
      _isDark ? const Color(0xFFD4C2F3) : const Color(0xFF8A6AB5);

  Widget _settingsSwitchRow(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    required bool highlight,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? _sage : _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: _text,
              ),
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: _isDark
                ? const Color(0xFF536B57)
                : const Color(0xFFDCEBD8),
            thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
              if (states.contains(WidgetState.selected)) {
                return _isDark
                    ? const Color(0xFFA8D5A2)
                    : HatchiColors.primaryGreen;
              }
              return null;
            }),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
