enum QuestDifficulty { easy, medium, hard }

enum QuestStatus { active, completed, overdue }

enum PetHealth { healthy, tired, sick, dead }

enum PetMood { happy, sad, angry }

class GameBalance {
  static const int dailyXpCap = 120;
  static const int dailyCoinCap = 60;

  static const int standalonePomodoroXp = 15;
  static const int standalonePomodoroCoins = 5;

  static int xpRequiredForLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;
    return 100 + ((safeLevel - 1) * 50);
  }

  static int stageForLevel(int level) {
    if (level >= 10) return 2;
    if (level >= 5) return 1;
    return 0;
  }

  static String normalizeSpecies(String species) {
    final normalized = species.trim().toLowerCase();
    return normalized == 'capy' ? 'capybud' : normalized;
  }

  static String defaultNameForSpecies(String species) {
    switch (normalizeSpecies(species)) {
      case 'skunkid':
      case 'skunk':
        return 'Skunkid';
      case 'quacklet':
      case 'duck':
        return 'Quacklet';
      default:
        return 'Capybud';
    }
  }

  static int xpForDifficulty(
    QuestDifficulty diff, {
    bool pomodoroVerified = false,
  }) {
    switch (diff) {
      case QuestDifficulty.easy:
        return 5;
      case QuestDifficulty.medium:
        return 10;
      case QuestDifficulty.hard:
        return pomodoroVerified ? 25 : 15;
    }
  }

  static int coinsForDifficulty(
    QuestDifficulty diff, {
    bool pomodoroVerified = false,
  }) {
    switch (diff) {
      case QuestDifficulty.easy:
        return 2;
      case QuestDifficulty.medium:
        return 5;
      case QuestDifficulty.hard:
        return pomodoroVerified ? 12 : 8;
    }
  }

  static const List<String> loadingTips = [
    'When you cheat the checklist, you also cheat yourself!',
    'Hard quests paired with a 25-min Pomodoro grant maximum XP & Coins.',
    'Need to revive your buddy? Complete 3 quests (including 1 Pomodoro) or use a Revival Potion.',
    'Scheduling a Rest Day in advance pauses HP decay—no guilt required!',
    "Your buddy's mood reacts to today's progress, even when HP is full.",
  ];

  static const Map<String, List<String>> personalityQuotes = {
    'Procrastinator': [
      'Five more minutes won’t hurt... right? Let’s do just one tiny quest.',
      'We totally have time later—but knocking out 1 quest now feels good too.',
      'Nap first, or 25-minute focus so we can guilt-free chill after?',
    ],
    'Cozy Companion': [
      'Small steps lead to the coziest adventures. Ready for one quest?',
      "Let's take it one leaf at a time today!",
      'A warm drink and a 25-minute focus session sound wonderful right now.',
    ],
    'Go-Getter': [
      "A clear checklist turns big goals into easy wins. Let's execute!",
      'Stay sharp! Every completed Pomodoro builds unstoppable momentum.',
      'Consistency beats intensity. Check off your top priority first!',
    ],
  };

  static List<String> quotesForPersonality(String personality) {
    return personalityQuotes[personality] ??
        personalityQuotes['Cozy Companion']!;
  }
}

class PetModel {
  String name;
  String species;
  String personality;
  int level;
  int xp;
  int hp;
  int bond;
  PetHealth health;
  PetMood mood;
  int stage;
  String equippedBg;
  String? equippedHat;

  PetModel({
    required this.name,
    this.species = 'quacklet',
    this.personality = 'Cozy Companion',
    this.level = 1,
    this.xp = 0,
    this.hp = 100,
    this.bond = 30,
    this.health = PetHealth.healthy,
    this.mood = PetMood.happy,
    this.stage = 0,
    this.equippedBg = 'Sunny Meadow',
    this.equippedHat,
  });

  void normalize() {
    level = level.clamp(1, 999999).toInt();
    xp = xp.clamp(0, 999999999).toInt();
    hp = hp.clamp(0, 100).toInt();
    bond = bond.clamp(0, 100).toInt();
    stage = GameBalance.stageForLevel(level);

    if (health == PetHealth.dead) {
      hp = 0;
    } else if (hp == 0) {
      health = PetHealth.dead;
    }
  }

  void addXp(int amount) {
    if (amount <= 0) return;

    xp += amount;

    while (xp >= GameBalance.xpRequiredForLevel(level)) {
      xp -= GameBalance.xpRequiredForLevel(level);
      level++;
    }

    stage = GameBalance.stageForLevel(level);
  }

  void restoreHp(int amount) {
    if (amount <= 0 || health == PetHealth.dead) return;

    hp = (hp + amount).clamp(0, 100).toInt();

    if (hp >= 50 && (health == PetHealth.tired || health == PetHealth.sick)) {
      health = PetHealth.healthy;
    }
  }

  void increaseBond(int amount) {
    if (amount <= 0) return;
    bond = (bond + amount).clamp(0, 100).toInt();
  }

  void revive({int restoredHp = 60}) {
    health = PetHealth.healthy;
    hp = restoredHp.clamp(1, 100).toInt();
    mood = PetMood.happy;
  }
}

class QuestModel {
  final String id;
  String title;
  String? notes;
  QuestDifficulty difficulty;
  QuestStatus status;
  bool pomodoroVerified;
  DateTime? dueDate;
  String? realWorldReward;
  bool rewardClaimed;
  DateTime? completedAt;

