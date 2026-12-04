import 'package:flutter/material.dart';

import '../models/hatchi_models.dart';
import '../theme/app_theme.dart';
import '../widgets/dotted_background.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    required this.coins,
    required this.pet,
    required this.inventory,
    required this.activeXpBooster,
    required this.boosterUsesRemaining,
    required this.onBuyWithCoins,
    required this.onUseItem,
  });

  final int coins;
  final PetModel pet;
  final Map<String, int> inventory;
  final String? activeXpBooster;
  final int boosterUsesRemaining;

  final Future<bool> Function(
    String itemKey,
    String itemName,
    int price,
    String type,
  )
  onBuyWithCoins;

  final Future<bool> Function(String itemKey) onUseItem;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  bool _busy = false;
  String? _busyKey;
  String _category = 'All';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _backgroundColor =>
      _isDark ? HatchiColors.darkBackground : const Color(0xFFFAF6EE);

  Color get _cardColor => _isDark ? HatchiColors.darkSurfaceCard : Colors.white;

  Color get _sageColor =>
      _isDark ? HatchiColors.darkSageCard : const Color(0xFFE5F2E8);

  Color get _accentColor =>
      _isDark ? HatchiColors.darkPrimaryGreen : const Color(0xFF1D7D47);

  Color get _primaryTextColor =>
      _isDark ? HatchiColors.darkText : const Color(0xFF1C2420);

  Color get _secondaryTextColor =>
      _isDark ? HatchiColors.darkTextMuted : const Color(0xFF6B7570);

  Color get _borderColor =>
      _isDark ? HatchiColors.darkBorder : const Color(0xFFE6E2D8);

  Color get _priceBackground =>
      _isDark ? const Color(0xFF574B2F) : const Color(0xFFFDF0CA);

  Color get _priceForeground =>
      _isDark ? HatchiColors.darkGoldText : const Color(0xFF8A6818);

  Color _previewColor(int index, _StoreItem item) {
    if (_isDark) {
      return item.category == 'Cosmetics'
          ? const Color(0xFF493F5D)
          : item.category == 'Boosters'
          ? const Color(0xFF3D4B63)
          : HatchiColors.darkSageCard;
    }

    const lightPalette = [
      Color(0xFFE4F4E7),
      Color(0xFFE4F4E7),
      Color(0xFFFCE4EC),
      Color(0xFFE3F1F2),
      Color(0xFFEDE8FB),
      Color(0xFFE4F4E7),
      Color(0xFFE4ECF9),
      Color(0xFFFCE4EC),
    ];

    return lightPalette[index % lightPalette.length];
  }

  late final List<_StoreItem> _items = [
    const _StoreItem(
      key: 'apple',
      name: 'Apple',
      description: 'Restores +15 HP',
      price: 20,
      type: 'food',
      category: 'Pet Care',
      emoji: '🍎',
    ),
    const _StoreItem(
      key: 'herbal_remedy',
      name: 'Herbal Remedy',
      description: 'Cures your buddy when sick',
      price: 45,
      type: 'medicine',
      category: 'Pet Care',
      emoji: '🌿',
    ),
    const _StoreItem(
      key: 'cozy_yarn',
      name: 'Cozy Yarn Ball',
      description: '+15 Bond Points',
      price: 35,
      type: 'toy',
      category: 'Pet Care',
      emoji: '🧶',
    ),
    const _StoreItem(
      key: 'revival_potion',
      name: 'Revival Potion',
      description: 'Brings a fainted buddy back to life',
      price: 150,
      type: 'potion',
      category: 'Pet Care',
      emoji: '🧪',
    ),
    const _StoreItem(
      key: 'xp_spark',
      name: 'XP Boost',
      description: 'Doubles XP earned on your next quest',
      price: 100,
      type: 'booster',
      category: 'Boosters',
      emoji: '⚡',
    ),
    const _StoreItem(
      key: 'focus_surge',
      name: 'Focus Surge',
      description: '+25% bonus XP on Pomodoro sessions',
      price: 110,
      type: 'booster',
      category: 'Boosters',
      emoji: '⏱️',
    ),
    const _StoreItem(
      key: 'streak_shield',
      name: 'Streak Shield',
      description: 'Protects your streak if you miss a day',
      price: 120,
      type: 'shield',
      category: 'Boosters',
      emoji: '🛡️',
    ),
    const _StoreItem(
      key: 'double_rewards',
      name: 'Double Rewards',
      description: '2x coins & XP for 24 hours',
      price: 180,
      type: 'booster',
      category: 'Boosters',
      emoji: '🌼',
    ),
  ];

  final List<String> _categories = ['All', 'Pet Care', 'Boosters', 'Owned'];

  int _quantity(_StoreItem item) {
    return widget.inventory[item.key] ?? 0;
  }

  bool _isEquipped(_StoreItem item) {
    if (item.type == 'background') {
      return widget.pet.equippedBg == item.name;
    }

    if (item.type == 'outfit') {
      return widget.pet.equippedHat == item.name;
    }

    return false;
  }

  List<_StoreItem> get _visibleItems {
    return _items.where((item) {
      if (_category == 'Owned') {
        return _quantity(item) > 0;
      }

      return _category == 'All' || item.category == _category;
    }).toList();
  }

  Future<void> _runAction(
    String key,
    Future<bool> Function() action,
    String successMessage,
  ) async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _busyKey = key;
    });

    try {
      final success = await action();

      if (!mounted) return;

      if (success) {
        _message(successMessage);
      } else {
        _message('Action failed. Please try again.');
      }
    } catch (error) {
      if (mounted) {
        _message('Something went wrong: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyKey = null;
        });
      }
    }
  }

  Future<void> _buy(_StoreItem item) async {
    if (item.type == 'shield' && _quantity(item) >= 3) {
      _message('You can only keep 3 Streak Shields.');
      return;
    }

    if (item.type == 'booster' && widget.activeXpBooster != null) {
      _message('Use your active XP booster first.');
      return;
    }

    if (widget.coins < item.price) {
      _message('Not enough coins.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _cardColor,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: _borderColor),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _sageColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(item.emoji, style: const TextStyle(fontSize: 23)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'A little treat?',
                  style: TextStyle(
                    color: _primaryTextColor,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Add ${item.name} to your buddy’s collection for ${item.price} coins?',
            style: TextStyle(color: _secondaryTextColor, height: 1.4),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              child: const Text('Purchase'),
            ),
            const SizedBox(width: 14),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: _primaryTextColor,
                side: BorderSide(color: _borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await _runAction(
      item.key,
      () => widget.onBuyWithCoins(item.key, item.name, item.price, item.type),
      '${item.name} purchased successfully!',
    );
  }

  Future<void> _use(_StoreItem item) async {
    final quantity = _quantity(item);

    if (quantity <= 0) {
      _message('You do not have this item.');
      return;
    }

    if (item.type == 'shield') {
      _message(
        'Streak Shield is used automatically if a missed day is detected.',
      );
      return;
    }

    if (item.type == 'booster' && widget.activeXpBooster != null) {
      _message('Another XP booster is already active.');
      return;
    }

    if (item.type == 'medicine' && widget.pet.health != PetHealth.sick) {
      _message('Your pet is not sick.');
      return;
    }

    if (item.type == 'potion' && widget.pet.health != PetHealth.dead) {
      _message('Your pet does not need revival.');
      return;
    }

    if (item.type == 'food' && widget.pet.hp >= 100) {
      _message('Your pet already has full HP.');
      return;
    }

    if (item.type == 'toy' && widget.pet.bond >= 100) {
      _message('Your pet bond is already full.');
      return;
    }

    await _runAction(
      item.key,
      () => widget.onUseItem(item.key),
      '${item.name} used successfully!',
    );
  }

  void _message(String message) {
    final isDark = _isDark;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              color: isDark ? HatchiColors.darkText : HatchiColors.textDark,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _cardColor,
          elevation: 4,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _borderColor),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final items = _visibleItems;

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: DottedBackground(
        backgroundColor: _backgroundColor,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            final hPad = isWide ? 48.0 : 20.0;
            final vPad = isWide ? 30.0 : 22.0;
            final availableWidth = (constraints.maxWidth - (hPad * 2)).clamp(
              260.0,
              1060.0,
            );
            const spacing = 16.0;
            final cols = constraints.maxWidth >= 1100
                ? 4
                : constraints.maxWidth >= 700
                ? 3
                : 2;
            final cardWidth = ((availableWidth - (spacing * (cols - 1))) / cols)
                .clamp(130.0, 250.0);

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - (vPad * 2)).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: availableWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeaderRow(),
                        const SizedBox(height: 22),
                        _buildCategoryTabs(),
                        const SizedBox(height: 26),
                        if (items.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: _cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Center(
                              child: Text(
                                'No items found. Try another category!',
                                style: TextStyle(color: _secondaryTextColor),
                              ),
                            ),
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.start,
                            spacing: spacing,
                            runSpacing: spacing,
                            children: List.generate(items.length, (index) {
                              return SizedBox(
                                width: cardWidth,
                                child: _itemCard(items[index], index),
                              );
                            }),
                          ),
                        if (widget.activeXpBooster != null) ...[
                          const SizedBox(height: 16),
                          _buildActiveBooster(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeaderRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Store',
                style: TextStyle(
                  color: _primaryTextColor,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cozy treats & helpful boosters for your buddy',
                style: TextStyle(
                  color: _secondaryTextColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: _priceBackground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isDark ? _borderColor : const Color(0xFFF2DFAC),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.monetization_on_rounded,
                color: _priceForeground,
                size: 18,
              ),
              const SizedBox(width: 7),
              Text(
                '${widget.coins} coins',
                style: TextStyle(
                  color: _priceForeground,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryTabs() {
    const categoryIcons = {
      'All': Icons.grid_view_rounded,
      'Pet Care': Icons.pets_rounded,
      'Boosters': Icons.bolt_rounded,
      'Owned': Icons.favorite_rounded,
    };

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 9,
      runSpacing: 9,
      children: _categories.map((category) {
        final selected = _category == category;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _category = category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? _sageColor : _cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? _accentColor.withValues(alpha: 0.45)
                      : _borderColor,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    categoryIcons[category],
                    size: 17,
                    color: selected ? _accentColor : _secondaryTextColor,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    category,
                    style: TextStyle(
                      color: selected ? _accentColor : _primaryTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActiveBooster() {
    final name = widget.activeXpBooster == 'xp_spark'
        ? 'XP Boost'
        : 'Focus Surge';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _sageColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          const Text('⚡', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$name active • ${widget.boosterUsesRemaining} '
              'activity(ies) remaining',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _primaryTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemCard(_StoreItem item, int index) {
    final quantity = _quantity(item);
    final equipped = _isEquipped(item);
    final processing = _busy && _busyKey == item.key;

    final canBuyMore =
        !(item.type == 'shield' && quantity >= 3) &&
        !(item.type == 'booster' && widget.activeXpBooster != null);

    String buyText;
    VoidCallback? buyAction;
    if (item.type == 'shield' && quantity >= 3) {
      buyText = 'Max (3)';
      buyAction = null;
    } else if (item.type == 'booster' && widget.activeXpBooster != null) {
      buyText = 'Active';
      buyAction = null;
    } else if (widget.coins < item.price) {
      buyText = 'Low coins';
      buyAction = null;
    } else {
      buyText = 'Buy';
      buyAction = canBuyMore ? () => _buy(item) : null;
    }

    String? secondaryText;
    VoidCallback? secondaryAction;
    if (quantity > 0) {
      secondaryText = 'Use';
      secondaryAction = () => _use(item);
    }

    final ownedLabel = equipped
        ? 'Equipped'
        : quantity > 0
        ? 'Owned: $quantity'
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.14 : 0.025),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 72,
            decoration: BoxDecoration(
              color: _previewColor(index, item),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Center(
              child: Text(item.emoji, style: const TextStyle(fontSize: 34)),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            item.name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _primaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.description,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              height: 1.15,
              fontSize: 12,
              color: _secondaryTextColor,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.monetization_on_rounded,
                color: _priceForeground,
                size: 14,
              ),
              const SizedBox(width: 2),
              Text(
                '${item.price} coins',
                style: TextStyle(
                  color: _priceForeground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (ownedLabel != null) ...[
                const SizedBox(width: 5),
                Text(
                  '• $ownedLabel',
                  style: TextStyle(
                    color: _secondaryTextColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 38,
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ElevatedButton(
                      onPressed: _busy ? null : buyAction,
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: buyAction == null
                            ? _sageColor
                            : _accentColor,
                        foregroundColor: buyAction == null
                            ? _secondaryTextColor
                            : Colors.white,
                        disabledBackgroundColor: _sageColor,
                        disabledForegroundColor: _secondaryTextColor,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: processing
                          ? const SizedBox(
                              height: 11,
                              width: 11,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              buyText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ),
                if (secondaryText != null) ...[
                  const SizedBox(width: 5),
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: OutlinedButton(
                      onPressed: _busy ? null : secondaryAction,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _primaryTextColor,
                        side: BorderSide(color: _borderColor),
                        backgroundColor: _cardColor,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        secondaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreItem {
  final String key;
  final String name;
  final String description;
  final int price;
  final String type;
  final String category;
  final String emoji;

  const _StoreItem({
    required this.key,
    required this.name,
    required this.description,
    required this.price,
    required this.type,
    required this.category,
    required this.emoji,
  });
}
