import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../models/hatchi_models.dart';
import '../widgets/buddy_artwork.dart';
import '../widgets/dotted_background.dart';

class _PetQuestion {
  final String number;
  final String prompt;
  final String leftOption;
  final String rightOption;
  final int procrastinatorChoice;
  final int goGetterChoice;

  const _PetQuestion({
    required this.number,
    required this.prompt,
    required this.leftOption,
    required this.rightOption,
    required this.procrastinatorChoice,
    required this.goGetterChoice,
  });
}

class LoginAndOnboardingFlow extends StatefulWidget {
  final void Function(PetModel newPet, String username) onCompleted;

  const LoginAndOnboardingFlow({super.key, required this.onCompleted});

  @override
  State<LoginAndOnboardingFlow> createState() => _LoginAndOnboardingFlowState();
}

class _LoginAndOnboardingFlowState extends State<LoginAndOnboardingFlow> {
  // 0: Login, 1: Create Account Form, 2: Welcome, 3: Personality Quiz, 4: Hatching, 5: Meet Buddy
  int _step = 0;
  bool _isFinishing = false;

  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _isLoading = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? HatchiColors.darkSurfaceCard : Colors.white;
  Color get _fieldBg => _isDark ? HatchiColors.darkSurface : Colors.white;
  Color get _sageBg =>
      _isDark ? HatchiColors.darkSageCard : HatchiColors.sageCard;
  Color get _sagePillBg =>
      _isDark ? HatchiColors.darkSagePill : HatchiColors.sagePill;
  Color get _accentGreen =>
      _isDark ? HatchiColors.darkPrimaryGreen : HatchiColors.primaryGreen;
  Color get _primaryText =>
      _isDark ? HatchiColors.darkText : HatchiColors.textDark;
  Color get _secondaryText =>
      _isDark ? HatchiColors.darkTextMuted : HatchiColors.textMuted;
  Color get _borderCol =>
      _isDark ? HatchiColors.darkBorder : HatchiColors.borderSubtle;
  Color get _backButtonBg =>
      _isDark ? HatchiColors.darkSurface : const Color(0xFFECE7D8);
  Color get _circleBg =>
      _isDark ? HatchiColors.darkSageCard : HatchiColors.warmCircle;

  final List<_PetQuestion> _questions = const [
    _PetQuestion(
      number: '01',
      prompt: 'When your alarm goes off, what do you do?',
      leftOption: 'Hit snooze',
      rightOption: 'Wake up right away',
      procrastinatorChoice: 0,
      goGetterChoice: 1,
    ),
    _PetQuestion(
      number: '02',
      prompt: 'How do you start a big task?',
      leftOption: 'Do it later',
      rightOption: 'Start a small step now',
      procrastinatorChoice: 0,
      goGetterChoice: 1,
    ),
    _PetQuestion(
      number: '03',
      prompt: 'What helps you study or work best?',
      leftOption: 'Make a simple plan',
      rightOption: 'Check phone or snack first',
      procrastinatorChoice: 1,
      goGetterChoice: 0,
    ),
    _PetQuestion(
      number: '04',
      prompt: 'How do you handle due dates?',
      leftOption: 'Rush near the deadline',
      rightOption: 'Finish early',
      procrastinatorChoice: 0,
      goGetterChoice: 1,
    ),
    _PetQuestion(
      number: '05',
      prompt: 'What do you do when you feel tired?',
      leftOption: 'Take a short break & keep going',
      rightOption: 'Put things off & worry',
      procrastinatorChoice: 1,
      goGetterChoice: 0,
    ),
    _PetQuestion(
      number: '06',
      prompt: 'How do you like to reward yourself?',
      leftOption: 'Relax before starting',
      rightOption: 'Relax after finishing tasks',
      procrastinatorChoice: 0,
      goGetterChoice: 1,
    ),
  ];

  final Map<int, int> _selectedAnswers = {};

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String get _resolvedUsername {
    final typed = _usernameCtrl.text.trim();
    if (typed.isNotEmpty) return typed;
    final emailPrefix = _emailCtrl.text.trim().split('@').first;
    if (emailPrefix.isNotEmpty) return emailPrefix;
    return 'Adventurer';
  }

