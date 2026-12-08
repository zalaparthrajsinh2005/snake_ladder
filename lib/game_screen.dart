import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'widgets/game_background.dart';

// ============================================================
// GAME MODE ENUM
// ============================================================
enum GameMode {
  passAndPlay,
  robot,
}

// ============================================================
// GAME SCREEN WIDGET
// ============================================================
class GameScreen extends StatefulWidget {
  final GameMode gameMode;
  final String player1Name;
  final String player2Name;

  const GameScreen({
    super.key,
    this.gameMode = GameMode.passAndPlay,
    this.player1Name = "Player 1",
    this.player2Name = "Player 2",
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with TickerProviderStateMixin {
  // ============================================================
  // GAME CONSTANTS — SNAKES & LADDERS (Preserved Exact Coordinates)
  // ============================================================
  // Ladders: bottom box -> top box (Climb UP)
  static const Map<int, int> ladders = {
    3: 22,  // Golden Ascent
    16: 46,
    32: 49, // Golden Pathway
    42: 63,
    62: 82, // Imperial Golden Stairway (nearby 63 to avoid conflict with top of 42->63)
    75: 94,
  };

  // Snakes: mouth box -> tail box (Slide DOWN)
  static const Map<int, int> snakes = {
    28: 10,
    55: 33,
    67: 45,
    91: 72,
    84: 59, // Green Mamba
    41: 19, // Royal Purple Adder
    36: 8,  // Orange Sidewinder
    98: 40, // ⚠️ TITAN BOSS SNAKE — Extra-long Mythical Serpent
  };

  // Distinct rich colors for snakes across the board
  static const Map<int, Color> snakeColors = {
    28: Color(0xFFC62828), // Crimson Viper
    55: Color(0xFF2E7D32), // Emerald Cobra
    67: Color(0xFF6A1B9A), // Royal Python
    91: Color(0xFFD84315), // Fiery Rattlesnake
    84: Color(0xFF2E7D32), // Green Mamba (Forest Green)
    41: Color(0xFF7B1FA2), // Royal Purple Adder
    36: Color(0xFFE65100), // Orange Sidewinder
    98: Color(0xFF311B92), // Titan Boss Snake (Deep Imperial Purple/Indigo)
  };

  // ============================================================
  // LUCKY TILE DEFINITIONS & CONSTANTS (Zero Conflict with Snakes/Ladders)
  // ============================================================
  static const int turboTile = 12;      // ⚡ Roll again
  static const int shieldTile = 25;     // 🛡️ Blocks next snake
  static const int bonusTile = 38;      // 🎁 +3 steps forward
  static const int reverseTile = 53;    // 🔄 -3 steps backward
  static const int luckyDiceTile = 76;  // 🎲 +1 on next roll

  static const Set<int> luckyTilePositions = {
    turboTile,
    shieldTile,
    bonusTile,
    reverseTile,
    luckyDiceTile,
  };

  // ============================================================
  // AUDIO PLAYERS
  // ============================================================
  final AudioPlayer _diceRollPlayer = AudioPlayer();
  final AudioPlayer _diceResultPlayer = AudioPlayer();
  final AudioPlayer _ladderPlayer = AudioPlayer();
  final AudioPlayer _snakeHissPlayer = AudioPlayer();
  final AudioPlayer _snakeBitePlayer = AudioPlayer();

  // ============================================================
  // ANIMATION CONTROLLERS
  // ============================================================
  late AnimationController _diceController;
  late AnimationController _specialMoveController;
  late AnimationController _snakeWiggleController;
  late AnimationController _activePulseController;

  // ============================================================
  // GAME & ANIMATION STATE VARIABLES
  // ============================================================
  int diceNumber = 1;
  int player1Position = 1;
  int player2Position = 1;

  int currentPlayer = 1; // 1 = Player 1, 2 = Player 2 (or Robot)
  bool gameOver = false;
  bool isRolling = false;
  bool isAnimatingMove = false;
  bool isLuckyEventRunning = false;
  String gameMessage = "";

  // Dynamic Special Movement Animation State
  int? activeLadderStart;
  int? activeSnakeHead;
  int? animatedPlayerNumber;
  Offset? _animatedTokenOffset;

  // Lucky Tile Buff States per Player
  bool player1HasShield = false;
  bool player2HasShield = false;
  bool player1LuckyDice = false;
  bool player2LuckyDice = false;

  @override
  void initState() {
    super.initState();
    gameMessage = "${widget.player1Name}'s turn! Tap dice to roll.";

    // 1. Dice roll rotation & scale animation controller
    _diceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    // 2. Ladder climb & snake slide translation controller
    _specialMoveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // 3. Snake wiggle / pre-bite controller
    _snakeWiggleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    // 4. Subtle ambient pulsing glow for the active player token
    _activePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _stopAllSounds();

    _diceRollPlayer.dispose();
    _diceResultPlayer.dispose();
    _ladderPlayer.dispose();
    _snakeHissPlayer.dispose();
    _snakeBitePlayer.dispose();

    _diceController.dispose();
    _specialMoveController.dispose();
    _snakeWiggleController.dispose();
    _activePulseController.dispose();

    super.dispose();
  }

  // ============================================================
  // AUDIO METHODS (Safe & Non-blocking)
  // ============================================================
  Future<void> _playDiceRollSound() async {
    try {
      await _diceRollPlayer.stop();
      await _diceRollPlayer.play(AssetSource('sounds/dice_roll.mp3'));
    } catch (e) {
      debugPrint("Dice roll audio error: $e");
    }
  }

  Future<void> _playDiceResultSound() async {
    try {
      await _diceResultPlayer.stop();
      await _diceResultPlayer.play(AssetSource('sounds/dice_result.mp3'));
    } catch (e) {
      debugPrint("Dice result audio error: $e");
    }
  }

  Future<void> _playLadderSound() async {
    try {
      await _ladderPlayer.stop();
      await _ladderPlayer.play(AssetSource('sounds/ladder_climb.mp3'));
    } catch (e) {
      debugPrint("Ladder climb audio error: $e");
    }
  }

  Future<void> _playSnakeHissSound() async {
    try {
      await _snakeHissPlayer.stop();
      await _snakeHissPlayer.play(AssetSource('sounds/snake_hiss.mp3'));
    } catch (e) {
      debugPrint("Snake hiss audio error: $e");
    }
  }

  Future<void> _playSnakeBiteSound() async {
    try {
      await _snakeBitePlayer.stop();
      await _snakeBitePlayer.play(AssetSource('sounds/snake_bite.mp3'));
    } catch (e) {
      debugPrint("Snake bite audio error: $e");
    }
  }

  Future<void> _stopAllSounds() async {
    try {
      await _diceRollPlayer.stop();
      await _diceResultPlayer.stop();
      await _ladderPlayer.stop();
      await _snakeHissPlayer.stop();
      await _snakeBitePlayer.stop();
    } catch (e) {
      debugPrint("Stop audio error: $e");
    }
  }

  // ============================================================
  // RESET / NEW GAME
  // ============================================================
  void newGame() {
    _stopAllSounds();
    _diceController.stop();
    _specialMoveController.stop();
    _snakeWiggleController.stop();

    setState(() {
      diceNumber = 1;
      player1Position = 1;
      player2Position = 1;
      currentPlayer = 1;
      gameOver = false;
      isRolling = false;
      isAnimatingMove = false;
      isLuckyEventRunning = false;
      activeLadderStart = null;
      activeSnakeHead = null;
      animatedPlayerNumber = null;
      _animatedTokenOffset = null;
      player1HasShield = false;
      player2HasShield = false;
      player1LuckyDice = false;
      player2LuckyDice = false;
      gameMessage = "${widget.player1Name}'s turn! Tap dice to roll.";
    });
  }

  // ============================================================
  // ROBOT AI TURN TRIGGER
  // ============================================================
  void _triggerRobotTurnIfNeeded() {
    if (widget.gameMode == GameMode.robot &&
        currentPlayer == 2 &&
        !gameOver &&
        !isRolling &&
        !isAnimatingMove &&
        !isLuckyEventRunning) {
      setState(() {
        gameMessage = "🤖 ${widget.player2Name} is thinking...";
      });

      // Natural delay before robot rolls
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted &&
            currentPlayer == 2 &&
            !gameOver &&
            !isRolling &&
            !isAnimatingMove &&
            !isLuckyEventRunning) {
          rollDice();
        }
      });
    }
  }