  QuestModel({
    required this.id,
    required this.title,
    this.notes,
    required this.difficulty,
    this.status = QuestStatus.active,
    this.pomodoroVerified = false,
    this.dueDate,
    this.realWorldReward,
    this.rewardClaimed = false,
    this.completedAt,
  });

  QuestModel copyWith({
    String? id,
    String? title,
    String? notes,
    bool clearNotes = false,
    QuestDifficulty? difficulty,
    QuestStatus? status,
    bool? pomodoroVerified,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? realWorldReward,
    bool clearRealWorldReward = false,
    bool? rewardClaimed,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return QuestModel(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      difficulty: difficulty ?? this.difficulty,
      status: status ?? this.status,
      pomodoroVerified: pomodoroVerified ?? this.pomodoroVerified,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      realWorldReward: clearRealWorldReward
          ? null
          : (realWorldReward ?? this.realWorldReward),
      rewardClaimed: rewardClaimed ?? this.rewardClaimed,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  factory QuestModel.fromMap(Map<String, dynamic> map) {
    final diffRaw = (map['difficulty'] ?? 'easy').toString().toLowerCase();
    final statusRaw = (map['status'] ?? 'active').toString().toLowerCase();

    final difficulty = QuestDifficulty.values.firstWhere(
      (d) => d.name == diffRaw,
      orElse: () => QuestDifficulty.easy,
    );

    final status = QuestStatus.values.firstWhere(
      (s) => s.name == statusRaw,
      orElse: () => QuestStatus.active,
    );

    // Supports your schema's `due_at` as well as fallback `due_date` / `dueDate`
    final rawDue = map['due_at'] ?? map['due_date'] ?? map['dueDate'];
    final parsedDue = rawDue == null
        ? null
        : (rawDue is DateTime ? rawDue : DateTime.tryParse(rawDue.toString()));

    final rawCompleted = map['completed_at'] ?? map['completedAt'];
    final parsedCompleted = rawCompleted == null
        ? null
        : (rawCompleted is DateTime
              ? rawCompleted
              : DateTime.tryParse(rawCompleted.toString()));

    final rawNotes = (map['notes'] ?? '').toString().trim();
    final rawReward = (map['real_world_reward'] ?? map['realWorldReward'] ?? '')
        .toString()
        .trim();

    return QuestModel(
      id: (map['id'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      notes: rawNotes.isEmpty ? null : rawNotes,
      difficulty: difficulty,
      status: status,
      pomodoroVerified:
          (map['pomodoro_verified'] ?? map['pomodoroVerified'] ?? false) ==
          true,
      dueDate: parsedDue?.toLocal(),
      realWorldReward: rawReward.isEmpty ? null : rawReward,
      rewardClaimed:
          (map['reward_claimed'] ??
              map['rewardClaimed'] ??
              (map['reward_processed_at'] != null) ??
              status == QuestStatus.completed) ==
          true,
      completedAt: parsedCompleted?.toLocal(),
    );
  }

  Map<String, dynamic> toMap({String? userId}) {
    final diffLabel = difficulty == QuestDifficulty.medium
        ? 'Medium'
        : difficulty == QuestDifficulty.hard
        ? 'Hard'
        : 'Easy';

    return {
      'id': id,
      if (userId != null) 'user_id': userId,
      'title': title,
      'notes': notes,
      'difficulty': diffLabel,
      'status': status.name,
      'pomodoro_verified': pomodoroVerified,
      'due_at': dueDate?.toUtc().toIso8601String(),
      'real_world_reward': realWorldReward,
      'reward_claimed': rewardClaimed,
      'completed_at': completedAt?.toUtc().toIso8601String(),
    };
  }
}

class JournalEntry {
  final String id;
  final String questTitle;
  final String reflection;
  final DateTime date;
  final String emojiBadge;

  JournalEntry({
    required this.id,
    required this.questTitle,
    required this.reflection,
    required this.date,
    this.emojiBadge = '🌱',
  });
}

class InventoryItem {
  final String itemKey;
  final String itemType;
  final int quantity;

  const InventoryItem({
    required this.itemKey,
    required this.itemType,
    required this.quantity,
  });

  bool get isConsumable => [
    'food',
    'medicine',
    'toy',
    'potion',
    'booster',
    'shield',
  ].contains(itemType);

  bool get isCosmetic => itemType == 'background' || itemType == 'outfit';
}

class StoreItemModel {
  final String itemKey;
  final String itemName;
  final String itemType;
  final int coinCost;
  final bool isAvailable;

  const StoreItemModel({
    required this.itemKey,
    required this.itemName,
    required this.itemType,
    required this.coinCost,
    this.isAvailable = true,
  });
}

class PetMemorial {
  final String id;
  final String name;
  final String species;
  final int highestStage;
  final DateTime passedAt;
  final String memoryNote;

  const PetMemorial({
    required this.id,
    required this.name,
    required this.species,
    required this.highestStage,
    required this.passedAt,
    this.memoryNote = '',
  });

  factory PetMemorial.fromMap(Map<String, dynamic> map) {
    return PetMemorial(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? 'Buddy').toString(),
      species: GameBalance.normalizeSpecies(
        (map['species'] ?? 'capybud').toString(),
      ),
      highestStage: ((map['highest_stage'] as num?)?.toInt() ?? 0)
          .clamp(0, 2)
          .toInt(),
      passedAt:
          DateTime.tryParse((map['passed_at'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      memoryNote: (map['memory_note'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'species': species,
    'highest_stage': highestStage,
    'passed_at': passedAt.toIso8601String(),
    'memory_note': memoryNote,
  };
}
