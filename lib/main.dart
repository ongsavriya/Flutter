import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/app_theme.dart';
import 'models/hatchi_models.dart';
import 'widgets/responsive_shell.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_flow.dart';
import 'screens/home_screen.dart';
import 'screens/focus_coop_screen.dart' show FocusCoopScreen;
import 'screens/store_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/profile_settings_screen.dart';
import 'widgets/buddy_artwork.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://fdhwtzwixojzlhzjpsub.supabase.co',
    publishableKey: 'sb_publishable_KcCrU-CqPJyX_-7JuxAGnw_HiDS8iKB',
  );

  runApp(const HatchiQuestApp());
}

// ============================================================
// MAIN APP
// ============================================================

class HatchiQuestApp extends StatefulWidget {
  const HatchiQuestApp({super.key});

  @override
  State<HatchiQuestApp> createState() => _HatchiQuestAppState();
}

class _HatchiQuestAppState extends State<HatchiQuestApp> {
  Future<void> _toggleDarkMode(bool value) async {
    themeModeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'is_dark_mode': value})
          .eq('id', user.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'HatchiQuest',
          debugShowCheckedModeBanner: false,

          // LIGHT THEME
          theme: HatchiTheme.lightTheme,

          // DARK THEME
          darkTheme: HatchiTheme.darkTheme,

          // CURRENT THEME
          themeMode: mode,

          home: AppCoordinator(
            isDarkMode: mode == ThemeMode.dark,
            onToggleDarkMode: (value) => unawaited(_toggleDarkMode(value)),
          ),
        );
      },
    );
  }
}

// ============================================================
// APP COORDINATOR
// ============================================================

class AppCoordinator extends StatefulWidget {
  final bool isDarkMode;
  final ValueChanged<bool> onToggleDarkMode;

  const AppCoordinator({
    super.key,
    required this.isDarkMode,
    required this.onToggleDarkMode,
  });

  @override
  State<AppCoordinator> createState() => _AppCoordinatorState();
}

class _AppCoordinatorState extends State<AppCoordinator> {
  static const String _retiredPetSpecies = 'cat';

  static const Map<String, String> _availablePetSpecies = {
    'capybud': 'Capybud',
    'skunkid': 'Skunkid',
    'quacklet': 'Quacklet',
  };

  Timer? _overdueTimer;

  bool _splashDone = false;
  bool _authenticated = false;

  int _tabIndex = 0;

  String _username = 'Adventurer';
  String _bio = '';

  int _coins = 250;
  final Map<String, int> _inventory = {'revival_potion': 1};
  String? _activeXpBooster;
  int _boosterUsesRemaining = 0;
  int _dailyXpEarned = 0;
  int _dailyCoinsEarned = 0;
  int _recoveryStreak = 0;
  bool _hasUnlockedPetChoice = false;
  bool _isPetAlive = true;
  bool _deathHandled = false;
  bool _memorialShown = false;
  bool _currentPetMemorialized = false;
  final Set<String> _ownedPetSpecies = {};
  final Set<String> _discoveredPetSpecies = {};
  final List<PetMemorial> _memorialPets = [];

  bool _recoveryHasPomodoro = false;

  bool _dailyReminders = true;
  bool _restDayMode = false;
  bool _buddySounds = false;
  DateTime? _lastCheckInAt;
  String? _lastCheckInMood;

  PetModel _pet = PetModel(
    name: 'Capybud',
    species: 'capybud',
    personality: 'Cozy Companion',
    level: 1,
    xp: 0,
    hp: 100,
    bond: 30,
    stage: 0,
  );

  Set<String> _parsePetSpeciesSet(dynamic value) {
    if (value is! List) return {};
    return value
        .map((species) => GameBalance.normalizeSpecies(species.toString()))
        .where((species) => species.isNotEmpty)
        .toSet();
  }

  List<PetMemorial> _parsePetMemorials(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType()
        .map(
          (memorial) =>
              PetMemorial.fromMap(Map<String, dynamic>.from(memorial)),
        )
        .toList();
  }