  String get _computedPersonality {
    int procrastinatorScore = 0;
    int goGetterScore = 0;
    int cozyScore = 0;

    for (var i = 0; i < _questions.length; i++) {
      final pick = _selectedAnswers[i];
      if (pick == null) continue;
      final q = _questions[i];

      if (pick == q.procrastinatorChoice) {
        procrastinatorScore += 2;
      } else if (pick == q.goGetterChoice) {
        goGetterScore += 2;
      } else {
        cozyScore += 2;
      }
    }

    // Balanced mix of procrastinator & go-getter leans toward a calmer/cozy pace
    if ((procrastinatorScore - goGetterScore).abs() <= 2 &&
        procrastinatorScore >= 4 &&
        goGetterScore >= 4) {
      cozyScore += 3;
    }

    if (cozyScore > procrastinatorScore && cozyScore > goGetterScore) {
      return 'Cozy';
    }
    if (goGetterScore > procrastinatorScore) {
      return 'Go-Getter';
    }
    return 'Procrastinator';
  }

  String get _computedSpecies {
    final personality = _computedPersonality;
    if (personality == 'Procrastinator') return 'skunkid';
    if (personality == 'Go-Getter') return 'quacklet';
    return 'capybud';
  }

  String get _computedName {
    return GameBalance.defaultNameForSpecies(_computedSpecies);
  }

  Future<void> handleLogout() async {
    themeModeNotifier.value = ThemeMode.light;
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
  }

