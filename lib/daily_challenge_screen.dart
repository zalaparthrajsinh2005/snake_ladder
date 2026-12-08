import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'widgets/game_background.dart';

/// Game phases for the Daily Cup Shuffle Challenge
/// Following the required flow:
/// showingDice -> hidingDice -> shuffling -> waitingForSelection -> revealing -> completed
enum ShufflePhase {
  showingDice,
  hidingDice,
  shuffling,
  waitingForSelection,
  revealing,
  completed,
}

class DailyChallengeScreen extends StatefulWidget {
  final String username;

  const DailyChallengeScreen({
    super.key,
    required this.username,
  });

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

class _DailyChallengeScreenState extends State<DailyChallengeScreen>
    with TickerProviderStateMixin {
  // Audio players
  final AudioPlayer _audioRollPlayer = AudioPlayer();
  final AudioPlayer _audioWinPlayer = AudioPlayer();

  // State management
  ShufflePhase _phase = ShufflePhase.showingDice;
  bool _isDailyMode = true;
  bool _alreadyPlayedToday = false;
  bool? _todayDailyWon;

  // Streak & stats
  int _streak = 0;
  int _bestStreak = 0;
  int _totalScore = 0;
  String _todayDateStr = "";

  // Challenge logic
  // Safe initializations without 'late' to avoid LateInitializationError
  int _diceCupIndex = 0; // Which cup index hides the dice (0, 1, or 2)
  int _logicalDiceSlot = 0; // Which visual slot (0=left, 1=center, 2=right) currently contains the dice
  List<int> _cupSlots = [0, 1, 2]; // _cupSlots[cupIndex] = current slot of that cup
  int? _selectedCupIndex; // Which cup the user tapped (null until user taps)
  bool _isWinner = false;

  // Animation controllers
  late AnimationController _liftController; // 0.0 = on table, 1.0 = lifted
  late AnimationController _swapController; // 0.0 to 1.0 for each swap
  late AnimationController _pulseController; // Ambient pulse for dice
  late AnimationController _confettiController; // Victory confetti

  // Active swap details
  int _swapSlotA = -1;
  int _swapSlotB = -1;
  int _currentSwapIndex = 0;
  int _totalSwaps = 6;
  List<Point<int>> _swapSequence = [];

  // Countdown value (3, 2, 1, GO)
  String _countdownText = "";
  Timer? _countdownTimer;
  Timer? _previewTimer;

  @override
  void initState() {
    super.initState();

    // Initialize all game values safely before ANY widget build
    _diceCupIndex = 0;
    _logicalDiceSlot = 0;
    _cupSlots = [0, 1, 2];
    _selectedCupIndex = null;
    _isWinner = false;

    _liftController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    _initGameData();
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _countdownTimer?.cancel();
    _liftController.dispose();
    _swapController.dispose();
    _pulseController.dispose();
    _confettiController.dispose();

    _audioRollPlayer.dispose();
    _audioWinPlayer.dispose();
    super.dispose();
  }

  // ============================================================
  // AUDIO HELPERS
  // ============================================================
  Future<void> _playRollSound() async {
    try {
      await _audioRollPlayer.stop();
      await _audioRollPlayer.play(AssetSource('sounds/dice_roll.mp3'));
    } catch (_) {}
  }

  Future<void> _playWinSound() async {
    try {
      await _audioWinPlayer.stop();
      await _audioWinPlayer.play(AssetSource('sounds/dice_result.mp3'));
    } catch (_) {}
  }

  // ============================================================
  // INITIALIZATION & PERSISTENCE
  // ============================================================
  Future<void> _initGameData() async {
    final now = DateTime.now();
    _todayDateStr =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    final prefs = await SharedPreferences.getInstance();
    _streak = prefs.getInt('daily_streak') ?? 0;
    _bestStreak = prefs.getInt('daily_best_streak') ?? _streak;
    _totalScore = prefs.getInt('daily_total_score') ?? 0;

    final lastPlayed = prefs.getString('daily_last_played_date') ?? "";
    final todayWon = prefs.getBool('daily_today_won');

    if (lastPlayed == _todayDateStr) {
      // User has already completed today's challenge
      _alreadyPlayedToday = true;
      _todayDailyWon = todayWon;
      _isDailyMode = false; // Next game defaults to practice
      _selectedCupIndex = null;
      _isWinner = false;
      _diceCupIndex = 1;
      _logicalDiceSlot = 1;
      _cupSlots = [0, 1, 2];
      _liftController.value = 0.0; // Cups rest cleanly on table

      setState(() {
        _phase = ShufflePhase.completed;
      });
    } else {
      // Check if yesterday was missed to reset streak
      if (lastPlayed.isNotEmpty) {
        try {
          final lastDate = DateTime.parse(lastPlayed);
          final diff = now.difference(lastDate).inDays;
          if (diff > 1) {
            _streak = 0;
            await prefs.setInt('daily_streak', 0);
          }
        } catch (_) {}
      }
      _startNewRound(dailyMode: true);
    }
  }

  // ============================================================
  // ROUND GENERATOR (DETERMINISTIC FOR DAILY)
  // ============================================================
  void _startNewRound({required bool dailyMode}) {
    _previewTimer?.cancel();
    _countdownTimer?.cancel();
    _selectedCupIndex = null;
    _isWinner = false;
    _isDailyMode = dailyMode;
    _cupSlots = [0, 1, 2];
    _swapSlotA = -1;
    _swapSlotB = -1;
    _currentSwapIndex = 0;
    _countdownText = "";
    _liftController.reset();
    _swapController.reset();
    _confettiController.reset();

    final now = DateTime.now();
    final dateSeed = now.year * 10000 + now.month * 100 + now.day;
    final random = dailyMode ? Random(dateSeed) : Random();

    // 1. Initial dice placement before any shuffle starts
    _logicalDiceSlot = random.nextInt(3);
    _diceCupIndex = _logicalDiceSlot; // At start, cup 0 is at slot 0, cup 1 at slot 1, cup 2 at slot 2

    // 2. Generate deterministic or random shuffle sequence
    _totalSwaps = dailyMode ? 7 : 6;
    _swapSequence = [];
    int lastA = -1;
    int lastB = -1;

    for (int i = 0; i < _totalSwaps; i++) {
      int a = random.nextInt(3);
      int b = (a + 1 + random.nextInt(2)) % 3;

      // Avoid repeating the identical swap immediately
      if ((a == lastA && b == lastB) || (a == lastB && b == lastA)) {
        b = (b + 1) % 3;
        if (a == b) b = (b + 1) % 3;
      }

      _swapSequence.add(Point(a, b));
      lastA = a;
      lastB = b;
    }

    // Phase 1: showingDice
    setState(() {
      _phase = ShufflePhase.showingDice;
    });

    // Start with cups lifted to show dice clearly
    _liftController.value = 1.0;

    // After 2.2 seconds of preview, transition to hidingDice
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      setState(() {
        _phase = ShufflePhase.hidingDice;
      });

      // Cups smoothly lower down onto the table
      _liftController.reverse().then((_) {
        if (!mounted) return;
        _startCountdown();
      });
    });
  }

  // ============================================================
  // COUNTDOWN: 3... 2... 1... GO!
  // ============================================================
  void _startCountdown() {
    setState(() {
      _countdownText = "3";
    });

    int count = 3;
    _countdownTimer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      count--;
      if (count == 2) {
        setState(() => _countdownText = "2");
      } else if (count == 1) {
        setState(() => _countdownText = "1");
      } else if (count == 0) {
        setState(() => _countdownText = "GO!");
      } else {
        timer.cancel();
        setState(() => _countdownText = "");
        _runShuffleSequence();
      }
    });
  }

  // ============================================================
  // SHUFFLE SEQUENCE EXECUTION
  // ============================================================
  Future<void> _runShuffleSequence() async {
    if (!mounted) return;
    setState(() {
      _phase = ShufflePhase.shuffling;
      _currentSwapIndex = 0;
    });

    for (int i = 0; i < _swapSequence.length; i++) {
      if (!mounted) return;
      final step = _swapSequence[i];
      _swapSlotA = step.x;
      _swapSlotB = step.y;

      setState(() {
        _currentSwapIndex = i + 1;
      });

      _playRollSound();

      // Faster duration as swaps progress
      final durationMs = 500 - (i * 20).clamp(0, 140);
      _swapController.duration = Duration(milliseconds: durationMs);

      await _swapController.forward(from: 0.0);
      if (!mounted) return;

      // Update visual cup slots and logical dice slot together
      final cupAtA = _getCupAtSlot(_swapSlotA);
      final cupAtB = _getCupAtSlot(_swapSlotB);
      _cupSlots[cupAtA] = _swapSlotB;
      _cupSlots[cupAtB] = _swapSlotA;

      if (_logicalDiceSlot == _swapSlotA) {
        _logicalDiceSlot = _swapSlotB;
      } else if (_logicalDiceSlot == _swapSlotB) {
        _logicalDiceSlot = _swapSlotA;
      }

      _swapController.reset();
      _swapSlotA = -1;
      _swapSlotB = -1;

      // Short pause between moves for visible cadence
      await Future.delayed(const Duration(milliseconds: 50));
    }

    if (!mounted) return;
    setState(() {
      _phase = ShufflePhase.waitingForSelection;
    });
  }

  int _getCupAtSlot(int slot) {
    for (int i = 0; i < 3; i++) {
      if (_cupSlots[i] == slot) return i;
    }
    return 0;
  }

  // ============================================================
  // CUP SELECTION & REVEAL
  // ============================================================
  Future<void> _onCupTapped(int cupIndex) async {
    // Strictly prevent user interaction outside waitingForSelection
    if (_phase != ShufflePhase.waitingForSelection) return;

    setState(() {
      _phase = ShufflePhase.revealing;
      _selectedCupIndex = cupIndex;
      _isWinner = (cupIndex == _diceCupIndex);
    });

    // Lift chosen cup
    await _liftController.forward(from: 0.0);
    if (!mounted) return;

    if (_isWinner) {
      _playWinSound();
      _confettiController.forward(from: 0.0);

      // Save Daily Win
      if (_isDailyMode && !_alreadyPlayedToday) {
        _alreadyPlayedToday = true;
        _todayDailyWon = true;
        _streak += 1;
        if (_streak > _bestStreak) _bestStreak = _streak;
        _totalScore += 100;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('daily_streak', _streak);
        await prefs.setInt('daily_best_streak', _bestStreak);
        await prefs.setInt('daily_total_score', _totalScore);
        await prefs.setString('daily_last_played_date', _todayDateStr);
        await prefs.setBool('daily_today_won', true);
      } else if (!_isDailyMode) {
        // Practice win
        _totalScore += 20;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('daily_total_score', _totalScore);
      }
    } else {
      // Lost: briefly wait, then also lift the winning cup so the user sees where it was!
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;

      if (_isDailyMode && !_alreadyPlayedToday) {
        _alreadyPlayedToday = true;
        _todayDailyWon = false;
        _streak = 0; // Reset streak on miss
        _totalScore += 10; // Consolation

        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('daily_streak', 0);
        await prefs.setInt('daily_total_score', _totalScore);
        await prefs.setString('daily_last_played_date', _todayDateStr);
        await prefs.setBool('daily_today_won', false);
      }
    }

    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    setState(() {
      _phase = ShufflePhase.completed;
    });
  }

  // ============================================================
  // CUP POSITION & LIFT CALCULATORS
  // ============================================================
  Offset _getCupOffset(int cupIndex, double spacing) {
    int currentSlot = _cupSlots[cupIndex];
    double restX = (currentSlot - 1) * spacing;
    double restY = 0.0;

    // Check if cup is currently moving in an active swap
    if (_swapSlotA != -1 && _swapSlotB != -1) {
      if (currentSlot == _swapSlotA) {
        double targetX = (_swapSlotB - 1) * spacing;
        double progress = Curves.easeInOutCubic.transform(_swapController.value);
        double x = restX + (targetX - restX) * progress;
        // Arc upwards/forward
        double arcY = -sin(progress * pi) * 26.0;
        return Offset(x, arcY);
      } else if (currentSlot == _swapSlotB) {
        double targetX = (_swapSlotA - 1) * spacing;
        double progress = Curves.easeInOutCubic.transform(_swapController.value);
        double x = restX + (targetX - restX) * progress;
        // Reciprocal arc downward/backward
        double arcY = sin(progress * pi) * 18.0;
        return Offset(x, arcY);
      }
    }

    return Offset(restX, restY);
  }

  double _getCupLift(int cupIndex) {
    if (_phase == ShufflePhase.showingDice || _phase == ShufflePhase.hidingDice) {
      return _liftController.value * -70.0;
    }

    if (_phase == ShufflePhase.revealing || _phase == ShufflePhase.completed) {
      if (_selectedCupIndex != null && cupIndex == _selectedCupIndex) {
        return _liftController.value * -75.0;
      }
      if (!_isWinner && _selectedCupIndex != null && cupIndex == _diceCupIndex) {
        // Winning cup lifts to reveal where it was
        return _liftController.value * -75.0;
      }
    }

    return 0.0;
  }

  // ============================================================
  // UI BUILDERS
  // ============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumGameBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              _buildStreakAndStatsBanner(),
              _buildStatusHeader(),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _buildShuffleStage(),
                    ),
                  ),
                ),
              ),
              _buildBottomControls(),
            ],
          ),
        ),
      ),
    );
  }

  // 1. TOP APP BAR
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Back button
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 20),
              tooltip: "Back to Menu",
              onPressed: () => Navigator.pop(context),
            ),
          ),

          // Title & Badge
          Column(
            children: [
              const Row(
                children: [
                  Icon(Icons.casino_rounded, color: Color(0xFFFFD700), size: 20),
                  SizedBox(width: 8),
                  Text(
                    "FIND THE LUCKY DICE",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isDailyMode
                        ? [const Color(0xFFFF9800), const Color(0xFFFF5722)]
                        : [const Color(0xFF3F51B5), const Color(0xFF2196F3)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isDailyMode ? "⭐ DAILY CHALLENGE" : "🎯 PRACTICE MODE",
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),

          // Score badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2A2050), Color(0xFF1E153A)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.diamond_rounded, color: Color(0xFF00E5FF), size: 16),
                const SizedBox(width: 4),
                Text(
                  "$_totalScore",
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2. STREAK & STATS STRIP
  Widget _buildStreakAndStatsBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1438).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF7E57C2).withValues(alpha: 0.35),
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // Current streak
          Row(
            children: [
              const Text("🔥", style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "CURRENT STREAK",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white60,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    "$_streak ${_streak == 1 ? 'Day' : 'Days'}",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFF9800),
                    ),
                  ),
                ],
              ),
            ],
          ),

          Container(width: 1, height: 26, color: Colors.white24),

          // Best streak
          Row(
            children: [
              const Text("🏆", style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "BEST STREAK",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white60,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    "$_bestStreak Days",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFFD700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 3. STATUS / INSTRUCTION HEADER
  Widget _buildStatusHeader() {
    String title = "";
    String subtitle = "";
    Color accentColor = const Color(0xFFFFD700);

    switch (_phase) {
      case ShufflePhase.showingDice:
        title = "👀 MEMORIZE THE DICE!";
        subtitle = "Remember which cup covers the Lucky Dice!";
        accentColor = const Color(0xFF00E5FF);
        break;
      case ShufflePhase.hidingDice:
        title = _countdownText.isNotEmpty && _countdownText != "GO!"
            ? "READY TO SHUFFLE: $_countdownText"
            : "CUPS COVERING...";
        subtitle = "Keep your eyes locked on the cups!";
        accentColor = const Color(0xFFFFB300);
        break;
      case ShufflePhase.shuffling:
        title = "⚡ SHUFFLING... ($_currentSwapIndex/$_totalSwaps)";
        subtitle = "Follow the cups closely!";
        accentColor = const Color(0xFFFF7043);
        break;
      case ShufflePhase.waitingForSelection:
        title = "🎲 WHERE IS THE LUCKY DICE?";
        subtitle = "Tap the cup you think hides the Lucky Dice!";
        accentColor = const Color(0xFF69F0AE);
        break;
      case ShufflePhase.revealing:
        title = "REVEALING...";
        subtitle = "Did you follow the correct cup?";
        accentColor = const Color(0xFF00E5FF);
        break;
      case ShufflePhase.completed:
        if (_selectedCupIndex == null) {
          // Opened screen when today's challenge was already completed
          title = (_todayDailyWon == true)
              ? "⭐ TODAY'S CHALLENGE COMPLETED!"
              : "🎯 TODAY'S CHALLENGE ATTEMPTED";
          subtitle = "Tap 'START PRACTICE' to test your eye!";
          accentColor = const Color(0xFFFFD700);
        } else if (_isWinner) {
          title = "🎉 YOU FOUND THE LUCKY DICE!";
          subtitle = _isDailyMode ? "+100 Points & Streak Increased!" : "+20 Practice Points!";
          accentColor = const Color(0xFFFFD700);
        } else {
          title = "❌ EMPTY CUP!";
          subtitle = "Here is where the Lucky Dice was hidden!";
          accentColor = const Color(0xFFFF5252);
        }
        break;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: accentColor,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  // 4. MAIN SHUFFLE STAGE (CUPS & DICE)
  Widget _buildShuffleStage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stageWidth = constraints.maxWidth;
        // Spacing between cup centers
        final spacing = (stageWidth / 3.4).clamp(95.0, 120.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Countdown text overlay if countdown is active
            if (_phase == ShufflePhase.hidingDice && _countdownText.isNotEmpty)
              AnimatedScale(
                scale: 1.1,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9800),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66FF9800),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Text(
                    _countdownText,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

            // Main Cups & Table Box
            SizedBox(
              height: 250,
              width: stageWidth,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Table Pedestal Platform
                  Positioned(
                    bottom: 20,
                    child: Container(
                      width: spacing * 2.8,
                      height: 22,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF311B92), Color(0xFF512DA8), Color(0xFF1A103C)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF7E57C2).withValues(alpha: 0.45),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),

                  // Dice Widget (sitting under the winning cup)
                  AnimatedBuilder(
                    animation: Listenable.merge([_liftController, _swapController]),
                    builder: (context, child) {
                      final diceOffset = _getCupOffset(_diceCupIndex, spacing);

                      // Determine if dice is covered
                      final bool isCovered;
                      if (_phase == ShufflePhase.shuffling ||
                          _phase == ShufflePhase.waitingForSelection) {
                        isCovered = true;
                      } else if (_phase == ShufflePhase.hidingDice) {
                        isCovered = (_liftController.value < 0.25);
                      } else if (_phase == ShufflePhase.completed && _selectedCupIndex == null) {
                        isCovered = true;
                      } else {
                        isCovered = false;
                      }

                      // Hide dice completely while covered to prevent rendering leak
                      if (isCovered) {
                        return const SizedBox.shrink();
                      }

                      return Transform.translate(
                        offset: Offset(diceOffset.dx, 40),
                        child: _buildDice(),
                      );
                    },
                  ),

                  // 3 Cups rendered with translation & lift
                  for (int i = 0; i < 3; i++)
                    AnimatedBuilder(
                      animation: Listenable.merge([_liftController, _swapController]),
                      builder: (context, child) {
                        final offset = _getCupOffset(i, spacing);
                        final liftY = _getCupLift(i);

                        return Transform.translate(
                          offset: Offset(offset.dx, offset.dy + liftY),
                          child: GestureDetector(
                            onTap: (_phase == ShufflePhase.waitingForSelection)
                                ? () => _onCupTapped(i)
                                : null,
                            child: _buildCup(
                              cupIndex: i,
                              isInteractive: _phase == ShufflePhase.waitingForSelection,
                              isSelected: (_selectedCupIndex == i),
                            ),
                          ),
                        );
                      },
                    ),

                  // Confetti overlay on victory
                  if (_phase == ShufflePhase.completed && _isWinner && _selectedCupIndex != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ConfettiPainter(
                            animation: _confettiController,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // 5. GRAPHICAL CUP WIDGET (Completely Identical across all cups)
  Widget _buildCup({
    required int cupIndex,
    required bool isInteractive,
    required bool isSelected,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Highlight indicator when tap is available - identical for all 3 cups
        if (isInteractive)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00E5FF), Color(0xFF00B0FF)],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x6600E5FF),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.touch_app_rounded, color: Colors.white, size: 12),
                SizedBox(width: 4),
                Text(
                  "TAP",
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: 23),

        // Cup Body (Completely Identical across all cups)
        Container(
          width: 86,
          height: 110,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: isSelected
                    ? const Color(0xFFFFD700).withValues(alpha: 0.5)
                    : Colors.black45,
                blurRadius: isSelected ? 16 : 8,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const CustomPaint(
            painter: _ChaliceCupPainter(),
          ),
        ),
      ],
    );
  }

  // 6. 3D LUCKY DICE WIDGET
  Widget _buildDice() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final scale = 1.0 + (_pulseController.value * 0.08);

        return Transform.scale(
          scale: scale,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFECEFF1), Color(0xFFCFD8DC)],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD700), width: 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.7),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              // Golden Lucky 6 Pips
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_dicePip(), _dicePip()],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_dicePip(), _dicePip()],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_dicePip(), _dicePip()],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dicePip() {
    return Container(
      width: 7,
      height: 7,
      decoration: const BoxDecoration(
        color: Color(0xFFD32F2F), // Crimson red pip
        shape: BoxShape.circle,
      ),
    );
  }

  // 7. BOTTOM CONTROLS & COMPLETION CARD
  Widget _buildBottomControls() {
    if (_phase == ShufflePhase.completed) {
      final bool hasPlayedSession = (_selectedCupIndex != null);

      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E153A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: (_isWinner && hasPlayedSession)
                ? const Color(0xFFFFD700)
                : Colors.white24,
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black45,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  (_isWinner && hasPlayedSession)
                      ? Icons.emoji_events_rounded
                      : Icons.info_outline_rounded,
                  color: (_isWinner && hasPlayedSession)
                      ? const Color(0xFFFFD700)
                      : Colors.white70,
                ),
                const SizedBox(width: 8),
                Text(
                  !hasPlayedSession
                      ? (_todayDailyWon == true
                          ? "TODAY'S DAILY: WON ⭐"
                          : "TODAY'S DAILY: COMPLETED 🎲")
                      : (_isWinner
                          ? (_isDailyMode ? "DAILY CHALLENGE COMPLETED!" : "PRACTICE ROUND WON!")
                          : (_isDailyMode ? "TODAY'S ATTEMPT USED" : "PRACTICE ROUND MISSED")),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: (_isWinner && hasPlayedSession)
                        ? const Color(0xFFFFD700)
                        : Colors.white,
                  ),
                ),
              ],
            ),
            if (_alreadyPlayedToday && _todayDailyWon != null && hasPlayedSession) ...[
              const SizedBox(height: 6),
              Text(
                _todayDailyWon == true
                    ? "Today's Daily Challenge: Won ⭐"
                    : "Today's Daily Challenge: Attempted 🎲",
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                // Practice button
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3949AB), Color(0xFF1E88E5)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                      label: Text(
                        hasPlayedSession ? "PRACTICE AGAIN" : "START PRACTICE",
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _startNewRound(dailyMode: false),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Back to menu button
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.home_rounded, color: Colors.white, size: 18),
                    label: const Text(
                      "BACK TO MENU",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white38),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Normal play status footer
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Text(
        _phase == ShufflePhase.waitingForSelection
            ? "👆 Tap the cup you think hides the dice!"
            : "Keep your eyes focused on the cups during the shuffle...",
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white54,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

// ============================================================
// CHALICE CUP CUSTOM PAINTER (COMPLETELY IDENTICAL CUPS)
// ============================================================
class _ChaliceCupPainter extends CustomPainter {
  const _ChaliceCupPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Cup Path: Elegant chalice shape
    final cupPath = Path();
    cupPath.moveTo(w * 0.22, 0); // Top left rim
    cupPath.lineTo(w * 0.78, 0); // Top right rim
    cupPath.quadraticBezierTo(w * 0.82, h * 0.55, w * 0.90, h * 0.88); // Right body flare
    cupPath.lineTo(w * 0.10, h * 0.88); // Bottom base
    cupPath.quadraticBezierTo(w * 0.18, h * 0.55, w * 0.22, 0); // Left body flare
    cupPath.close();

    // Metallic gradient fill - 100% identical across all cups
    const gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF4A148C), // Royal deep purple
        Color(0xFF7B1FA2), // Vibrant amethyst
        Color(0xFFBA68C8), // Sheen highlight
        Color(0xFF311B92), // Base shade
      ],
      stops: [0.0, 0.45, 0.75, 1.0],
    );

    final cupPaint = Paint()
      ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    canvas.drawPath(cupPath, cupPaint);

    // Gold Rim at Top
    final rimPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawLine(Offset(w * 0.20, 1.5), Offset(w * 0.80, 1.5), rimPaint);

    // Gold Rim at Bottom
    final basePaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;

    final baseRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.88, w * 0.84, 8),
      const Radius.circular(4),
    );
    canvas.drawRRect(baseRect, basePaint);

    // Top Handle/Knob
    final knobPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.5, -4), 7, knobPaint);

    // Elegant subtle gold waist band (Pure decoration, completely identical)
    final waistPaint = Paint()
      ..color = const Color(0xFFFFD700).withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawLine(
      Offset(w * 0.22, h * 0.48),
      Offset(w * 0.78, h * 0.48),
      waistPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ChaliceCupPainter oldDelegate) => false;
}