  DateTime? _parseStoredDateTime(dynamic value) {
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  bool _isSameCalendarDay(DateTime? date, DateTime other) {
    return date != null &&
        date.year == other.year &&
        date.month == other.month &&
        date.day == other.day;
  }

  bool get _checkedInToday =>
      _isSameCalendarDay(_lastCheckInAt, DateTime.now());

  void _showAppNotice(String message, {required IconData icon}) {
    if (!mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark
        ? HatchiColors.darkSurfaceCard
        : HatchiColors.surfaceCard;
    final textColor = isDark ? HatchiColors.darkText : HatchiColors.textDark;
    final iconColor = isDark
        ? HatchiColors.darkPrimaryGreen
        : HatchiColors.primaryGreen;
    final borderColor = isDark
        ? HatchiColors.darkBorder
        : HatchiColors.borderSubtle;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: cardColor,
          elevation: 5,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              Icon(icon, color: iconColor, size: 21),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  QuestModel? _activeLinkedHardQuest;

  final List<QuestModel> _quests = [
    QuestModel(
      id: '1',
      title: 'Daily review quests',
      difficulty: QuestDifficulty.easy,
    ),
    QuestModel(
      id: '2',
      title: 'Finish database schema',
      difficulty: QuestDifficulty.hard,
    ),
  ];

  final List<JournalEntry> _journal = [];

  @override
  void initState() {
    super.initState();

    unawaited(_loadUserProfile());

    _markPastDueQuests();
    _scheduleOverdueRefresh();
  }

  // ============================================================
  // PROFILE & QUESTS SUPABASE PERSISTENCE
  // ============================================================

  Future<void> _loadUserProfile({String? preferredPetSpecies}) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) return;

    Map<String, dynamic>? data;
    try {
      data = await client
          .from('profiles')
          .select(
            'username, bio, coins, is_dark_mode, last_check_in_at, '
            'last_check_in_mood, has_unlocked_pet_choice, '
            'is_pet_alive, pet_species, pet_stage, owned_pet_species, '
            'discovered_pet_species, pet_memorials, pet_memorialized',
          )
          .eq('id', user.id)
          .maybeSingle();
    } catch (error, stackTrace) {
      debugPrint('Failed to load full profile: $error\n$stackTrace');
      try {
        data = await client
            .from('profiles')
            .select('username, coins, pet_species, pet_stage, is_pet_alive')
            .eq('id', user.id)
            .maybeSingle();
      } catch (fallbackError, fallbackStackTrace) {
        debugPrint(
          'Failed to load fallback profile: $fallbackError\n'
          '$fallbackStackTrace',
        );
      }
    }

    Map<String, dynamic>? savedPet;
    try {
      savedPet = await client
          .from('pets')
          .select('species, level, xp, bond, hp, health_state, stage')
          .eq('user_id', user.id)
          .maybeSingle();
    } catch (error, stackTrace) {
      debugPrint('Failed to load active pet progression: $error\n$stackTrace');
    }

    if (!mounted) return;
    final loadedPetData = savedPet;
    final profileData = data;
    final loadedProfileSpecies = (profileData?['pet_species'] ?? '')
        .toString()
        .trim();
    final loadedPetSpecies = (loadedPetData?['species'] ?? '')
        .toString()
        .trim();
    final preferredSpecies = preferredPetSpecies?.trim() ?? '';
    final loadedSpecies = GameBalance.normalizeSpecies(
      preferredSpecies.isNotEmpty
          ? preferredSpecies
          : loadedProfileSpecies.isNotEmpty
          ? loadedProfileSpecies
          : loadedPetSpecies,
    );
    final loadedPetHp = (loadedPetData?['hp'] as num?)?.toInt();
    final loadedPetHealthState = (loadedPetData?['health_state'] ?? '')
        .toString()
        .toLowerCase();
    final loadedPetIsDead =
        (loadedPetHp != null && loadedPetHp <= 0) ||
        loadedPetHealthState == PetHealth.dead.name;

    if (profileData == null) {
      if (loadedPetData != null) {
        setState(() {
          if (loadedSpecies.isNotEmpty) _pet.species = loadedSpecies;
          _pet.level = (loadedPetData['level'] as num?)?.toInt() ?? _pet.level;
          _pet.xp = (loadedPetData['xp'] as num?)?.toInt() ?? _pet.xp;
          _pet.bond = (loadedPetData['bond'] as num?)?.toInt() ?? _pet.bond;
          _pet.hp = loadedPetHp ?? _pet.hp;
          _pet.stage = (loadedPetData['stage'] as num?)?.toInt() ?? _pet.stage;
          if (loadedPetIsDead) {
            _pet.health = PetHealth.dead;
            _pet.hp = 0;
            _isPetAlive = false;
            _hasUnlockedPetChoice = true;
          }
        });
        if (loadedPetIsDead && !_currentPetMemorialized) {
          _onPetDied();
        } else if (loadedPetIsDead) {
          _deathHandled = true;
        }
      }
      unawaited(_loadUserQuests(user.id));
      return;
    }

    final isDarkSaved =
        (profileData['is_dark_mode'] as bool?) ?? widget.isDarkMode;
    final loadedCoins = (profileData['coins'] as num?)?.toInt();
    final lastCheckInAt = _parseStoredDateTime(profileData['last_check_in_at']);
    themeModeNotifier.value = isDarkSaved ? ThemeMode.dark : ThemeMode.light;
    final loadedAlive =
        (profileData['is_pet_alive'] as bool?) ??
        (_pet.health != PetHealth.dead && _pet.hp > 0);
    final isPetAlive =
        loadedAlive &&
        !loadedPetIsDead &&
        _pet.health != PetHealth.dead &&
        _pet.hp > 0;
    final ownedSpecies = profileData.containsKey('owned_pet_species')
        ? _parsePetSpeciesSet(profileData['owned_pet_species'])
        : _ownedPetSpecies.toSet();
    final discoveredSpecies = _parsePetSpeciesSet(
      profileData.containsKey('discovered_pet_species')
          ? profileData['discovered_pet_species']
          : _discoveredPetSpecies.toList(),
    );
    final memorialPets = profileData.containsKey('pet_memorials')
        ? _parsePetMemorials(profileData['pet_memorials'])
        : List<PetMemorial>.of(_memorialPets);

    setState(() {
      final loadedName = (profileData['username'] ?? '').toString().trim();

      if (loadedName.isNotEmpty) {
        _username = loadedName;
      }

      _bio = (profileData['bio'] ?? _bio).toString();
      if (loadedCoins != null) {
        _coins = loadedCoins;
      }
      _lastCheckInAt = lastCheckInAt ?? _lastCheckInAt;
      _lastCheckInMood =
          profileData['last_check_in_mood'] as String? ?? _lastCheckInMood;
      if (loadedSpecies.isNotEmpty) {
        _pet.species = loadedSpecies;
      }
      if (loadedPetData != null) {
        _pet.level = (loadedPetData['level'] as num?)?.toInt() ?? _pet.level;
        _pet.xp = (loadedPetData['xp'] as num?)?.toInt() ?? _pet.xp;
        _pet.bond = (loadedPetData['bond'] as num?)?.toInt() ?? _pet.bond;
        _pet.hp = loadedPetHp ?? _pet.hp;
      }
      final loadedStage =
          (profileData['pet_stage'] as num?)?.toInt() ??
          (loadedPetData?['stage'] as num?)?.toInt();
      if (loadedStage != null) {
        _pet.stage = loadedStage;
      }
      _hasUnlockedPetChoice =
          (profileData['has_unlocked_pet_choice'] as bool?) ??
          _hasUnlockedPetChoice;
      _isPetAlive = isPetAlive;
      _currentPetMemorialized =
          (profileData['pet_memorialized'] as bool?) ?? _currentPetMemorialized;
      if (!isPetAlive) {
        _pet.health = PetHealth.dead;
        _pet.hp = 0;
      }
      _ownedPetSpecies
        ..clear()
        ..addAll(ownedSpecies);
      _discoveredPetSpecies
        ..clear()
        ..addAll(discoveredSpecies);
      _memorialPets
        ..clear()
        ..addAll(memorialPets);
      if (_pet.species.isNotEmpty) {
        final species = GameBalance.normalizeSpecies(_pet.species);
        _ownedPetSpecies.add(species);
        _discoveredPetSpecies.add(species);
      }
    });

    if (!isPetAlive) {
      if (_currentPetMemorialized) {
        _deathHandled = true;
        if (!_hasUnlockedPetChoice) {
          setState(() => _hasUnlockedPetChoice = true);
          unawaited(_persistPetLifecycle());
        }
      } else {
        _onPetDied();
      }
    }
    unawaited(_loadStoreInventory(user.id));
    unawaited(_loadUserQuests(user.id));
  }

  Future<void> _loadUserQuests(String userId) async {
    try {
      final rows = await Supabase.instance.client
          .from('quests')
          .select()
          .eq('user_id', userId)
          .order('due_at', ascending: true, nullsFirst: false);

      final today = DateUtils.dateOnly(DateTime.now());
      final newlyOverdueIds = <String>[];
      final loadedQuests = rows.map<QuestModel>((row) {
        final quest = QuestModel.fromMap(Map<String, dynamic>.from(row));
        if (quest.status == QuestStatus.active &&
            quest.dueDate != null &&
            DateUtils.dateOnly(quest.dueDate!).isBefore(today)) {
          quest.status = QuestStatus.overdue;
          if (quest.id.isNotEmpty) {
            newlyOverdueIds.add(quest.id);
          }
        }
        return quest;
      }).toList();

      if (!mounted) return;
      setState(() {
        _quests
          ..clear()
          ..addAll(loadedQuests);
      });

      if (newlyOverdueIds.isNotEmpty) {
        unawaited(
          Supabase.instance.client
              .from('quests')
              .update({'status': QuestStatus.overdue.name})
              .eq('user_id', userId)
              .inFilter('id', newlyOverdueIds),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to load quests from Supabase: $error\n$stackTrace');
    }
  }

  Future<void> _upsertQuestToSupabase(QuestModel quest) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await Supabase.instance.client
          .from('quests')
          .upsert(quest.toMap(userId: userId), onConflict: 'id');
    } catch (error, stackTrace) {
      debugPrint('Failed to save quest ${quest.id}: $error\n$stackTrace');
    }
  }

  Future<void> _persistQuestStatus(
    QuestModel quest, {
    required bool markClaimed,
  }) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      _showAppNotice(
        'Sign in to save quest changes.',
        icon: Icons.info_outline,
      );
      return;
    }