  PetHealth _parseHealth(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'tired':
        return PetHealth.tired;
      case 'sick':
        return PetHealth.sick;
      case 'dead':
        return PetHealth.dead;
      default:
        return PetHealth.healthy;
    }
  }

  PetMood _parseMood(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'sad':
        return PetMood.sad;
      case 'angry':
        return PetMood.angry;
      default:
        return PetMood.happy;
    }
  }

  /// LOG IN: Authenticates and loads existing saved pet & username (skips onboarding)
  Future<void> _handleLogin() async {
    if (_isLoading || !mounted) return;
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email and password.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final supabase = Supabase.instance.client;
      final res = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final user = res.user;

      if (user != null) {
        final profileRow = await supabase
            .from('profiles')
            .select()
            .eq('id', user.id)
            .maybeSingle();

        final savedDarkMode = (profileRow?['is_dark_mode'] as bool?) ?? false;
        themeModeNotifier.value = savedDarkMode
            ? ThemeMode.dark
            : ThemeMode.light;

        final petRow = await supabase
            .from('pets')
            .select()
            .eq('user_id', user.id)
            .maybeSingle();

        final loadedUsername =
            (profileRow?['username'] as String?)?.trim().isNotEmpty == true
            ? (profileRow!['username'] as String).trim()
            : _resolvedUsername;

        if (petRow != null) {
          final profileSpecies = (profileRow?['pet_species'] ?? '')
              .toString()
              .trim();
          final profileIsAlive = profileRow?['is_pet_alive'] as bool?;
          final savedHealth = _parseHealth(petRow['health_state']?.toString());
          final petSpecies = (petRow['species'] ?? '').toString().trim();
          final loadedPet = PetModel(
            name: (petRow['name'] ?? 'Capybud').toString(),
            species: GameBalance.normalizeSpecies(
              profileSpecies.isNotEmpty
                  ? profileSpecies
                  : (petSpecies.isNotEmpty ? petSpecies : 'capybud'),
            ),
            personality: (petRow['personality'] ?? 'Cozy Companion').toString(),
            level: (petRow['level'] as int?) ?? 1,
            xp: (petRow['xp'] as int?) ?? 0,
            hp: (petRow['hp'] as int?) ?? 100,
            bond: (petRow['bond'] as int?) ?? 30,
            health: profileIsAlive == false ? PetHealth.dead : savedHealth,
            mood: _parseMood(petRow['mood_state']?.toString()),
            stage:
                (profileRow?['pet_stage'] as int?) ??
                (petRow['stage'] as int?) ??
                0,
            equippedBg: (petRow['equipped_bg'] ?? 'Sunny Meadow').toString(),
          );

          if (!mounted) return;
          setState(() => _isLoading = false);
          widget.onCompleted(loadedPet, loadedUsername);
          return;
        } else {
          // Account exists in Auth, but has no pet saved yet -> send to Pet Match
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _usernameCtrl.text = loadedUsername;
            _step = 2;
          });
          return;
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Login failed: $e')));
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// SIGN UP: Validates Username, Gmail/Email, and Password, then proceeds to Pet Match
  Future<void> _handleSignUp() async {
    if (_isLoading || !mounted) return;
    final username = _usernameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text.trim();

    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in your username, email, and password.'),
        ),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password must be at least 6 characters long.'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final supabase = Supabase.instance.client;
      final res = await supabase.auth.signUp(
        email: email,
        password: password,
        data: {'username': username},
      );

      final user = res.user;
      if (user != null) {
        await supabase.from('profiles').upsert({
          'id': user.id,
          'username': username,
        });
      }

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _step = 2; // Proceed to Welcome -> Pet Personality Quiz
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Sign up error: $e')));
      }
    }
  }

  void _submitQuizAndHatch() {
    if (_selectedAnswers.length < _questions.length) {
      final remaining = _questions.length - _selectedAnswers.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pick an answer for $remaining more question${remaining == 1 ? '' : 's'} to match your buddy!',
          ),
          backgroundColor: _accentGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _step = 4);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _step == 4) {
        setState(() => _step = 5);
      }
    });
  }

  Future<void> _finishOnboarding() async {
    if (_isFinishing || !mounted) return;
    setState(() => _isFinishing = true);
    final username = _resolvedUsername;
    final createdPet = PetModel(
      name: _computedName,
      species: _computedSpecies,
      personality: _computedPersonality,
      hp: 100,
      bond: 30,
      level: 1,
      xp: 0,
      stage: 0,
    );
    // Save new profile, hatched pet, and 1 free Revival Potion to Supabase
    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;
      if (user != null) {
        await supabase.from('profiles').upsert({
          'id': user.id,
          'username': username,
          'pet_species': createdPet.species,
          'pet_stage': createdPet.stage,
          'has_unlocked_pet_choice': false,
          'is_pet_alive': true,
          'owned_pet_species': [createdPet.species],
          'discovered_pet_species': [createdPet.species],
          'pet_memorials': [],
          'pet_memorialized': false,
        });
        await supabase.from('pets').upsert({
          'user_id': user.id,
          'name': createdPet.name,
          'species': createdPet.species,
          'personality': createdPet.personality,
          'level': createdPet.level,
          'xp': createdPet.xp,
          'hp': createdPet.hp,
          'bond': createdPet.bond,
          'health_state': 'Healthy',
          'mood_state': 'Happy',
          'stage': createdPet.stage,
          'equipped_bg': createdPet.equippedBg,
        }, onConflict: 'user_id');
        await supabase.from('inventory').upsert({
          'user_id': user.id,
          'item_key': 'revival_potion',
          'item_type': 'potion',
          'quantity': 1,
        });
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to save starter pet lifecycle: $error\n$stackTrace');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onCompleted(createdPet, username);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: hatchiBackgroundDecoration(
          isLoading: _step == 4,
          isDark: isDark,
        ),
        child: DottedBackground(
          backgroundColor: Colors.transparent,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 48).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: KeyedSubtree(
                          key: ValueKey('onboarding_step_$_step'),
                          child: _buildCurrentStep(),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case 0:
        return _buildLoginView();
      case 1:
        return _buildCreateAccountView();
      case 2:
        return _buildWelcomeView();
      case 3:
        return _buildPersonalityQuizView();
      case 4:
        return _buildHatchingView();
      default:
        return _buildMeetBuddyView();
    }
  }

  Widget _buildLoginView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'HATCHIQUEST',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _accentGreen,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          width: 175,
          height: 175,
          decoration: BoxDecoration(color: _circleBg, shape: BoxShape.circle),
          child: const Center(child: BuddyAvatar(hasPet: false, size: 132)),
        ),
        const SizedBox(height: 18),
        Text(
          'Welcome back!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: _primaryText,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ready when you are.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: _secondaryText),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Email',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: _inputDecoration('you@gmail.com'),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Password',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePass,
          decoration: _inputDecoration('••••••••').copyWith(
            suffixIcon: TextButton(
              onPressed: () => setState(() => _obscurePass = !_obscurePass),
              child: Text(
                _obscurePass ? 'Show' : 'Hide',
                style: TextStyle(
                  color: _accentGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleLogin,
            child: _isLoading
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: _isDark
                          ? HatchiColors.darkBackground
                          : Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Log in'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _isLoading ? null : () => setState(() => _step = 1),
            child: const Text('Create account'),
          ),
        ),
      ],
    );
  }

  Widget _buildCreateAccountView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          children: [
            IconButton(
              style: IconButton.styleFrom(backgroundColor: _backButtonBg),
              icon: Icon(Icons.arrow_back_rounded, color: _accentGreen),
              onPressed: () => setState(() => _step = 0),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'NEW ADVENTURER',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: _accentGreen,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Create account',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: _primaryText,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Set up your profile before hatching your buddy.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.5, color: _secondaryText),
        ),
        const SizedBox(height: 22),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Username',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _usernameCtrl,
          decoration: _inputDecoration('e.g., CozyScholar'),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Gmail / Email',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: _inputDecoration('you@gmail.com'),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Password',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePass,
          decoration: _inputDecoration('At least 6 characters').copyWith(
            suffixIcon: TextButton(
              onPressed: () => setState(() => _obscurePass = !_obscurePass),
              child: Text(
                _obscurePass ? 'Show' : 'Hide',
                style: TextStyle(
                  color: _accentGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleSignUp,
            child: _isLoading
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: _isDark
                          ? HatchiColors.darkBackground
                          : Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Continue to Pet Match'),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _secondaryText),
      filled: true,
      fillColor: _fieldBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: _borderCol, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: _accentGreen, width: 2.0),
      ),
    );
  }

  Widget _buildWelcomeView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'HATCHIQUEST',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _accentGreen,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 32),
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(color: _circleBg, shape: BoxShape.circle),
          child: const Center(child: BuddyAvatar(hasPet: false, size: 146)),
        ),
        const SizedBox(height: 24),
        Text(
          'Welcome, $_resolvedUsername!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: _primaryText,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Every small habit helps your buddy grow.\nLet’s find the pet that matches your vibe.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w500,
            color: _secondaryText,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 36),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => setState(() => _step = 3),
            child: const Text('Start Pet Match'),
          ),
        ),
      ],
    );
  }

  Widget _buildPersonalityQuizView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          children: [
            IconButton(
              style: IconButton.styleFrom(backgroundColor: _backButtonBg),
              icon: Icon(Icons.arrow_back_rounded, color: _accentGreen),
              onPressed: () => setState(() => _step = 2),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'PET MATCH',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: _accentGreen,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Find your buddy',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: _primaryText,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 200,
          height: 190,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  color: _circleBg,
                  shape: BoxShape.circle,
                ),
              ),
              const BuddyAvatar(hasPet: false, size: 128),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _borderCol),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isDark ? 0.16 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            'Pick what feels like you',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: _accentGreen,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(_questions.length, (index) {
          final q = _questions[index];
          final selected = _selectedAnswers[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _buildQuizCard(
              q.number,
              q.prompt,
              [q.leftOption, q.rightOption],
              selected,
              (choiceIdx) =>
                  setState(() => _selectedAnswers[index] = choiceIdx),
            ),
          );
        }),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _submitQuizAndHatch,
            child: const Text('Find my buddy'),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizCard(
    String num,
    String question,
    List options,
    int? selected,
    void Function(int) onSelect,
  ) {
    final unselectedBorder = _isDark
        ? HatchiColors.darkBorder
        : const Color(0xFFDCD8CC);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.16 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                num,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _secondaryText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  question,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    color: _primaryText,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(options.length, (i) {
              final isSelected = selected == i;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == 0 ? 10 : 0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => onSelect(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _sageBg : _fieldBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isSelected ? _accentGreen : unselectedBorder,
                          width: isSelected ? 1.8 : 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSelected) ...[
                            Icon(Icons.check, size: 17, color: _accentGreen),
                            const SizedBox(width: 5),
                          ],
                          Flexible(
                            child: Text(
                              options[i],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? _accentGreen
                                    : _secondaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildHatchingView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'HatchiQuest',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: _accentGreen,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: _sagePillBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'A NEW BEGINNING',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _accentGreen,
            ),
          ),
        ),
        const SizedBox(height: 28),
        const HatchingEggArtwork(),
        const SizedBox(height: 24),
        Text(
          'Something good\nis about to grow.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: _primaryText,
          ),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Hatching your discipline buddy...',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: _accentGreen,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            minHeight: 10,
            backgroundColor: _sagePillBg,
            valueColor: AlwaysStoppedAnimation(_accentGreen),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'One tiny step. A whole new adventure.',
          style: TextStyle(color: _secondaryText, fontSize: 13.5),
        ),
      ],
    );
  }

  Widget _buildMeetBuddyView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'HELLO, LITTLE BUDDY',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: _accentGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Meet $_computedName!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: _primaryText,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(color: _circleBg, shape: BoxShape.circle),
          child: Center(
            child: BuddyAvatar(species: _computedSpecies, stage: 0, size: 146),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderCol),
          ),
          child: Text(
            "I'm $_computedName, your $_computedPersonality buddy!\nLet's focus and grow together.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: _primaryText,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _statBox('HP', '100/100', 1.0, HatchiColors.hpGreen),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statBox('BOND', '30/100', 0.3, HatchiColors.bondCoral),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderCol),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🧪 ', style: TextStyle(fontSize: 16)),
              Text(
                '1 Free Revival Potion Included',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: _primaryText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isFinishing ? null : _finishOnboarding,
            child: const Text('Start quests'),
          ),
        ),
      ],
    );
  }

  Widget _statBox(String label, String value, double progress, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: _sagePillBg,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: _primaryText,
            ),
          ),
        ],
      ),
    );
  }
}