  // ============================================================
  // INTERACTIVE TAP-TO-ROLL DICE ANIMATION
  // ============================================================
  Future<void> rollDice() async {
    // Prevent double taps or rolls while animations are running
    if (gameOver || isRolling || isAnimatingMove || isLuckyEventRunning) {
      return;
    }

    final pName = currentPlayer == 1 ? widget.player1Name : widget.player2Name;

    setState(() {
      isRolling = true;
      gameMessage = "$pName is rolling the dice...";
    });

    // 1. Start dice rotation & scaling animation
    _diceController.repeat();

    // 2. Play dice rolling sound effect
    _playDiceRollSound();

    // 3. Rapidly cycle face numbers during roll (~750ms total)
    const int rollSteps = 8;
    const int stepDelayMs = 90;
    for (int i = 0; i < rollSteps; i++) {
      await Future.delayed(const Duration(milliseconds: stepDelayMs));
      if (!mounted) return;
      setState(() {
        diceNumber = Random().nextInt(6) + 1;
      });
    }

    // 4. Stop roll sound & animation
    try {
      await _diceRollPlayer.stop();
    } catch (_) {}

    _diceController.stop();
    _diceController.reset();

    // 5. Final dice outcome (with Lucky Dice +1 bonus if active)
    final int baseDice = Random().nextInt(6) + 1;
    int finalDice = baseDice;

    final bool hasLuckyDice =
        currentPlayer == 1 ? player1LuckyDice : player2LuckyDice;
    if (hasLuckyDice) {
      finalDice = min(baseDice + 1, 6);
      if (currentPlayer == 1) {
        player1LuckyDice = false;
      } else {
        player2LuckyDice = false;
      }
      debugPrint("🎲 Lucky Dice applied for $pName: $baseDice + 1 = $finalDice");
    }

    if (!mounted) return;

    setState(() {
      diceNumber = finalDice;
    });

    // 6. Play dice landing / result sound
    _playDiceResultSound();

    isRolling = false;

    // 7. Proceed to step-by-step player movement
    await _executePlayerTurn(finalDice);
  }

  // ============================================================
  // STEP-BY-STEP PLAYER MOVEMENT & SPECIAL ANIMATION FLOW
  // ============================================================
  Future<void> _executePlayerTurn(int roll) async {
    final int startPos =
        currentPlayer == 1 ? player1Position : player2Position;
    final String pName =
        currentPlayer == 1 ? widget.player1Name : widget.player2Name;

    // Boundary check: cannot exceed square 100
    if (startPos + roll > 100) {
      setState(() {
        gameMessage = "$pName needed ${100 - startPos} to win! Turn skipped.";
        currentPlayer = currentPlayer == 1 ? 2 : 1;
      });
      _triggerRobotTurnIfNeeded();
      return;
    }

    setState(() {
      isAnimatingMove = true;
    });

    // ----------------------------------------------------------
    // STEP A: ANIMATE TOKEN CELL-BY-CELL
    // ----------------------------------------------------------
    int currentStep = startPos;
    for (int i = 1; i <= roll; i++) {
      currentStep++;
      if (!mounted) return;

      setState(() {
        if (currentPlayer == 1) {
          player1Position = currentStep;
        } else {
          player2Position = currentStep;
        }
        gameMessage = "$pName stepped to square $currentStep.";
      });

      // Step delay for visual movement
      await Future.delayed(const Duration(milliseconds: 140));

      // IMMEDIATE WINNER CHECK AT 100
      if (currentStep == 100) {
        setState(() {
          gameOver = true;
          isAnimatingMove = false;
          gameMessage = "🏆 $pName Wins the Game!";
        });
        _showWinnerDialog(pName);
        return;
      }
    }

    // Short pause after stepping finishes
    await Future.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    int finalDestination = currentStep;

    // ----------------------------------------------------------
    // STEP B: LADDER DETECTION & CLIMB ANIMATION
    // ----------------------------------------------------------
    if (ladders.containsKey(finalDestination)) {
      final int topSquare = ladders[finalDestination]!;

      setState(() {
        activeLadderStart = finalDestination;
        animatedPlayerNumber = currentPlayer;
        gameMessage = "🪜 Great! $pName found a Ladder! Climbing $finalDestination ➔ $topSquare...";
      });

      // Play ladder climb audio
      _playLadderSound();

      final double boardSize = _lastBoardSize;
      final double cellDim = boardSize / 10;
      final Offset bottomCenter = _getCellCenter(finalDestination, cellDim);
      final Offset topCenter = _getCellCenter(topSquare, cellDim);

      // Animate token along the ladder vector
      _specialMoveController.reset();
      final Animation<double> climbCurve = CurvedAnimation(
        parent: _specialMoveController,
        curve: Curves.easeInOutCubic,
      );

      final Completer<void> ladderCompleter = Completer<void>();
      void listener() {
        if (!mounted) return;
        setState(() {
          _animatedTokenOffset =
              Offset.lerp(bottomCenter, topCenter, climbCurve.value);
        });
      }

      climbCurve.addListener(listener);
      _specialMoveController.forward().then((_) {
        climbCurve.removeListener(listener);
        ladderCompleter.complete();
      });

      await ladderCompleter.future;
      if (!mounted) return;

      try {
        await _ladderPlayer.stop();
      } catch (_) {}

      finalDestination = topSquare;

      setState(() {
        if (currentPlayer == 1) {
          player1Position = topSquare;
        } else {
          player2Position = topSquare;
        }
        activeLadderStart = null;
        animatedPlayerNumber = null;
        _animatedTokenOffset = null;
        gameMessage = "🪜 $pName climbed to square $topSquare!";
      });

      // WIN CHECK AT TOP OF LADDER
      if (topSquare == 100) {
        setState(() {
          gameOver = true;
          isAnimatingMove = false;
        });
        _showWinnerDialog(pName);
        return;
      }

      await Future.delayed(const Duration(milliseconds: 250));
    }
    // ----------------------------------------------------------
    // STEP C: SNAKE DETECTION (WITH SHIELD PROTECTION CHECK)
    // ----------------------------------------------------------
    else if (snakes.containsKey(finalDestination)) {
      final bool hasShield =
          currentPlayer == 1 ? player1HasShield : player2HasShield;

      // 🛡️ SHIELD DEFENSE ACTIVE!
      if (hasShield) {
        setState(() {
          if (currentPlayer == 1) {
            player1HasShield = false;
          } else {
            player2HasShield = false;
          }
          gameMessage = "🛡️ SHIELD BLOCKED THE SNAKE at square $finalDestination!";
        });

        // Wiggle snake briefly to show thwarted attack
        _snakeWiggleController.forward(from: 0.0);
        _playSnakeHissSound();
        await Future.delayed(const Duration(milliseconds: 350));
        try {
          await _snakeHissPlayer.stop();
        } catch (_) {}

        // Show Shield Blocked Popup
        await _showLuckyEventDialog(
          title: "SHIELD BLOCKED!",
          icon: "🛡️",
          description:
              "Snake attack blocked at square $finalDestination!\n$pName is safe and does not slide down!",
          primaryColor: const Color(0xFF00E5FF),
          secondaryColor: const Color(0xFF0091EA),
        );

        // Player stays safely on the snake mouth cell!
        await Future.delayed(const Duration(milliseconds: 200));
      }
      // NO SHIELD — FULL SNAKE BITE & SLIDE ANIMATION
      else {
        final int tailSquare = snakes[finalDestination]!;

        setState(() {
          activeSnakeHead = finalDestination;
          animatedPlayerNumber = currentPlayer;
          gameMessage = "🐍 Oh no! Snake bit $pName at $finalDestination!";
        });

        // 1. Play snake hiss sound
        _playSnakeHissSound();

        // 2. Snake head wiggle & token shake
        _snakeWiggleController.forward(from: 0.0);
        await Future.delayed(const Duration(milliseconds: 320));
        if (!mounted) return;

        // 3. Play bite sound
        _playSnakeBiteSound();

        final double boardSize = _lastBoardSize;
        final double cellDim = boardSize / 10;
        final Offset headCenter = _getCellCenter(finalDestination, cellDim);
        final Offset tailCenter = _getCellCenter(tailSquare, cellDim);

        // 4. Animate token sliding down snake spline
        _specialMoveController.reset();
        final Animation<double> slideCurve = CurvedAnimation(
          parent: _specialMoveController,
          curve: Curves.easeInOutQuad,
        );

        final Completer<void> snakeCompleter = Completer<void>();
        void listener() {
          if (!mounted) return;
          final double t = slideCurve.value;
          setState(() {
            _animatedTokenOffset = _getSnakeSplinePoint(
              headCenter,
              tailCenter,
              cellDim,
              t,
              isBoss: finalDestination == 98,
            );
          });
        }

        slideCurve.addListener(listener);
        _specialMoveController.forward().then((_) {
          slideCurve.removeListener(listener);
          snakeCompleter.complete();
        });

        await snakeCompleter.future;
        if (!mounted) return;

        try {
          await _snakeHissPlayer.stop();
          await _snakeBitePlayer.stop();
        } catch (_) {}

        finalDestination = tailSquare;

        setState(() {
          if (currentPlayer == 1) {
            player1Position = tailSquare;
          } else {
            player2Position = tailSquare;
          }
          activeSnakeHead = null;
          animatedPlayerNumber = null;
          _animatedTokenOffset = null;
          gameMessage = "🐍 $pName slid down to square $tailSquare!";
        });

        await Future.delayed(const Duration(milliseconds: 250));
      }
    }

    if (!mounted) return;

    // ----------------------------------------------------------
    // STEP D: ⭐ LUCKY TILE EVENTS ⭐ (Only upon exact landing!)
    // ----------------------------------------------------------
    if (luckyTilePositions.contains(finalDestination)) {
      // 1. ⚡ TURBO TILE (Square 12)
      if (finalDestination == turboTile) {
        await _showLuckyEventDialog(
          title: "TURBO TILE!",
          icon: "⚡",
          description: "You're on fire!\n$pName gets an EXTRA ROLL!",
          primaryColor: const Color(0xFFFFB300),
          secondaryColor: const Color(0xFFFF6F00),
        );

        if (!mounted) return;

        setState(() {
          isAnimatingMove = false;
          gameMessage = "⚡ TURBO! $pName rolls again!";
        });

        // Same player rolls again immediately without turn change
        if (widget.gameMode == GameMode.robot && currentPlayer == 2) {
          _triggerRobotTurnIfNeeded();
        }
        return;
      }

      // 2. 🛡️ SHIELD TILE (Square 25)
      else if (finalDestination == shieldTile) {
        setState(() {
          if (currentPlayer == 1) {
            player1HasShield = true;
          } else {
            player2HasShield = true;
          }
        });

        await _showLuckyEventDialog(
          title: "SHIELD ACTIVATED!",
          icon: "🛡️",
          description: "Protection granted!\nYour next snake attack is blocked!",
          primaryColor: const Color(0xFF00E5FF),
          secondaryColor: const Color(0xFF0288D1),
        );
      }

      // 3. 🎁 BONUS TILE (Square 38) -> Move forward +3 cells
      else if (finalDestination == bonusTile) {
        await _showLuckyEventDialog(
          title: "BONUS TILE!",
          icon: "🎁",
          description: "Lucky step!\n$pName moves forward +3 spaces!",
          primaryColor: const Color(0xFF00E676),
          secondaryColor: const Color(0xFF2E7D32),
        );

        if (!mounted) return;

        // Step forward 3 cells
        int bonusPos = finalDestination;
        for (int b = 1; b <= 3; b++) {
          if (bonusPos < 100) {
            bonusPos++;
            if (!mounted) return;
            setState(() {
              if (currentPlayer == 1) {
                player1Position = bonusPos;
              } else {
                player2Position = bonusPos;
              }
              gameMessage = "🎁 Bonus: $pName moving... ($bonusPos)";
            });
            await Future.delayed(const Duration(milliseconds: 140));

            if (bonusPos == 100) {
              setState(() {
                gameOver = true;
                isAnimatingMove = false;
              });
              _showWinnerDialog(pName);
              return;
            }
          }
        }

        // Check if bonus movement landed on a ladder
        if (ladders.containsKey(bonusPos)) {
          final int top = ladders[bonusPos]!;
          setState(() {
            if (currentPlayer == 1) {
              player1Position = top;
            } else {
              player2Position = top;
            }
            gameMessage = "🪜 $pName landed on a Ladder at $bonusPos ➔ $top!";
          });
        }
      }

      // 4. 🔄 REVERSE TILE (Square 53) -> Move backward -3 cells
      else if (finalDestination == reverseTile) {
        await _showLuckyEventDialog(
          title: "REVERSE TILE!",
          icon: "🔄",
          description: "Step backward!\n$pName moves back 3 spaces!",
          primaryColor: const Color(0xFFE040FB),
          secondaryColor: const Color(0xFF7B1FA2),
        );

        if (!mounted) return;

        // Step backward 3 cells
        int revPos = finalDestination;
        for (int r = 1; r <= 3; r++) {
          if (revPos > 1) {
            revPos--;
            if (!mounted) return;
            setState(() {
              if (currentPlayer == 1) {
                player1Position = revPos;
              } else {
                player2Position = revPos;
              }
              gameMessage = "🔄 Reverse: $pName moving back... ($revPos)";
            });
            await Future.delayed(const Duration(milliseconds: 140));
          }
        }
      }

      // 5. 🎲 LUCKY DICE TILE (Square 76) -> Next roll gets +1 bonus
      else if (finalDestination == luckyDiceTile) {
        setState(() {
          if (currentPlayer == 1) {
            player1LuckyDice = true;
          } else {
            player2LuckyDice = true;
          }
        });

        await _showLuckyEventDialog(
          title: "LUCKY DICE TILE!",
          icon: "🎲",
          description: "Loaded dice!\n$pName's next roll gets a +1 bonus!",
          primaryColor: const Color(0xFFFF4081),
          secondaryColor: const Color(0xFFC2185B),
        );
      }
    }

    if (!mounted) return;

    // ----------------------------------------------------------
    // STEP E: TURN COMPLETION & SWITCHING
    // ----------------------------------------------------------
    setState(() {
      isAnimatingMove = false;
      currentPlayer = currentPlayer == 1 ? 2 : 1;
      final nextPlayerName =
          currentPlayer == 1 ? widget.player1Name : widget.player2Name;
      gameMessage = "$nextPlayerName's turn! Tap dice to roll.";
    });

    // Invoke automated robot turn if applicable
    _triggerRobotTurnIfNeeded();
  }