    final completedIso = quest.status == QuestStatus.completed
        ? (quest.completedAt ?? DateTime.now()).toUtc().toIso8601String()
        : null;

    final payload = <String, dynamic>{
      'status': quest.status.name,
      'completed_at': completedIso,
      if (markClaimed) ...{
        'reward_claimed': true,
        'reward_processed_at':
            completedIso ?? DateTime.now().toUtc().toIso8601String(),
      },
    };

    try {
      final updatedRows = await Supabase.instance.client
          .from('quests')
          .update(payload)
          .eq('id', quest.id)
          .eq('user_id', userId)
          .select();

      if (updatedRows.isEmpty) {
        await Supabase.instance.client
            .from('quests')
            .upsert(quest.toMap(userId: userId), onConflict: 'id');
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Failed to update quest status for ${quest.id}: $error\n$stackTrace',
      );
      _showAppNotice(
        'Could not save quest status: $error',
        icon: Icons.error_outline,
      );
    }
  }

  Future<void> _deleteQuestFromSupabase(QuestModel quest) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await Supabase.instance.client
          .from('quests')
          .delete()
          .eq('id', quest.id)
          .eq('user_id', userId);
    } catch (error, stackTrace) {
      debugPrint('Failed to delete quest ${quest.id}: $error\n$stackTrace');
    }
  }

  void _replaceQuestInState(QuestModel updatedQuest) {
    final index = _quests.indexWhere((q) => q.id == updatedQuest.id);
    if (index >= 0) {
      _quests[index] = updatedQuest;
    } else {
      _quests.add(updatedQuest);
    }
  }

  Future<void> _persistPetLifecycle() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await client
          .from('profiles')
          .update({
            'has_unlocked_pet_choice': _hasUnlockedPetChoice,
            'is_pet_alive': _isPetAlive,
            'pet_species': _pet.species,
            'pet_stage': _pet.stage,
            'owned_pet_species': _ownedPetSpecies.toList(),
            'discovered_pet_species': _discoveredPetSpecies.toList(),
            'pet_memorials': _memorialPets
                .map((memorial) => memorial.toMap())
                .toList(),
            'pet_memorialized': _currentPetMemorialized,
          })
          .eq('id', userId);
    } catch (error, stackTrace) {
      debugPrint(
        'Failed to sync pet lifecycle to profiles: $error\n$stackTrace',
      );
    }

    try {
      await client
          .from('pets')
          .update({
            'name': _pet.name,
            'species': _pet.species,
            'personality': _pet.personality,
            'level': _pet.level,
            'xp': _pet.xp,
            'hp': _pet.hp,
            'bond': _pet.bond,
            'health_state': _pet.health.name,
            'mood_state': _pet.mood.name,
            'stage': _pet.stage,
            'equipped_bg': _pet.equippedBg,
          })
          .eq('user_id', userId);
    } catch (error, stackTrace) {
      debugPrint('Failed to sync active pet: $error\n$stackTrace');
    }
  }

  Future<void> _loadStoreInventory(String userId) async {
    try {
      final rows = await Supabase.instance.client
          .from('inventory')
          .select('item_key, item_type, quantity')
          .eq('user_id', userId);
      final inventory = <String, int>{};

      for (final row in rows) {
        final itemKey = (row['item_key'] ?? '').toString();
        final itemType = (row['item_type'] ?? '').toString();
        final quantity = (row['quantity'] as num?)?.toInt() ?? 0;
        if (itemKey.isEmpty || quantity <= 0) continue;
        if (itemType == 'background' || itemType == 'outfit') continue;

        inventory[itemKey] = quantity;
      }

      if (rows.isEmpty) {
        inventory['revival_potion'] = _inventory['revival_potion'] ?? 1;
      }

      if (!mounted) return;
      setState(() {
        _inventory
          ..clear()
          ..addAll(inventory);
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load store inventory: $error\n$stackTrace');
    }
  }

  Future<bool> _saveInventoryQuantity(
    String itemKey,
    String itemType,
    int quantity,
  ) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return true;

    try {
      await Supabase.instance.client.from('inventory').upsert({
        'user_id': userId,
        'item_key': itemKey,
        'item_type': itemType,
        'quantity': quantity,
      }, onConflict: 'user_id,item_key');
      return true;
    } catch (error, stackTrace) {
      debugPrint('Failed to save inventory item $itemKey: $error\n$stackTrace');
      return false;
    }
  }

  Future<bool> _buyStoreItem(
    String itemKey,
    String itemName,
    int price,
    String type,
  ) async {
    if (price < 0 || _coins < price) return false;
    if (type == 'background' || type == 'outfit') return false;

    final quantity = _inventory[itemKey] ?? 0;
    if (type == 'shield' && quantity >= 3) return false;
    if (type == 'booster' && _activeXpBooster != null) return false;

    final nextQuantity = quantity + 1;
    if (!await _saveInventoryQuantity(itemKey, type, nextQuantity)) {
      return false;
    }

    if (!mounted) return false;
    setState(() {
      _coins -= price;
      _inventory[itemKey] = nextQuantity;
    });
    return true;
  }

  Future<bool> _useStoreItem(String itemKey) async {
    final quantity = _inventory[itemKey] ?? 0;
    if (quantity <= 0) return false;

    switch (itemKey) {
      case 'apple':
        if (_pet.health == PetHealth.dead || _pet.hp >= 100) return false;
        break;
      case 'herbal_remedy':
        if (_pet.health != PetHealth.sick) return false;
        break;
      case 'cozy_yarn':
        if (_pet.bond >= 100) return false;
        break;
      case 'revival_potion':
        if (_pet.health != PetHealth.dead) return false;
        break;
      case 'xp_spark':
      case 'focus_surge':
        if (_activeXpBooster != null) return false;
        break;
      default:
        return false;
    }

    final itemType = switch (itemKey) {
      'apple' => 'food',
      'herbal_remedy' => 'medicine',
      'cozy_yarn' => 'toy',
      'revival_potion' => 'potion',
      'xp_spark' || 'focus_surge' => 'booster',
      _ => '',
    };
    if (!await _saveInventoryQuantity(itemKey, itemType, quantity - 1)) {
      return false;
    }

    if (!mounted) return false;
    setState(() {
      _inventory[itemKey] = quantity - 1;
      switch (itemKey) {
        case 'apple':
          _pet.restoreHp(15);
          _pet.mood = PetMood.happy;
        case 'herbal_remedy':
          _pet.health = PetHealth.healthy;
          _pet.hp = 80;
        case 'cozy_yarn':
          _pet.increaseBond(15);
        case 'revival_potion':
          _pet.revive();
          _isPetAlive = true;
          _deathHandled = false;
          _currentPetMemorialized = false;
        case 'xp_spark':
          _activeXpBooster = itemKey;
          _boosterUsesRemaining = 1;
        case 'focus_surge':
          _activeXpBooster = itemKey;
          _boosterUsesRemaining = 3;
      }
    });
    if (itemType != 'booster') {
      unawaited(_persistPetLifecycle());
    }
    return true;
  }

  void _onPetDied() {
    if (_deathHandled) {
      _showPetMemorialIfNeeded();
      return;
    }

    _deathHandled = true;
    final rememberedSpecies = GameBalance.normalizeSpecies(_pet.species);
    final passedAt = DateTime.now();
    final levelStage = GameBalance.stageForLevel(_pet.level);
    final memorialStage = _pet.stage > levelStage ? _pet.stage : levelStage;
    final memorial = PetMemorial(
      id: 'memorial-${passedAt.microsecondsSinceEpoch}',
      name: _pet.name,
      species: _pet.species,
      highestStage: memorialStage.clamp(0, 2).toInt(),
      passedAt: passedAt,
      memoryNote: 'Remembered ${_pet.name}, a cherished companion.',
    );
    setState(() {
      _isPetAlive = false;
      _hasUnlockedPetChoice = true;
      _currentPetMemorialized = true;
      _pet.health = PetHealth.dead;
      _pet.hp = 0;
      if (rememberedSpecies.isNotEmpty) {
        _ownedPetSpecies.add(rememberedSpecies);
        _discoveredPetSpecies.add(rememberedSpecies);
      }
      _memorialPets.insert(0, memorial);
      _journal.insert(
        0,
        JournalEntry(
          id: memorial.id,
          questTitle: 'Pet Memorial',
          reflection: memorial.memoryNote,
          date: passedAt,
          emojiBadge: '🕊️',
        ),
      );
    });
    unawaited(_persistPetLifecycle());
    _showPetMemorialIfNeeded();
  }

  void _showPetMemorialIfNeeded() {
    if (_memorialShown || !mounted) return;
    _memorialShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_showPetMemorialDialog());
      }
    });
  }

  Future<void> _showPetMemorialDialog() async {
    final choosePet = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('A gentle farewell'),
        content: Text(
          '${_pet.name} will always be remembered in your Pet Journal. '
          'Your journey with a new buddy can begin whenever you are ready.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Remember them'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.favorite_rounded, size: 18),
            label: const Text('Meet a new buddy'),
          ),
        ],
      ),
    );
    if (choosePet == true && mounted) {
      await _showPetAdoptionDialog();
    }
  }

  Future<void> _showPetAdoptionDialog() async {
    if (!_hasUnlockedPetChoice) {
      _showAppNotice(
        'Your first buddy is special. Grow together to unlock adoption.',
        icon: Icons.favorite_rounded,
      );
      return;
    }

    final currentNormalizedSpecies = GameBalance.normalizeSpecies(_pet.species);
    final availableSpecies = <String>{
      ..._availablePetSpecies.keys,
      ..._ownedPetSpecies.where((species) => species != _retiredPetSpecies),
      currentNormalizedSpecies,
    }.where((species) => species != _retiredPetSpecies).toList()..sort();
    final selectedSpecies = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final textColor = isDark
            ? HatchiColors.darkText
            : HatchiColors.textDark;
        final mutedColor = isDark
            ? HatchiColors.darkTextMuted
            : HatchiColors.textMuted;
        final surfaceColor = isDark
            ? HatchiColors.darkSurfaceCard
            : HatchiColors.surfaceCard;
        final borderColor = isDark
            ? HatchiColors.darkBorder
            : HatchiColors.borderSubtle;

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 390,
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.82,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: borderColor, width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.1),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: isDark
                          ? HatchiColors.darkSageCard
                          : HatchiColors.sageCard,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.eco_rounded,
                      size: 31,
                      color: isDark
                          ? HatchiColors.darkPrimaryGreen
                          : HatchiColors.primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isPetAlive ? 'Choose a new buddy' : 'Adopt a new buddy',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isPetAlive
                        ? 'A tiny new friend, ready to grow with you.'
                        : 'Pick your little friend and start fresh!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mutedColor, height: 1.35),
                  ),
                  const SizedBox(height: 18),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: availableSpecies.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 9),
                      itemBuilder: (context, index) {
                        final species = availableSpecies[index];
                        final name =
                            _availablePetSpecies[species] ??
                            GameBalance.defaultNameForSpecies(species);
                        final isCurrent = species == currentNormalizedSpecies;

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => Navigator.pop(dialogContext, species),
                            child: Ink(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? HatchiColors.darkSurface
                                    : const Color(0xFFFFF8EE),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: borderColor.withValues(alpha: 0.8),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? HatchiColors.darkSageCard
                                          : const Color(0xFFE7F5E9),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: BuddyAvatar(
                                      species: species,
                                      stage: 0,
                                      size: 54,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isCurrent
                                              ? 'Your buddy'
                                              : 'Sprout stage · Level 1',
                                          style: TextStyle(
                                            color: mutedColor,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: mutedColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(
                      'Maybe later',
                      style: TextStyle(color: mutedColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selectedSpecies != null && mounted) {
      await _adoptPet(selectedSpecies);
    }
  }

  Future<void> _adoptPet(String species) async {
    final normalizedSpecies = GameBalance.normalizeSpecies(species);
    final allowedSpecies = {
      ..._availablePetSpecies.keys,
      ..._ownedPetSpecies.where(
        (ownedSpecies) => ownedSpecies != _retiredPetSpecies,
      ),
    };
    if (!_hasUnlockedPetChoice || !allowedSpecies.contains(normalizedSpecies)) {
      return;
    }

    final adoptedPet = PetModel(
      name:
          _availablePetSpecies[normalizedSpecies] ??
          GameBalance.defaultNameForSpecies(normalizedSpecies),
      species: normalizedSpecies,
      personality: _pet.personality,
      level: 1,
      xp: 0,
      hp: 100,
      bond: 30,
      health: PetHealth.healthy,
      mood: PetMood.happy,
      stage: 0,
      equippedBg: _pet.equippedBg,
    );

    setState(() {
      _pet = adoptedPet;
      _isPetAlive = true;
      _deathHandled = false;
      _memorialShown = false;
      _currentPetMemorialized = false;
      _ownedPetSpecies.add(normalizedSpecies);
      _discoveredPetSpecies.add(normalizedSpecies);
    });
    await _persistPetLifecycle();
    if (mounted) {
      _showAppNotice(
        '${adoptedPet.name} joined your adventure!',
        icon: Icons.pets_rounded,
      );
    }
  }

  Future<void> _updateBio(String newBio) async {
    setState(() => _bio = newBio);

    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    await Supabase.instance.client.from('profiles').upsert({
      'id': user.id,
      'username': _username,
      'bio': newBio,
      'is_dark_mode': themeModeNotifier.value == ThemeMode.dark,
    });
  }

  @override
  void dispose() {
    _overdueTimer?.cancel();
    super.dispose();
  }

  // ============================================================
  // QUEST MANAGEMENT
  // ============================================================

  void _markPastDueQuests() {
    final today = DateUtils.dateOnly(DateTime.now());
    final newlyOverdueIds = <String>[];
    var changed = false;

    for (final quest in _quests) {
      final dueDate = quest.dueDate;

      if (quest.status == QuestStatus.active &&
          dueDate != null &&
          DateUtils.dateOnly(dueDate).isBefore(today)) {
        quest.status = QuestStatus.overdue;
        changed = true;
        if (quest.id.isNotEmpty) {
          newlyOverdueIds.add(quest.id);
        }
      }
    }

    if (changed && mounted) {
      setState(() {});
    }

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null && newlyOverdueIds.isNotEmpty) {
      unawaited(
        Supabase.instance.client
            .from('quests')
            .update({'status': QuestStatus.overdue.name})
            .eq('user_id', userId)
            .inFilter('id', newlyOverdueIds),
      );
    }
  }

  void _scheduleOverdueRefresh() {
    final now = DateTime.now();

    final nextMidnight = DateTime(now.year, now.month, now.day + 1);

    _overdueTimer = Timer(nextMidnight.difference(now), () {
      if (!mounted) return;

      _markPastDueQuests();

      _scheduleOverdueRefresh();
    });
  }

  void _setTabSafe(int idx) {
    if (idx == _tabIndex || !mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _tabIndex = idx);
      }
    });
  }

  // ============================================================
  // REWARDS
  // ============================================================

  void _grantRewards(int rawXp, int rawCoins, {bool consumeBooster = true}) {
    if (_pet.health == PetHealth.dead || _pet.hp <= 0) {
      _onPetDied();
    }

    final booster = consumeBooster && rawXp > 0 ? _activeXpBooster : null;
    final boostedXp = switch (booster) {
      'xp_spark' => rawXp * 2,
      'focus_surge' => (rawXp * 1.5).round(),
      _ => rawXp,
    };
    final int allowedXp = (GameBalance.dailyXpCap - _dailyXpEarned)
        .clamp(0, boostedXp)
        .toInt();

    final int allowedCoins = (GameBalance.dailyCoinCap - _dailyCoinsEarned)
        .clamp(0, rawCoins)
        .toInt();

    setState(() {
      _dailyXpEarned += allowedXp;
      _dailyCoinsEarned += allowedCoins;

      _coins += allowedCoins;
      _pet.xp += allowedXp;
      if (booster != null) {
        _boosterUsesRemaining -= 1;
        if (_boosterUsesRemaining <= 0) {
          _activeXpBooster = null;
          _boosterUsesRemaining = 0;
        }
      }

      _pet.mood = PetMood.happy;

      while (_pet.xp >= GameBalance.xpRequiredForLevel(_pet.level)) {
        _pet.xp -= GameBalance.xpRequiredForLevel(_pet.level);

        _pet.level += 1;

        _pet.stage = GameBalance.stageForLevel(_pet.level);
      }
    });
  }

  void _handleDailyCheckIn(String mood) {
    final now = DateTime.now();
    if (_isSameCalendarDay(_lastCheckInAt, now)) return;

    setState(() {
      _lastCheckInAt = now;
      _lastCheckInMood = mood;
      _coins += 3;
      _pet.addXp(5);
      _pet.increaseBond(5);
    });

    unawaited(_persistDailyCheckIn());
    _showAppNotice(
      'Check-in complete! +5 XP, +3 coins, +5 trust.',
      icon: Icons.eco_rounded,
    );
  }

  Future<void> _persistDailyCheckIn() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await client
          .from('profiles')
          .update({
            'coins': _coins,
            'last_check_in_at': _lastCheckInAt?.toUtc().toIso8601String(),
            'last_check_in_mood': _lastCheckInMood,
          })
          .eq('id', userId);
    } catch (error, stackTrace) {
      debugPrint('Failed to persist daily check-in: $error\n$stackTrace');
      try {
        await client
            .from('profiles')
            .update({'coins': _coins})
            .eq('id', userId);
      } catch (fallbackError, fallbackStackTrace) {
        debugPrint(
          'Failed to persist check-in coin balance fallback: '
          '$fallbackError\n$fallbackStackTrace',
        );
      }
    }

    await _persistPetLifecycle();
  }

  void _completeQuest(QuestModel quest, {String? reflection}) {
    final completedQuest = quest.copyWith(
      status: QuestStatus.completed,
      rewardClaimed: true,
      completedAt: quest.completedAt ?? DateTime.now(),
    );

    final xp = GameBalance.xpForDifficulty(
      completedQuest.difficulty,
      pomodoroVerified: completedQuest.pomodoroVerified,
    );

    final coins = GameBalance.coinsForDifficulty(
      completedQuest.difficulty,
      pomodoroVerified: completedQuest.pomodoroVerified,
    );
    var earnedRecoveryPotion = false;

    setState(() {
      _replaceQuestInState(completedQuest);

      _journal.insert(
        0,
        JournalEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          questTitle: completedQuest.title,
          reflection: reflection ?? '',
          date: DateTime.now(),
          emojiBadge: completedQuest.difficulty == QuestDifficulty.hard
              ? '🔥'
              : '✨',
        ),
      );

      if (_pet.health == PetHealth.dead || _recoveryStreak > 0) {
        _recoveryStreak += 1;

        if (completedQuest.pomodoroVerified) {
          _recoveryHasPomodoro = true;
        }

        if (_recoveryStreak >= 3 && _recoveryHasPomodoro) {
          _inventory['revival_potion'] =
              (_inventory['revival_potion'] ?? 0) + 1;
          earnedRecoveryPotion = true;

          _recoveryStreak = 0;
          _recoveryHasPomodoro = false;

          _grantRewards(20, 0, consumeBooster: false);

          _showAppNotice(
            'Recovery streak complete! +20 XP and a Revival Potion.',
            icon: Icons.auto_awesome_rounded,
          );
        }
      }
    });

    unawaited(_persistQuestStatus(completedQuest, markClaimed: true));

    if (earnedRecoveryPotion) {
      unawaited(
        _saveInventoryQuantity(
          'revival_potion',
          'potion',
          _inventory['revival_potion']!,
        ),
      );
    }

    _grantRewards(xp, coins);
  }

  // ============================================================
  // ACTIVE TAB
  // ============================================================

  Widget _buildActiveTabPage() {
    switch (_tabIndex) {
      // HOME
      case 0:
        return HomeScreen(
          key: const ValueKey('tab_home'),
          username: _username,
          pet: _pet,
          coins: _coins,
          isRestDay: _restDayMode,
          quests: _quests,
          checkedInToday: _checkedInToday,
          onDailyCheckIn: _handleDailyCheckIn,
          onDisableRestDay: () {
            setState(() => _restDayMode = false);
          },

          onAddQuest: (q) {
            setState(() => _replaceQuestInState(q));
            unawaited(_upsertQuestToSupabase(q));
          },

          onEditQuest: (q) {
            setState(() => _replaceQuestInState(q));
            unawaited(_upsertQuestToSupabase(q));
          },

          onUndoCompleteQuest: (q) {
            final restoredQuest = q.copyWith(
              completedAt: null,
              clearCompletedAt: true,
            );
            setState(() => _replaceQuestInState(restoredQuest));
            unawaited(_persistQuestStatus(restoredQuest, markClaimed: false));
          },

          onDeleteQuest: (q) {
            setState(() {
              _quests.removeWhere((item) => item.id == q.id);

              if (identical(_activeLinkedHardQuest, q)) {
                _activeLinkedHardQuest = null;
              }
            });
            unawaited(_deleteQuestFromSupabase(q));
          },

          onCompleteQuest: _completeQuest,

          onOpenFocusTimer: (hardQuest) {
            setState(() {
              _activeLinkedHardQuest = hardQuest;
              _tabIndex = 1;
            });
          },
        );

      // FOCUS COOP
      case 1:
        return FocusCoopScreen(
          key: ValueKey(
            'tab_focus_${Supabase.instance.client.auth.currentUser?.id ?? 'logged-out'}',
          ),
          username: _username,
          bio: _bio,
          pet: _pet,
          isPetAlive: _isPetAlive,
          hasUnlockedPetChoice: _hasUnlockedPetChoice,
          onAdoptPet: _showPetAdoptionDialog,
          linkedHardQuest: _activeLinkedHardQuest,

          onPomodoroCompleted: (xp, coins, completedHardQuest) {
            setState(() {
              _pet.bond = (_pet.bond + 10).clamp(0, 100).toInt();

              _recoveryHasPomodoro = true;

              if (completedHardQuest != null) {
                completedHardQuest.pomodoroVerified = true;

                _activeLinkedHardQuest = null;
              }
            });

            _grantRewards(xp, coins);
          },
        );

      // PROGRESS
      case 3:
        return ProgressScreen(
          key: const ValueKey('tab_progress'),
          quests: _quests,
          pet: _pet,
          coins: _coins,
        );

      // STORE
      case 2:
        return StoreScreen(
          key: const ValueKey('tab_store'),
          coins: _coins,
          pet: _pet,
          inventory: _inventory,
          activeXpBooster: _activeXpBooster,
          boosterUsesRemaining: _boosterUsesRemaining,
          onBuyWithCoins: _buyStoreItem,
          onUseItem: _useStoreItem,
        );

      // PROFILE AND SETTINGS
      default:
        return ProfileScreen(
          key: const ValueKey('tab_profile'),

          username: _username,
          bio: _bio,
          pet: _pet,
          quests: _quests,
          journalEntries: _journal,
          isPetAlive: _isPetAlive,
          hasUnlockedPetChoice: _hasUnlockedPetChoice,
          ownedSpecies: _ownedPetSpecies,
          discoveredSpecies: _discoveredPetSpecies,
          memorialPets: _memorialPets,
          onAdoptPet: _showPetAdoptionDialog,
          onPetDied: _onPetDied,

          recoveryStreak: _recoveryStreak,

          dailyReminders: _dailyReminders,
          restDayMode: _restDayMode,
          buddySounds: _buddySounds,

          // DARK MODE
          darkMode: widget.isDarkMode,
          onToggleDarkMode: widget.onToggleDarkMode,

          onToggleReminders: (v) {
            setState(() => _dailyReminders = v);
          },

          onToggleRestDay: (v) {
            setState(() => _restDayMode = v);
          },

          onToggleSounds: (v) {
            setState(() => _buddySounds = v);
          },

          onUsernameChanged: (newName) async {
            setState(() => _username = newName);

            final client = Supabase.instance.client;
            final uid = client.auth.currentUser?.id;

            if (uid != null) {
              try {
                await client
                    .from('profiles')
                    .update({'username': newName})
                    .eq('id', uid);
              } catch (e) {
                debugPrint('Failed to update username: $e');
              }
            }
          },

          onBioChanged: _updateBio,

          onLogout: () async {
            final client = Supabase.instance.client;
            final uid = client.auth.currentUser?.id;

            FocusCoopScreen.resetSessionState();

            // I-reset muna ang theme mode para hindi madala sa susunod na account
            themeModeNotifier.value = ThemeMode.light;

            if (uid != null) {
              try {
                await client
                    .from('profiles')
                    .update({
                      'is_online': false,
                      'is_focusing': false,
                      'current_room': null,
                    })
                    .eq('id', uid);
              } catch (e) {
                debugPrint('Logout offline update failed: $e');
              }
            }

            await client.auth.signOut();

            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  _tabIndex = 0;
                  _authenticated = false;
                  _hasUnlockedPetChoice = false;
                  _isPetAlive = true;
                  _deathHandled = false;
                  _memorialShown = false;
                  _currentPetMemorialized = false;
                  _ownedPetSpecies.clear();
                  _discoveredPetSpecies.clear();
                  _memorialPets.clear();
                  _journal.clear();
                  _quests.clear();
                });
              }
            });
          },
        );
    }
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // SPLASH SCREEN
    if (!_splashDone) {
      return KeyedSubtree(
        key: const ValueKey('phase_splash'),

        child: SplashLoadingScreen(
          onFinished: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() => _splashDone = true);
              }
            });
          },
        ),
      );
    }

    // ONBOARDING
    if (!_authenticated) {
      return KeyedSubtree(
        key: const ValueKey('phase_onboarding'),

        child: LoginAndOnboardingFlow(
          onCompleted: (newPet, username) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  _pet = newPet;
                  _username = username;
                  _tabIndex = 0;
                  _authenticated = true;
                  _hasUnlockedPetChoice = false;
                  _isPetAlive = newPet.health != PetHealth.dead;
                  _deathHandled = false;
                  _memorialShown = false;
                  _currentPetMemorialized = false;
                  _ownedPetSpecies
                    ..clear()
                    ..add(GameBalance.normalizeSpecies(newPet.species));
                  _discoveredPetSpecies
                    ..clear()
                    ..add(GameBalance.normalizeSpecies(newPet.species));
                  _journal.insert(
                    0,
                    JournalEntry(
                      id: 'hatch-${DateTime.now().millisecondsSinceEpoch}',
                      questTitle: 'Pet Hatch',
                      reflection:
                          'Hatched ${newPet.name}, your ${newPet.species} companion!',
                      date: DateTime.now(),
                      emojiBadge: '✨',
                    ),
                  );
                });

                unawaited(
                  _loadUserProfile(preferredPetSpecies: newPet.species),
                );
              }
            });
          },
        ),
      );
    }

    // MAIN APPLICATION
    return ResponsiveMainShell(
      key: const ValueKey('phase_main_shell'),

      currentIndex: _tabIndex,
      onTabChanged: _setTabSafe,

      pet: _pet,
      coins: _coins,

      child: _buildActiveTabPage(),
    );
  }
}