// ============================================================
// VICTORY CONFETTI / STARS CUSTOM PAINTER
// ============================================================
class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;
  final List<_ConfettiParticle> particles;

  _ConfettiPainter({required this.animation})
      : particles = List.generate(40, (i) => _ConfettiParticle(Random(i))),
        super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final progress = animation.value;
    final center = Offset(size.width / 2, size.height * 0.55);

    for (final p in particles) {
      final currentDist = p.maxDistance * progress;
      final x = center.dx + cos(p.angle) * currentDist;
      final y = center.dy + sin(p.angle) * currentDist + (progress * progress * 60.0);
      final alpha = (1.0 - progress).clamp(0.0, 1.0);

      final paint = Paint()
        ..color = p.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), p.size * (1.0 - progress * 0.4), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => true;
}

class _ConfettiParticle {
  final double angle;
  final double maxDistance;
  final double size;
  final Color color;

  _ConfettiParticle(Random random)
      : angle = random.nextDouble() * 2 * pi,
        maxDistance = 60.0 + random.nextDouble() * 120.0,
        size = 3.0 + random.nextDouble() * 4.0,
        color = [
          const Color(0xFFFFD700),
          const Color(0xFFFF5252),
          const Color(0xFF00E5FF),
          const Color(0xFF69F0AE),
          const Color(0xFFFF4081),
          Colors.white,
        ][random.nextInt(6)];
}