  // ============================================================
  // ANIMATED LUCKY TILE EVENT POPUP
  // ============================================================
  Future<void> _showLuckyEventDialog({
    required String title,
    required String icon,
    required String description,
    required Color primaryColor,
    required Color secondaryColor,
  }) async {
    if (!mounted) return;

    setState(() {
      isLuckyEventRunning = true;
    });

    final bool isRobotTurn =
        widget.gameMode == GameMode.robot && currentPlayer == 2;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        // Auto-dismiss for Robot AI so human does not have to click
        if (isRobotTurn) {
          Future.delayed(const Duration(milliseconds: 1900), () {
            if (dialogContext.mounted) {
              Navigator.pop(dialogContext);
            }
          });
        }

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.7, end: 1.0),
            duration: const Duration(milliseconds: 380),
            curve: Curves.elasticOut,
            builder: (context, scale, child) {
              return Transform.scale(
                scale: scale,
                child: child,
              );
            },
            child: Container(
              constraints: const BoxConstraints(maxWidth: 380),
              padding: const EdgeInsets.fromLTRB(26, 28, 26, 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF1B143A),
                    primaryColor.withValues(alpha: 0.28),
                    const Color(0xFF0F0A24),
                  ],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: primaryColor,
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.55),
                    blurRadius: 32,
                    spreadRadius: 2,
                  ),
                  const BoxShadow(
                    color: Colors.black87,
                    blurRadius: 40,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icon badge with glowing background
                  Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [secondaryColor, primaryColor],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.65),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(icon, style: const TextStyle(fontSize: 38)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  // Continue Button
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 6,
                      ),
                      child: Text(
                        isRobotTurn ? "AUTO CONTINUING..." : "CONTINUE",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (mounted) {
      setState(() {
        isLuckyEventRunning = false;
      });
    }
  }

  // ============================================================
  // WINNER CELEBRATION DIALOG
  // ============================================================
  void _showWinnerDialog(String winnerName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFF1B143A),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: const Color(0xFFFFD166),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD166).withValues(alpha: 0.35),
                  blurRadius: 30,
                  spreadRadius: 2,
                ),
                const BoxShadow(
                  color: Colors.black87,
                  blurRadius: 40,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Trophy with radiant glow
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFFFFE082), Color(0xFFFFA000)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFD166).withValues(alpha: 0.5),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text("🏆", style: TextStyle(fontSize: 44)),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  "CHAMPION!",
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                    color: Color(0xFFFFD166),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "$winnerName Wins!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "First to conquer square 100!",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFB8B4D9),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          newGame();
                        },
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text("PLAY AGAIN"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Navigator.pop(context); // Back to GameModeScreen
                        },
                        icon: const Icon(Icons.menu_rounded, size: 18),
                        label: const Text("MODES"),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFFD166),
                          side: const BorderSide(
                            color: Color(0xFFFFD166),
                            width: 1.4,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // ZIG-ZAG BOARD NUMBERING FORMULA (1 to 100)
  // ============================================================
  int getBoxNumber(int index) {
    final int row = index ~/ 10;
    final int column = index % 10;
    final int rowFromBottom = 9 - row;

    if (rowFromBottom % 2 == 0) {
      // Even row from bottom: Left to Right
      return rowFromBottom * 10 + column + 1;
    } else {
      // Odd row from bottom: Right to Left
      return rowFromBottom * 10 + (10 - column);
    }
  }

  // ============================================================
  // CELL CENTER HELPER (For Stack Tokens & Animations)
  // ============================================================
  static Offset _getCellCenter(int boxNumber, double cellSize) {
    final int zeroBased = boxNumber - 1;
    final int rowFromBottom = zeroBased ~/ 10;
    final int colInRow = zeroBased % 10;
    final int col = (rowFromBottom % 2 == 0) ? colInRow : (9 - colInRow);
    final int row = 9 - rowFromBottom;

    return Offset((col + 0.5) * cellSize, (row + 0.5) * cellSize);
  }

  // Calculate position along sinusoidal snake curve
  static Offset _getSnakeSplinePoint(
    Offset pHead,
    Offset pTail,
    double cellSize,
    double t, {
    bool isBoss = false,
  }) {
    final diff = pTail - pHead;
    final dist = diff.distance;
    if (dist == 0) return pHead;

    final u = diff / dist;
    final n = Offset(-u.dy, u.dx);
    if (isBoss) {
      final wave = sin(t * pi * 4.0) * (cellSize * 0.55) * (1.0 - t * 0.20);
      return pHead + diff * t + n * wave;
    }
    final wave = sin(t * pi * 3.2) * (cellSize * 0.32) * (1.0 - t * 0.25);
    return pHead + diff * t + n * wave;
  }

  double _lastBoardSize = 360.0;

  // ============================================================
  // PREMIUM 3D PLAYER TOKEN WIDGET
  // ============================================================
  Widget buildPremiumPlayerToken({
    required int playerNumber,
    required bool isRobot,
    required bool isTurn,
    double size = 26,
  }) {
    final bool isP1 = playerNumber == 1;

    // Beveled metallic ring
    final outerGradient = isP1
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFD54F), Color(0xFFB78103), Color(0xFFFFE082)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF80DEEA), Color(0xFF00838F), Color(0xFFE0F7FA)],
          );

    // Gem disk
    final innerGradient = isP1
        ? const RadialGradient(
            center: Alignment(-0.35, -0.35),
            radius: 0.85,
            colors: [Color(0xFFAB47BC), Color(0xFF7B1FA2), Color(0xFF4A148C)],
          )
        : const RadialGradient(
            center: Alignment(-0.35, -0.35),
            radius: 0.85,
            colors: [Color(0xFF26C6DA), Color(0xFF0097A7), Color(0xFF006064)],
          );

    return AnimatedBuilder(
      animation: _activePulseController,
      builder: (context, child) {
        final double pulseScale =
            isTurn ? (1.0 + _activePulseController.value * 0.12) : 1.0;
        final double glowBlur =
            isTurn ? (6.0 + _activePulseController.value * 6.0) : 3.0;

        return Transform.scale(
          scale: pulseScale,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: outerGradient,
              boxShadow: [
                BoxShadow(
                  color: isTurn
                      ? (isP1
                          ? const Color(0xFFBA68C8).withValues(alpha: 0.7)
                          : const Color(0xFF4DD0E1).withValues(alpha: 0.7))
                      : Colors.black45,
                  blurRadius: glowBlur,
                  spreadRadius: isTurn ? 1.5 : 0.0,
                  offset: const Offset(1.0, 2.0),
                ),
              ],
            ),
            padding: EdgeInsets.all(size * 0.08),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: innerGradient,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Specular Gloss Highlight
                  Positioned(
                    top: size * 0.04,
                    child: Container(
                      width: size * 0.55,
                      height: size * 0.25,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(size),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.65),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Label / Robot Icon
                  if (isRobot && !isP1)
                    Icon(
                      Icons.smart_toy_rounded,
                      color: Colors.white,
                      size: size * 0.52,
                    )
                  else
                    Text(
                      isP1 ? "P1" : "P2",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: size * 0.44,
                        letterSpacing: -0.5,
                        shadows: const [
                          Shadow(
                            color: Colors.black87,
                            blurRadius: 2,
                            offset: Offset(0.5, 0.5),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // INTERACTIVE 3D ANIMATED DICE WIDGET (TAP-TO-ROLL)
  // ============================================================
  Widget buildInteractiveDice() {
    final bool canTap =
        !gameOver && !isRolling && !isAnimatingMove && !isLuckyEventRunning;

    return AnimatedBuilder(
      animation: _diceController,
      builder: (context, child) {
        // Dynamic roll rotation & bounce scale
        final double angle = _diceController.value * pi * 4;
        final double scale =
            isRolling ? (1.0 + sin(_diceController.value * pi * 3) * 0.18) : 1.0;

        return GestureDetector(
          onTap: canTap ? rollDice : null,
          child: Transform.scale(
            scale: scale,
            child: Transform.rotate(
              angle: isRolling ? angle : 0.0,
              child: Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFF0EBF8),
                      Color(0xFFDED6EE),
                    ],
                  ),
                  border: Border.all(
                    color: canTap
                        ? const Color(0xFFFFD166)
                        : Colors.white.withValues(alpha: 0.4),
                    width: canTap ? 2.4 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: canTap
                          ? const Color(0xFFFFD166).withValues(alpha: 0.45)
                          : Colors.black38,
                      blurRadius: canTap ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(7),
                child: _buildDiceDots(diceNumber),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDiceDots(int number) {
    // 3x3 Grid pattern for standard dice pips
    final List<List<bool>> patterns = {
      1: [
        [false, false, false],
        [false, true, false],
        [false, false, false],
      ],
      2: [
        [true, false, false],
        [false, false, false],
        [false, false, true],
      ],
      3: [
        [true, false, false],
        [false, true, false],
        [false, false, true],
      ],
      4: [
        [true, false, true],
        [false, false, false],
        [true, false, true],
      ],
      5: [
        [true, false, true],
        [false, true, false],
        [true, false, true],
      ],
      6: [
        [true, false, true],
        [true, false, true],
        [true, false, true],
      ],
    }[number] ??
        [
          [false, false, false],
          [false, true, false],
          [false, false, false],
        ];

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: patterns.map((row) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: row.map((hasPip) {
            return Container(
              width: 9.5,
              height: 9.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasPip
                    ? (number == 1
                        ? const Color(0xFFD32F2F)
                        : const Color(0xFF281E52))
                    : Colors.transparent,
                boxShadow: hasPip
                    ? [
                        const BoxShadow(
                          color: Colors.black26,
                          blurRadius: 1,
                          offset: Offset(0.5, 1.0),
                        ),
                      ]
                    : [],
              ),
            );
          }).toList(),
        );
      }).toList(),
    );
  }

  // ============================================================
  // COMPACT MODERN PLAYER CARD (WITH ACTIVE SHIELD & LUCKY DICE CHIPS)
  // ============================================================
  Widget buildPlayerCard({
    required String playerName,
    required int position,
    required int playerNumber,
    required bool isCurrent,
    required bool hasShield,
    required bool hasLuckyDice,
  }) {
    final bool isP1 = playerNumber == 1;
    final themeColor =
        isP1 ? const Color(0xFFAB47BC) : const Color(0xFF26C6DA);

    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isCurrent
              ? const Color(0xFF231A47).withValues(alpha: 0.95)
              : const Color(0xFF161033).withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent ? const Color(0xFFFFD166) : Colors.white12,
            width: isCurrent ? 2.0 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isCurrent
                  ? const Color(0xFFFFD166).withValues(alpha: 0.25)
                  : Colors.black26,
              blurRadius: isCurrent ? 12 : 4,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            buildPremiumPlayerToken(
              playerNumber: playerNumber,
              isRobot: widget.gameMode == GameMode.robot && !isP1,
              isTurn: isCurrent && !gameOver,
              size: 26,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          playerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isCurrent ? Colors.white : themeColor,
                          ),
                        ),
                      ),
                      if (isCurrent && !gameOver)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD166),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            "TURN",
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1B143A),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        "Square: $position / 100",
                        style: TextStyle(
                          fontSize: 11,
                          color: isCurrent ? const Color(0xFFFFD166) : Colors.white60,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Active Shield Chip
                      if (hasShield)
                        Container(
                          margin: const EdgeInsets.only(left: 3),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(0xFF00E5FF),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            "🛡️",
                            style: TextStyle(fontSize: 9),
                          ),
                        ),
                      // Active Lucky Dice Chip
                      if (hasLuckyDice)
                        Container(
                          margin: const EdgeInsets.only(left: 3),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF4081).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(0xFFFF4081),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            "🎲 +1",
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFFF80AB),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================
  @override
  Widget build(BuildContext context) {
    final modeLabel = widget.gameMode == GameMode.robot
        ? "vs Robot 🤖"
        : "Pass & Play 👥";

    return Scaffold(
      body: PremiumGameBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Calculate responsive square board size
              final double maxBoardWidth = constraints.maxWidth - 16;
              final double maxBoardHeight = constraints.maxHeight - 168;
              final double boardSize =
                  min(maxBoardWidth, maxBoardHeight).clamp(240.0, 560.0);
              _lastBoardSize = boardSize;

              return Column(
                children: [
                  // ==================================================
                  // 1. TOP APP BAR / HEADER
                  // ==================================================
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: "Back to Modes",
                          icon: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: Colors.white, size: 20),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6C5CE7).withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFFFD166).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            "Snake & Ladder ($modeLabel)",
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: "Restart Game",
                          icon: const Icon(Icons.refresh_rounded,
                              color: Color(0xFFFFD166), size: 22),
                          onPressed: newGame,
                        ),
                      ],
                    ),
                  ),

                  // ==================================================
                  // 2. COMPACT PLAYER SCORE CARDS
                  // ==================================================
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Row(
                      children: [
                        buildPlayerCard(
                          playerName: widget.player1Name,
                          position: player1Position,
                          playerNumber: 1,
                          isCurrent: currentPlayer == 1 && !gameOver,
                          hasShield: player1HasShield,
                          hasLuckyDice: player1LuckyDice,
                        ),
                        buildPlayerCard(
                          playerName: widget.player2Name,
                          position: player2Position,
                          playerNumber: 2,
                          isCurrent: currentPlayer == 2 && !gameOver,
                          hasShield: player2HasShield,
                          hasLuckyDice: player2LuckyDice,
                        ),
                      ],
                    ),
                  ),

                  // ==================================================
                  // 3. LARGE RESPONSIVE BOARD CONTAINER
                  // ==================================================
                  Expanded(
                    child: Center(
                      child: Container(
                        width: boardSize,
                        height: boardSize,
                        margin: const EdgeInsets.all(4),
                        padding: const EdgeInsets.all(4.5),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF3E2723), // Deep mahogany outer frame
                              Color(0xFF271915),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFFFD166).withValues(alpha: 0.75),
                            width: 1.8, // Imperial brass inner bezel
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black54,
                              blurRadius: 18,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Stack(
                            children: [
                              // ------------------------------------
                              // LAYER 2: 100 CELLS + NUMBERS + LUCKY TILES
                              // ------------------------------------
                              GridView.builder(
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 10,
                                ),
                                itemCount: 100,
                                itemBuilder: (context, index) {
                                  final int boxNumber = getBoxNumber(index);

                                  final bool isStart = boxNumber == 1;
                                  final bool isFinish = boxNumber == 100;
                                  final bool isLadderStart =
                                      ladders.containsKey(boxNumber);
                                  final bool isSnakeHead =
                                      snakes.containsKey(boxNumber);

                                  // Check Lucky Tiles
                                  final bool isTurbo = boxNumber == turboTile;
                                  final bool isShield = boxNumber == shieldTile;
                                  final bool isBonus = boxNumber == bonusTile;
                                  final bool isReverse = boxNumber == reverseTile;
                                  final bool isLuckyDice = boxNumber == luckyDiceTile;

                                  // Tile Background Color
                                  Color cellColor;
                                  Color borderColor = const Color(0xFF8D6E63).withValues(alpha: 0.35);
                                  double borderWidth = 0.45;

                                  if (isFinish) {
                                    cellColor = const Color(0xFFFFE082); // Gold Crown 100
                                  } else if (isStart) {
                                    cellColor = const Color(0xFFC8E6C9); // Mint Start
                                  } else if (isLadderStart) {
                                    cellColor = const Color(0xFFE8F5E9); // Ladder base
                                  } else if (isSnakeHead) {
                                    cellColor = const Color(0xFFFFEBEE); // Snake mouth
                                  }
                                  // Lucky Tiles distinctive styling
                                  else if (isTurbo) {
                                    cellColor = const Color(0xFFFFF8E1); // Turbo gold
                                    borderColor = const Color(0xFFFFB300);
                                    borderWidth = 1.2;
                                  } else if (isShield) {
                                    cellColor = const Color(0xFFE0F7FA); // Shield cyan
                                    borderColor = const Color(0xFF00E5FF);
                                    borderWidth = 1.2;
                                  } else if (isBonus) {
                                    cellColor = const Color(0xFFE8F5E9); // Bonus mint
                                    borderColor = const Color(0xFF00E676);
                                    borderWidth = 1.2;
                                  } else if (isReverse) {
                                    cellColor = const Color(0xFFF3E5F5); // Reverse purple
                                    borderColor = const Color(0xFFE040FB);
                                    borderWidth = 1.2;
                                  } else if (isLuckyDice) {
                                    cellColor = const Color(0xFFFCE4EC); // Lucky dice rose
                                    borderColor = const Color(0xFFFF4081);
                                    borderWidth = 1.2;
                                  } else if (index % 2 == 0) {
                                    cellColor = const Color(0xFFFFFDF5); // Warm cream
                                  } else {
                                    cellColor = const Color(0xFFF7F3FD); // Soft lavender
                                  }

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: cellColor,
                                      border: Border.all(
                                        color: borderColor,
                                        width: borderWidth,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        // Cell Number Label (always readable)
                                        Positioned(
                                          top: 1.5,
                                          left: 2.5,
                                          child: Text(
                                            "$boxNumber",
                                            style: TextStyle(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                              color: isFinish
                                                  ? const Color(0xFF4A148C)
                                                  : (isTurbo
                                                      ? const Color(0xFFE65100)
                                                      : (isShield
                                                          ? const Color(0xFF006064)
                                                          : (isBonus
                                                              ? const Color(0xFF1B5E20)
                                                              : (isReverse
                                                                  ? const Color(0xFF4A148C)
                                                                  : (isLuckyDice
                                                                      ? const Color(0xFF880E4F)
                                                                      : const Color(0xFF261D4E)))))),
                                            ),
                                          ),
                                        ),

                                        // Subtle corner icons for standard elements
                                        if (isLadderStart)
                                          const Positioned(
                                            bottom: 1,
                                            right: 2,
                                            child: Text("🪜",
                                                style: TextStyle(fontSize: 9.5)),
                                          ),
                                        if (isSnakeHead)
                                          const Positioned(
                                            bottom: 1,
                                            right: 2,
                                            child: Text("🐍",
                                                style: TextStyle(fontSize: 9.5)),
                                          ),
                                        if (isFinish)
                                          const Center(
                                            child: Text("👑",
                                                style: TextStyle(fontSize: 16)),
                                          ),
                                        if (isStart)
                                          const Center(
                                            child: Text(
                                              "START",
                                              style: TextStyle(
                                                fontSize: 7.0,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF2E7D32),
                                              ),
                                            ),
                                          ),

                                        // ⭐ LUCKY TILE ICONS & MINI LABELS ⭐
                                        if (isTurbo)
                                          const Center(
                                            child: Text("⚡",
                                                style: TextStyle(fontSize: 13)),
                                          ),
                                        if (isShield)
                                          const Center(
                                            child: Text("🛡️",
                                                style: TextStyle(fontSize: 12)),
                                          ),
                                        if (isBonus)
                                          const Center(
                                            child: Text("🎁",
                                                style: TextStyle(fontSize: 12)),
                                          ),
                                        if (isReverse)
                                          const Center(
                                            child: Text("🔄",
                                                style: TextStyle(fontSize: 12)),
                                          ),
                                        if (isLuckyDice)
                                          const Center(
                                            child: Text("🎲",
                                                style: TextStyle(fontSize: 12)),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                              // ------------------------------------
                              // LAYER 3: MULTI-CELL SNAKES & LADDERS PAINTER
                              // ------------------------------------
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    size: Size.square(boardSize),
                                    painter: SnakeAndLadderPainter(
                                      ladders: ladders,
                                      snakes: snakes,
                                      snakeColors: snakeColors,
                                      activeLadderStart: activeLadderStart,
                                      activeSnakeHead: activeSnakeHead,
                                      ladderGlowValue:
                                          _specialMoveController.value,
                                      snakeWiggleValue:
                                          _snakeWiggleController.value,
                                    ),
                                  ),
                                ),
                              ),

                              // ------------------------------------
                              // LAYER 4: PREMIUM PLAYER TOKENS
                              // ------------------------------------
                              Positioned.fill(
                                child: LayoutBuilder(
                                  builder: (context, boardConstraints) {
                                    final double cellDim =
                                        boardConstraints.maxWidth / 10;
                                    final p1Center =
                                        _getCellCenter(player1Position, cellDim);
                                    final p2Center =
                                        _getCellCenter(player2Position, cellDim);
                                    final bool sameCell =
                                        player1Position == player2Position;

                                    final double tokenSize =
                                        (cellDim * 0.62).clamp(18.0, 32.0);

                                    // Static or animated offsets
                                    Offset p1Offset;
                                    if (animatedPlayerNumber == 1 &&
                                        _animatedTokenOffset != null) {
                                      p1Offset = Offset(
                                        _animatedTokenOffset!.dx - tokenSize / 2,
                                        _animatedTokenOffset!.dy - tokenSize / 2,
                                      );
                                    } else {
                                      p1Offset = sameCell
                                          ? Offset(
                                              p1Center.dx - tokenSize * 0.58,
                                              p1Center.dy - tokenSize / 2)
                                          : Offset(
                                              p1Center.dx - tokenSize / 2,
                                              p1Center.dy - tokenSize / 2);
                                    }

                                    Offset p2Offset;
                                    if (animatedPlayerNumber == 2 &&
                                        _animatedTokenOffset != null) {
                                      p2Offset = Offset(
                                        _animatedTokenOffset!.dx - tokenSize / 2,
                                        _animatedTokenOffset!.dy - tokenSize / 2,
                                      );
                                    } else {
                                      p2Offset = sameCell
                                          ? Offset(
                                              p2Center.dx + tokenSize * 0.08,
                                              p2Center.dy - tokenSize / 2)
                                          : Offset(
                                              p2Center.dx - tokenSize / 2,
                                              p2Center.dy - tokenSize / 2);
                                    }

                                    return Stack(
                                      children: [
                                        // Player 1 Token
                                        Positioned(
                                          left: p1Offset.dx,
                                          top: p1Offset.dy,
                                          child: buildPremiumPlayerToken(
                                            playerNumber: 1,
                                            isRobot: false,
                                            isTurn: currentPlayer == 1 &&
                                                !gameOver,
                                            size: tokenSize,
                                          ),
                                        ),

                                        // Player 2 Token
                                        Positioned(
                                          left: p2Offset.dx,
                                          top: p2Offset.dy,
                                          child: buildPremiumPlayerToken(
                                            playerNumber: 2,
                                            isRobot: widget.gameMode ==
                                                GameMode.robot,
                                            isTurn: currentPlayer == 2 &&
                                                !gameOver,
                                            size: tokenSize,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ==================================================
                  // 4. BOTTOM INTERACTIVE DICE & STATUS CONTROLS
                  // ==================================================
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 8),
                    margin: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1438).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Tappable Animated 3D Dice (No extra roll button!)
                        buildInteractiveDice(),

                        const SizedBox(width: 14),

                        // Game Status Message Output
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isRolling
                                    ? "Rolling dice..."
                                    : (isAnimatingMove
                                        ? "Moving token..."
                                        : "Roll: $diceNumber"),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFFD166),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                gameMessage,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Quick Reset Button
                        IconButton(
                          tooltip: "Reset Game",
                          icon: const Icon(Icons.replay_rounded,
                              color: Colors.white70),
                          onPressed: newGame,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// CUSTOM PAINTER: MULTI-CELL SPANNING SNAKES & LADDERS
// ============================================================
class SnakeAndLadderPainter extends CustomPainter {
  final Map<int, int> ladders;
  final Map<int, int> snakes;
  final Map<int, Color> snakeColors;
  final int? activeLadderStart;
  final int? activeSnakeHead;
  final double ladderGlowValue;
  final double snakeWiggleValue;

  SnakeAndLadderPainter({
    required this.ladders,
    required this.snakes,
    required this.snakeColors,
    this.activeLadderStart,
    this.activeSnakeHead,
    this.ladderGlowValue = 0.0,
    this.snakeWiggleValue = 0.0,
  });

  // Calculate center offset for a box number on the 10x10 board
  Offset getCellCenter(int boxNumber, Size size) {
    final double cellSize = size.width / 10;
    final int zeroBased = boxNumber - 1;
    final int rowFromBottom = zeroBased ~/ 10;
    final int colInRow = zeroBased % 10;
    final int col = (rowFromBottom % 2 == 0) ? colInRow : (9 - colInRow);
    final int row = 9 - rowFromBottom;

    return Offset((col + 0.5) * cellSize, (row + 0.5) * cellSize);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double cellSize = size.width / 10;

    // ----------------------------------------------------------
    // 1. DRAW LADDERS (Spanning from start box to end box)
    // ----------------------------------------------------------
    for (final entry in ladders.entries) {
      final startBox = entry.key;
      final endBox = entry.value;

      final pStart = getCellCenter(startBox, size);
      final pEnd = getCellCenter(endBox, size);
      final bool isActive = activeLadderStart == startBox;

      _drawLadder(canvas, pStart, pEnd, cellSize, isActive);
    }

    // ----------------------------------------------------------
    // 2. DRAW SNAKES (Spanning from mouth/head to tail)
    // ----------------------------------------------------------
    // Draw standard snakes first
    for (final entry in snakes.entries) {
      final headBox = entry.key;
      if (headBox == 98) continue; // Rendered on top as Boss Snake
      final tailBox = entry.value;

      final pHead = getCellCenter(headBox, size);
      final pTail = getCellCenter(tailBox, size);
      final color = snakeColors[headBox] ?? const Color(0xFFC62828);
      final bool isActive = activeSnakeHead == headBox;

      _drawSnake(canvas, pHead, pTail, cellSize, color, isActive, isBoss: false);
    }

    // Render the Extra-Long Titan Boss Snake (98 -> 40)
    if (snakes.containsKey(98)) {
      final pHead = getCellCenter(98, size);
      final pTail = getCellCenter(snakes[98]!, size);
      final bool isActive = activeSnakeHead == 98;
      _drawSnake(
        canvas,
        pHead,
        pTail,
        cellSize,
        snakeColors[98] ?? const Color(0xFF311B92),
        isActive,
        isBoss: true,
      );
    }
  }

  // ============================================================
  // DRAW REALISTIC GOLDEN LADDER WITH POLISHED RAILS AND RUNGS
  // Consistent golden palette, rail thickness, rung spacing,
  // outlines, golden bolt rivets, and specular highlights.
  // ============================================================
  void _drawLadder(
    Canvas canvas,
    Offset pStart,
    Offset pEnd,
    double cellSize,
    bool isActive,
  ) {
    final diff = pEnd - pStart;
    final dist = diff.distance;
    if (dist == 0) return;

    final u = diff / dist; // Unit direction vector
    final n = Offset(-u.dy, u.dx); // Perpendicular normal vector
    final ladderHalfWidth = cellSize * 0.19;

    // Rail endpoints
    final leftStart = pStart + n * ladderHalfWidth;
    final leftEnd = pEnd + n * ladderHalfWidth;
    final rightStart = pStart - n * ladderHalfWidth;
    final rightEnd = pEnd - n * ladderHalfWidth;

    // Active Ladder Golden Aura Glow
    if (isActive) {
      final glowPaint = Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.65)
        ..strokeWidth = 10.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 6);

      canvas.drawLine(leftStart, leftEnd, glowPaint);
      canvas.drawLine(rightStart, rightEnd, glowPaint);
    }

    // 1. Soft Drop Shadow for rails
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..strokeWidth = 4.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final shadowOffset = const Offset(1.5, 2.2);
    canvas.drawLine(leftStart + shadowOffset, leftEnd + shadowOffset, shadowPaint);
    canvas.drawLine(rightStart + shadowOffset, rightEnd + shadowOffset, shadowPaint);

    // 2. Outer Deep Amber Gold Border / Rim for Rails
    final railBorderPaint = Paint()
      ..color = isActive ? const Color(0xFFFF8F00) : const Color(0xFFB78103)
      ..strokeWidth = 3.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(leftStart, leftEnd, railBorderPaint);
    canvas.drawLine(rightStart, rightEnd, railBorderPaint);

    // 3. Main Luminous Golden Rail Core
    final railMainPaint = Paint()
      ..color = isActive ? const Color(0xFFFFD54F) : const Color(0xFFFFB300)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(leftStart, leftEnd, railMainPaint);
    canvas.drawLine(rightStart, rightEnd, railMainPaint);

    // 4. Bright Specular Rail Highlight Streak
    final railHighlightPaint = Paint()
      ..color = const Color(0xFFFFF9C4)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(leftStart, leftEnd, railHighlightPaint);
    canvas.drawLine(rightStart, rightEnd, railHighlightPaint);

    // 5. Evenly Spaced Golden Rungs (Steps)
    final double rungSpacing = cellSize * 0.38;
    final int stepCount = (dist / rungSpacing).round().clamp(3, 35);

    final rungShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final rungBorderPaint = Paint()
      ..color = isActive ? const Color(0xFFFF8F00) : const Color(0xFFB78103)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final rungMainPaint = Paint()
      ..color = isActive ? const Color(0xFFFFD54F) : const Color(0xFFFFB300)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final rungHighlightPaint = Paint()
      ..color = const Color(0xFFFFF9C4)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;

    final boltPaint = Paint()
      ..color = const Color(0xFFFFD54F)
      ..style = PaintingStyle.fill;

    final boltBorderPaint = Paint()
      ..color = const Color(0xFFB78103)
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;

    for (int i = 1; i < stepCount; i++) {
      final t = i / stepCount;
      final stepCenter = pStart + u * (dist * t);
      final rLeft = stepCenter + n * ladderHalfWidth;
      final rRight = stepCenter - n * ladderHalfWidth;

      // Drop shadow
      canvas.drawLine(
        rLeft + const Offset(1, 1.6),
        rRight + const Offset(1, 1.6),
        rungShadowPaint,
      );
      // Rung border & main body
      canvas.drawLine(rLeft, rRight, rungBorderPaint);
      canvas.drawLine(rLeft, rRight, rungMainPaint);
      // Top specular highlight
      canvas.drawLine(rLeft - u * 0.5, rRight - u * 0.5, rungHighlightPaint);

      // Golden Brass Rivet / Bolt Studs at the rail joints
      canvas.drawCircle(rLeft, 1.8, boltPaint);
      canvas.drawCircle(rLeft, 1.8, boltBorderPaint);
      canvas.drawCircle(rRight, 1.8, boltPaint);
      canvas.drawCircle(rRight, 1.8, boltBorderPaint);
    }
  }

  // ============================================================
  // DRAW UNIFIED REALISTIC CURVED SNAKE
  // Shared illustration style, outline thickness, gradient shading,
  // viper head shield, vertical slit eyes, crimson forked tongue,
  // golden diamond armor scales, and golden rattle tail.
  // When isBoss == true, renders the extra-long Titan Serpent (98 -> 40)
  // with flared cobra hood and 4-wave S-curve.
  // ============================================================
  void _drawSnake(
    Canvas canvas,
    Offset pHead,
    Offset pTail,
    double cellSize,
    Color snakeColor,
    bool isActive, {
    bool isBoss = false,
  }) {
    final diff = pTail - pHead;
    final dist = diff.distance;
    if (dist == 0) return;

    final u = diff / dist;
    final n = Offset(-u.dy, u.dx); // Perpendicular normal

    // Dynamic wiggle when snake is active
    final double wigglePhase = isActive
        ? sin(snakeWiggleValue * pi * 4) * (isBoss ? 5.0 : 4.0)
        : 0.0;

    // 1. Generate smooth spine points and width profiles
    final int segments = isBoss ? 52 : 32;
    final List<Offset> spine = [];
    final List<double> widths = [];
    final List<Offset> normals = [];

    for (int i = 0; i <= segments; i++) {
      final t = i / segments;
      final double wave;
      if (isBoss) {
        wave = sin(t * pi * 4.0) * (cellSize * 0.55) * (1.0 - t * 0.20) +
            wigglePhase * (1.0 - t);
      } else {
        wave = sin(t * pi * 3.2) * (cellSize * 0.32) * (1.0 - t * 0.25) +
            wigglePhase * (1.0 - t);
      }
      final pt = pHead + diff * t + n * wave;
      spine.add(pt);

      // Cobra hood flare near the neck for boss snake
      final double hoodFlare = (isBoss && t > 0.02 && t < 0.16)
          ? sin((t - 0.02) / 0.14 * pi) * (cellSize * 0.14)
          : 0.0;

      final double baseWidth = isBoss
          ? (cellSize * 0.34) * (1.0 - t * 0.72)
          : (cellSize * 0.24) * (1.0 - t * 0.75);
      final double w = baseWidth + hoodFlare;
      widths.add(w.clamp(isBoss ? 3.5 : 2.5, cellSize * 0.48));
    }

    // Compute local normal vectors along the spine for smooth contour
    for (int i = 0; i <= segments; i++) {
      Offset tangent;
      if (i == 0) {
        tangent = spine[1] - spine[0];
      } else if (i == segments) {
        tangent = spine[segments] - spine[segments - 1];
      } else {
        tangent = spine[i + 1] - spine[i - 1];
      }
      final tDist = tangent.distance;
      final tU = tDist > 0 ? tangent / tDist : u;
      normals.add(Offset(-tU.dy, tU.dx));
    }

    // Build the snake body polygon using local normal vectors
    final Path bodyPath = Path();
    for (int i = 0; i <= segments; i++) {
      final pt = spine[i];
      final w = widths[i];
      final leftPt = pt + normals[i] * (w / 2);
      if (i == 0) {
        bodyPath.moveTo(leftPt.dx, leftPt.dy);
      } else {
        bodyPath.lineTo(leftPt.dx, leftPt.dy);
      }
    }
    for (int i = segments; i >= 0; i--) {
      final pt = spine[i];
      final w = widths[i];
      final rightPt = pt - normals[i] * (w / 2);
      bodyPath.lineTo(rightPt.dx, rightPt.dy);
    }
    bodyPath.close();

    // 2. Drop Shadow for body
    final shadowOffset = isBoss ? const Offset(2.8, 3.8) : const Offset(2.0, 3.0);
    final shadowPath = bodyPath.shift(shadowOffset);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withValues(alpha: isBoss ? 0.28 : 0.24)
        ..style = PaintingStyle.fill
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isBoss ? 3.5 : 2.5),
    );

    // Active warning glow when triggered
    if (isActive) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isBoss ? 6.0 : 4.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 6),
      );
    }

    // 3. Luxurious Multi-Tone Gradient Body Fill
    final Rect bodyBounds = bodyPath.getBounds();
    final Color topTone = Color.lerp(snakeColor, Colors.white, 0.22)!;
    final Color midTone = snakeColor;
    final Color darkTone = Color.lerp(snakeColor, Colors.black, 0.35)!;
    final Color deepTone = Color.lerp(snakeColor, Colors.black, 0.55)!;

    final List<Color> gradientColors = isBoss
        ? const [
            Color(0xFF311B92),
            Color(0xFF4A148C),
            Color(0xFF6A1B9A),
            Color(0xFF7B1FA2),
            Color(0xFF4A148C),
            Color(0xFF283593),
          ]
        : [
            topTone,
            midTone,
            darkTone,
            deepTone,
            darkTone,
            deepTone,
          ];

    final Paint bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gradientColors,
      ).createShader(bodyBounds)
      ..style = PaintingStyle.fill;

    canvas.drawPath(bodyPath, bodyPaint);

    // 4. Snake Body Outer Outline (Consistent across all snakes)
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = const Color(0xFF1B0836)
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke,
    );

    // 5. Dorsal Spine Shading Highlight
    final Path spinePath = Path();
    for (int i = 0; i <= segments; i++) {
      if (i == 0) {
        spinePath.moveTo(spine[i].dx, spine[i].dy);
      } else {
        spinePath.lineTo(spine[i].dx, spine[i].dy);
      }
    }
    final Color spineGlowColor = isBoss
        ? const Color(0xFFBA68C8).withValues(alpha: 0.45)
        : Color.lerp(snakeColor, Colors.white, 0.45)!.withValues(alpha: 0.40);

    canvas.drawPath(
      spinePath,
      Paint()
        ..color = spineGlowColor
        ..strokeWidth = cellSize * (isBoss ? 0.08 : 0.06)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // 6. Cobra Hood Markings (Only for Boss Snake near neck)
    if (isBoss) {
      final hoodCenterIdx = (segments * 0.08).round();
      final hoodPt = spine[hoodCenterIdx];
      final hoodN = normals[hoodCenterIdx];
      final hoodEyeDist = widths[hoodCenterIdx] * 0.28;

      final hoodMarkPaint = Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      canvas.drawCircle(hoodPt + hoodN * hoodEyeDist, 3.2, hoodMarkPaint);
      canvas.drawCircle(hoodPt - hoodN * hoodEyeDist, 3.2, hoodMarkPaint);
      canvas.drawCircle(
        hoodPt,
        2.0,
        Paint()
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.9)
          ..style = PaintingStyle.fill,
      );
    }

    // 7. Golden Diamond Armor Scales along the Spine (Consistent across all snakes)
    final diamondFill = Paint()
      ..color = const Color(0xFFFFD166)
      ..style = PaintingStyle.fill;
    final diamondBorder = Paint()
      ..color = const Color(0xFF4A148C)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final gemCenter = Paint()
      ..color = const Color(0xFFFF6F00)
      ..style = PaintingStyle.fill;

    final int step = isBoss ? 3 : 4;
    for (int i = 5; i < segments - 2; i += step) {
      final pt = spine[i];
      final localN = normals[i];
      final localT = Offset(localN.dy, -localN.dx);
      final scaleSize = (widths[i] * 0.38).clamp(2.5, 7.5);

      final Path diamond = Path()
        ..moveTo(pt.dx + localT.dx * scaleSize, pt.dy + localT.dy * scaleSize)
        ..lineTo(pt.dx + localN.dx * (scaleSize * 0.6),
            pt.dy + localN.dy * (scaleSize * 0.6))
        ..lineTo(pt.dx - localT.dx * scaleSize, pt.dy - localT.dy * scaleSize)
        ..lineTo(pt.dx - localN.dx * (scaleSize * 0.6),
            pt.dy - localN.dy * (scaleSize * 0.6))
        ..close();

      canvas.drawPath(diamond, diamondFill);
      canvas.drawPath(diamond, diamondBorder);
      canvas.drawCircle(pt, scaleSize * 0.25, gemCenter);
    }

    // 8. Golden Rattle Segments at Tail (Consistent across all snakes)
    final tailPt = spine[segments];
    final tailDir = (spine[segments] - spine[segments - 1]).direction;
    final rattleDir = Offset(cos(tailDir), sin(tailDir));

    final int rattleCount = isBoss ? 3 : 2;
    for (int r = 1; r <= rattleCount; r++) {
      final rPos = tailPt + rattleDir * (r * 3.2);
      final rRadius = ((isBoss ? 3.5 : 2.8) - r * 0.7).clamp(1.4, 3.5);
      canvas.drawCircle(
        rPos,
        rRadius,
        Paint()..color = const Color(0xFFFFB300),
      );
      canvas.drawCircle(
        rPos,
        rRadius,
        Paint()
          ..color = const Color(0xFF5D4037)
          ..strokeWidth = 0.7
          ..style = PaintingStyle.stroke,
      );
    }

    // 9. Sculpted Viper Head Shield (Consistent across all snakes)
    final headRadius = cellSize * (isBoss ? 0.34 : 0.26);
    final effectiveHeadPos = pHead + n * wigglePhase;
    final tongueDir = -u; // Towards front
    final headNormal = Offset(-tongueDir.dy, tongueDir.dx);

    // Head Drop Shadow
    canvas.drawCircle(
      effectiveHeadPos + const Offset(1.8, 2.6),
      headRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );

    // Active Head Glow Aura
    if (isActive) {
      canvas.drawCircle(
        effectiveHeadPos,
        headRadius * 1.35,
        Paint()
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 8),
      );
    }

    // Sculpted Viper Head Shield (Angled triangular head with flared cheeks)
    final snout = effectiveHeadPos + tongueDir * (headRadius * 1.15);
    final leftCheek = effectiveHeadPos -
        tongueDir * (headRadius * 0.55) +
        headNormal * (headRadius * 0.95);
    final rightCheek = effectiveHeadPos -
        tongueDir * (headRadius * 0.55) -
        headNormal * (headRadius * 0.95);
    final crownBack = effectiveHeadPos - tongueDir * (headRadius * 0.85);

    final Path headShield = Path()
      ..moveTo(snout.dx, snout.dy)
      ..quadraticBezierTo(
        effectiveHeadPos.dx + headNormal.dx * (headRadius * 0.8),
        effectiveHeadPos.dy + headNormal.dy * (headRadius * 0.8),
        leftCheek.dx,
        leftCheek.dy,
      )
      ..quadraticBezierTo(
        crownBack.dx + headNormal.dx * (headRadius * 0.4),
        crownBack.dy + headNormal.dy * (headRadius * 0.4),
        crownBack.dx,
        crownBack.dy,
      )
      ..quadraticBezierTo(
        crownBack.dx - headNormal.dx * (headRadius * 0.4),
        crownBack.dy - headNormal.dy * (headRadius * 0.4),
        rightCheek.dx,
        rightCheek.dy,
      )
      ..quadraticBezierTo(
        effectiveHeadPos.dx - headNormal.dx * (headRadius * 0.8),
        effectiveHeadPos.dy - headNormal.dy * (headRadius * 0.8),
        snout.dx,
        snout.dy,
      )
      ..close();

    // Head Gradient
    final Paint headPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.2),
        radius: 0.9,
        colors: isBoss
            ? const [
                Color(0xFF6A1B9A),
                Color(0xFF4A148C),
                Color(0xFF260D4D),
              ]
            : [
                topTone,
                midTone,
                deepTone,
              ],
      ).createShader(Rect.fromCircle(center: effectiveHeadPos, radius: headRadius))
      ..style = PaintingStyle.fill;

    canvas.drawPath(headShield, headPaint);

    // Head Outline (Consistent stroke width 1.3)
    canvas.drawPath(
      headShield,
      Paint()
        ..color = const Color(0xFF1B0836)
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke,
    );

    // Golden Royal Crown Crest on Forehead (Consistent across all snakes)
    final crownCenter = effectiveHeadPos - tongueDir * (headRadius * 0.15);
    final crownTip = crownCenter + tongueDir * (headRadius * 0.55);
    final crownLeft = crownCenter +
        tongueDir * (headRadius * 0.25) +
        headNormal * (headRadius * 0.45);
    final crownRight = crownCenter +
        tongueDir * (headRadius * 0.25) -
        headNormal * (headRadius * 0.45);

    final Path crownPath = Path()
      ..moveTo(crownTip.dx, crownTip.dy)
      ..lineTo(crownLeft.dx, crownLeft.dy)
      ..lineTo(crownCenter.dx, crownCenter.dy)
      ..lineTo(crownRight.dx, crownRight.dy)
      ..close();

    canvas.drawPath(
      crownPath,
      Paint()
        ..color = const Color(0xFFFFD166)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      crownPath,
      Paint()
        ..color = const Color(0xFF4A148C)
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke,
    );

    // Crimson Forked Tongue with Venomous Prongs (Consistent across all snakes)
    final tongueBase = snout;
    final double tongueWiggle =
        isActive ? sin(snakeWiggleValue * pi * 8) * 3.5 : 0.0;
    final tongueForkBase = tongueBase +
        tongueDir * (headRadius * 1.15) +
        headNormal * tongueWiggle;
    final forkTip1 = tongueForkBase +
        tongueDir * 4.5 +
        headNormal * 3.8;
    final forkTip2 = tongueForkBase +
        tongueDir * 4.5 -
        headNormal * 3.8;

    final tonguePaint = Paint()
      ..color = const Color(0xFFD50000)
      ..strokeWidth = isBoss ? 2.4 : 1.9
      ..strokeCap = StrokeCap.round;

    final tongueShadowPaint = Paint()
      ..color = Colors.black26
      ..strokeWidth = isBoss ? 3.0 : 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(tongueBase + const Offset(1, 1),
        tongueForkBase + const Offset(1, 1), tongueShadowPaint);
    canvas.drawLine(tongueBase, tongueForkBase, tonguePaint);
    canvas.drawLine(tongueForkBase, forkTip1, tonguePaint);
    canvas.drawLine(tongueForkBase, forkTip2, tonguePaint);

    // Two White Razor Fangs near the snout (Consistent across all snakes)
    final fang1 = snout + tongueDir * 1.5 + headNormal * (isBoss ? 3.2 : 2.5);
    final fang2 = snout + tongueDir * 1.5 - headNormal * (isBoss ? 3.2 : 2.5);
    final fangTip1 = fang1 + tongueDir * (isBoss ? 4.0 : 3.2);
    final fangTip2 = fang2 + tongueDir * (isBoss ? 4.0 : 3.2);
    final fangPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = isBoss ? 1.6 : 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(fang1, fangTip1, fangPaint);
    canvas.drawLine(fang2, fangTip2, fangPaint);

    // Glowing Golden Amber Eyes with Vertical Slit Pupils (Consistent across all snakes)
    final eyeOffset1 = effectiveHeadPos +
        tongueDir * (headRadius * 0.32) +
        headNormal * (headRadius * 0.52);
    final eyeOffset2 = effectiveHeadPos +
        tongueDir * (headRadius * 0.32) -
        headNormal * (headRadius * 0.52);
    final eyeRadius = headRadius * 0.28;

    for (final eyeCenter in [eyeOffset1, eyeOffset2]) {
      // Golden Amber Iris
      canvas.drawCircle(
        eyeCenter,
        eyeRadius,
        Paint()..color = const Color(0xFFFFD54F),
      );
      // Dark Iris Border
      canvas.drawCircle(
        eyeCenter,
        eyeRadius,
        Paint()
          ..color = const Color(0xFF260D4D)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke,
      );

      // Sharp Vertical Slit Pupil
      final pupilPath = Path()
        ..moveTo(eyeCenter.dx + tongueDir.dx * (eyeRadius * 0.85),
            eyeCenter.dy + tongueDir.dy * (eyeRadius * 0.85))
        ..quadraticBezierTo(
          eyeCenter.dx + headNormal.dx * (eyeRadius * 0.35),
          eyeCenter.dy + headNormal.dy * (eyeRadius * 0.35),
          eyeCenter.dx - tongueDir.dx * (eyeRadius * 0.85),
          eyeCenter.dy - tongueDir.dy * (eyeRadius * 0.85),
        )
        ..quadraticBezierTo(
          eyeCenter.dx - headNormal.dx * (eyeRadius * 0.35),
          eyeCenter.dy - headNormal.dy * (eyeRadius * 0.35),
          eyeCenter.dx + tongueDir.dx * (eyeRadius * 0.85),
          eyeCenter.dy + tongueDir.dy * (eyeRadius * 0.85),
        )
        ..close();

      canvas.drawPath(pupilPath, Paint()..color = Colors.black);

      // Specular Glint Highlight
      canvas.drawCircle(
        eyeCenter + tongueDir * 1.0 + headNormal * 1.0,
        eyeRadius * 0.22,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SnakeAndLadderPainter oldDelegate) => true;
}