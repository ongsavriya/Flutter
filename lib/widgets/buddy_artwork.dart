import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/hatchi_models.dart';
import '../theme/app_theme.dart';

class ThreeEggsArtwork extends StatefulWidget {
  const ThreeEggsArtwork({super.key});

  @override
  State<ThreeEggsArtwork> createState() => _ThreeEggsArtworkState();
}

class _ThreeEggsArtworkState extends State<ThreeEggsArtwork>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width.clamp(280.0, 400.0);

    return SizedBox(
      width: width,
      height: width * 0.72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: width * 0.68,
            height: width * 0.68,
            decoration: const BoxDecoration(
              color: HatchiColors.warmCircle,
              shape: BoxShape.circle,
            ),
          ),
          Positioned(
            left: width * 0.06,
            top: width * 0.04,
            child: Container(
              width: width * 0.22,
              height: width * 0.22,
              decoration: BoxDecoration(
                color: const Color(0xFFB3D5A3).withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: width * 0.08,
            bottom: width * 0.08,
            child: Container(
              width: width * 0.18,
              height: width * 0.18,
              decoration: const BoxDecoration(
                color: Color(0xFFD5C5F0),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _eggItem(
                0.0,
                -0.22,
                const Color(0xFFAED19B),
                const Color(0xFF8FB47B),
                const Color(0xFF7B9F68),
              ),
              _eggItem(
                0.5,
                -0.18,
                const Color(0xFFF6D573),
                const Color(0xFFD6B24C),
                const Color(0xFFC19D3B),
              ),
              _eggItem(
                1.0,
                -0.22,
                const Color(0xFFCBB8EC),
                const Color(0xFFA58FD1),
                const Color(0xFF8A73B8),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _eggItem(
    double offset,
    double angle,
    Color main,
    Color shadow,
    Color crack,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _ctrl,
          builder: (context, child) {
            final dy = math.sin((_ctrl.value * math.pi) + offset) * 4.0;
            return Transform.translate(
              offset: Offset(0, dy),
              child: Transform.rotate(angle: angle, child: child),
            );
          },
          child: SizedBox(
            width: 74,
            height: 100,
            child: CustomPaint(
              size: const Size(74, 100),
              painter: _EggCustomPainter(
                mainColor: main,
                shadowColor: shadow,
                crackColor: crack,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 58,
          height: 9,
          decoration: BoxDecoration(
            color: const Color(0xFFD5C69A).withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(50),
          ),
        ),
      ],
    );
  }
}

class HatchingEggArtwork extends StatefulWidget {
  const HatchingEggArtwork({super.key});

  @override
  State<HatchingEggArtwork> createState() => _HatchingEggArtworkState();
}

class _HatchingEggArtworkState extends State<HatchingEggArtwork>
    with SingleTickerProviderStateMixin {
  late AnimationController _wobbleCtrl;

  @override
  void initState() {
    super.initState();
    _wobbleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _wobbleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 190,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 170,
            height: 170,
            decoration: const BoxDecoration(
              color: HatchiColors.warmCircle,
              shape: BoxShape.circle,
            ),
          ),
          const Positioned(
            top: 16,
            left: 22,
            child: Icon(
              Icons.auto_awesome,
              color: HatchiColors.primaryGreen,
              size: 22,
            ),
          ),
          const Positioned(
            top: 24,
            right: 20,
            child: Icon(Icons.auto_awesome, color: Color(0xFFF07B9B), size: 24),
          ),
          AnimatedBuilder(
            animation: _wobbleCtrl,
            builder: (context, child) {
              final angle = (_wobbleCtrl.value - 0.5) * 0.16;
              return Transform.rotate(angle: angle, child: child);
            },
            child: SizedBox(
              width: 86,
              height: 116,
              child: CustomPaint(
                size: const Size(86, 116),
                painter: _EggCustomPainter(
                  mainColor: const Color(0xFFF6D573),
                  shadowColor: const Color(0xFFD6B24C),
                  crackColor: const Color(0xFF283A30),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EggCustomPainter extends CustomPainter {
  final Color mainColor;
  final Color shadowColor;
  final Color crackColor;

  _EggCustomPainter({
    required this.mainColor,
    required this.shadowColor,
    required this.crackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final eggPath = Path()
      ..moveTo(w * 0.5, 0)
      ..cubicTo(w * 0.88, 0, w, h * 0.42, w, h * 0.66)
      ..cubicTo(w, h * 0.90, w * 0.78, h, w * 0.5, h)
      ..cubicTo(w * 0.22, h, 0, h * 0.90, 0, h * 0.66)
      ..cubicTo(0, h * 0.42, w * 0.12, 0, w * 0.5, 0)
      ..close();

    canvas.save();
    canvas.clipPath(eggPath);
    canvas.drawPath(eggPath, Paint()..color = mainColor);

    final shadowPath = Path()
      ..moveTo(w * 0.45, 0)
      ..cubicTo(w * 0.12, h * 0.12, w * 0.08, h * 0.45, w * 0.14, h * 0.68)
      ..cubicTo(w * 0.20, h * 0.90, w * 0.42, h * 0.98, w * 0.65, h)
      ..lineTo(0, h)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()..color = shadowColor.withValues(alpha: 0.65),
    );

    final crackPath = Path()
      ..moveTo(0, h * 0.53)
      ..quadraticBezierTo(w * 0.12, h * 0.60, w * 0.24, h * 0.53)
      ..quadraticBezierTo(w * 0.36, h * 0.46, w * 0.48, h * 0.54)
      ..quadraticBezierTo(w * 0.60, h * 0.61, w * 0.72, h * 0.53)
      ..quadraticBezierTo(w * 0.85, h * 0.45, w, h * 0.53);
    canvas.drawPath(
      crackPath,
      Paint()
        ..color = crackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final highlightArc = Path()
      ..moveTo(w * 0.66, h * 0.14)
      ..quadraticBezierTo(w * 0.82, h * 0.21, w * 0.86, h * 0.34);
    canvas.drawPath(
      highlightArc,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      Offset(w * 0.86, h * 0.43),
      3.0,
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );

    canvas.restore();
    canvas.drawPath(
      eggPath,
      Paint()
        ..color = crackColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BuddyAvatar extends StatelessWidget {
  static const String noPetLogoAsset = 'assets/egg_logo.png';

  final String species;
  final int stage;
  final PetHealth health;
  final PetMood mood;
  final double size;
  final bool showLilypad;
  final bool hasPet;

  const BuddyAvatar({
    super.key,
    this.species = 'capybud',
    this.stage = 0,
    this.health = PetHealth.healthy,
    this.mood = PetMood.happy,
    this.size = 120,
    this.showLilypad = false,
    this.hasPet = true,
  });

  static String assetFor(
    String species,
    int stage, {
    PetHealth? health,
    bool hasPet = true,
  }) {
    if (!hasPet) {
      return noPetLogoAsset;
    }

    if (health == PetHealth.dead) {
      return 'assets/pets/dead_pet.png';
    }

    final normalizedSpecies = GameBalance.normalizeSpecies(species);
    final safeStage = stage.clamp(0, 2);

    if (normalizedSpecies == 'dragon') {
      return 'assets/pets/foxleaf1.png';
    }

    if (normalizedSpecies == 'bunny') {
      return 'assets/pets/gummyho1.png';
    }

    if (normalizedSpecies == 'skunkid' || normalizedSpecies == 'skunk') {
      switch (safeStage) {
        case 1:
          return 'assets/pets/skunycat2_spunkkid.png';
        case 2:
          return 'assets/pets/skunycat3_nighting_gale.png';
        case 0:
        default:
          return 'assets/pets/skunkycat1.png';
      }
    }

    if (normalizedSpecies == 'quacklet' || normalizedSpecies == 'duck') {
      switch (safeStage) {
        case 1:
          return 'assets/pets/quacklet2_gildwing.png';
        case 2:
          return 'assets/pets/quacklet3_swancrown.png';
        case 0:
        default:
          return 'assets/pets/quacklet1.png';
      }
    }

    switch (safeStage) {
      case 1:
        return 'assets/pets/capybud2_capyflora.png';
      case 2:
        return 'assets/pets/capybud3_capymajesty.png';
      case 0:
      default:
        return 'assets/pets/capybud1.png';
    }
  }

  static String evolutionTitle(String species, int stage) {
    final normalizedSpecies = species.toLowerCase();
    final safeStage = stage.clamp(0, 2);

    if (normalizedSpecies == 'skunkid' || normalizedSpecies == 'skunk') {
      return const ['Skunkid', 'Spunkkid', 'Nighting Gale'][safeStage];
    }
    if (normalizedSpecies == 'quacklet' || normalizedSpecies == 'duck') {
      return const ['Quacklet', 'Gildwing', 'Swancrown'][safeStage];
    }
    return const ['Capybud', 'Capyflora', 'Capymajesty'][safeStage];
  }

  @override
  Widget build(BuildContext context) {
    final safeSize = size <= 0 ? 64.0 : size;
    final path = assetFor(species, stage, health: health, hasPet: hasPet);

    double opacity = 1.0;
    if (hasPet) {
      if (health == PetHealth.tired) opacity = 0.85;
      if (health == PetHealth.sick) opacity = 0.72;
      if (mood == PetMood.sad && health != PetHealth.dead) opacity = 0.90;
    }

    return SizedBox(
      width: safeSize,
      height: safeSize,
      child: Opacity(
        opacity: opacity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(safeSize * 0.28),
          child: Image.asset(
            path,
            width: safeSize,
            height: safeSize,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              if (path != noPetLogoAsset) {
                return Image.asset(
                  noPetLogoAsset,
                  width: safeSize,
                  height: safeSize,
                  fit: BoxFit.cover,
                  errorBuilder: (context, innerError, innerStack) {
                    return Container(
                      width: safeSize,
                      height: safeSize,
                      alignment: Alignment.center,
                      color: HatchiColors.sageCard,
                      child: Icon(
                        Icons.pets_rounded,
                        size: safeSize * 0.5,
                        color: HatchiColors.primaryGreen,
                      ),
                    );
                  },
                );
              }
              return Container(
                width: safeSize,
                height: safeSize,
                alignment: Alignment.center,
                color: HatchiColors.sageCard,
                child: Icon(
                  Icons.pets_rounded,
                  size: safeSize * 0.5,
                  color: HatchiColors.primaryGreen,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
