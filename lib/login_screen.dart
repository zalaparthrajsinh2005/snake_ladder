import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/api_service.dart';
import 'signup_screen.dart';
import 'game_mode_screen.dart';
import 'widgets/game_background.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController txtUsername = TextEditingController();
  final TextEditingController txtPassword = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _obscurePassword = true;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    ));

    _fadeController.forward();
  }

  @override
  void dispose() {
    txtUsername.dispose();
    txtPassword.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  // Retrofit API service instance
  final ApiService apiService = createApiService();

  // ============================================================
  // AUTHENTICATION LOGIC (Google Sheets + Retrofit)
  // ============================================================
  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() {
      _isLoading = true;
    });

    final enteredUsername = txtUsername.text.trim();
    final enteredPassword = txtPassword.text;

    // Secure logging without logging sensitive credentials
    debugPrint("Initiating login request for username: $enteredUsername");

    try {
      // Call Google Apps Script API
      final response = await apiService.loginUser({
        'action': 'login',
        'username': enteredUsername,
        'password': enteredPassword,
      });

      // Normalize response data
      Map<String, dynamic>? data;
      if (response is Map<String, dynamic>) {
        data = response;
      } else if (response is Map) {
        data = Map<String, dynamic>.from(response);
      } else if (response is String) {
        try {
          data = jsonDecode(response) as Map<String, dynamic>?;
        } catch (_) {}
      }

      debugPrint("Login response success: ${data?['success']}");

      if (data != null && data['success'] == true) {
        final canonicalUsername =
            data['username']?.toString().trim() ?? enteredUsername;
        final displayName =
            data['name']?.toString().trim() ?? canonicalUsername;

        // Persist session and cache credentials
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('logged_in_user', canonicalUsername);
        await prefs.setString('user_$canonicalUsername', enteredPassword);
        await prefs.setString('user_name_$canonicalUsername', displayName);

        final registeredUsers =
            prefs.getStringList('registered_users') ?? [];
        if (!registeredUsers.contains(canonicalUsername)) {
          registeredUsers.add(canonicalUsername);
          await prefs.setStringList('registered_users', registeredUsers);
        }

        if (!mounted) return;

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFFFFD166)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Welcome back, $displayName!",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        // Navigate to GameModeScreen
        navigator.pushReplacement(
          MaterialPageRoute(
            builder: (context) => GameModeScreen(
              username: canonicalUsername,
            ),
          ),
        );
      } else {
        // Server rejected authentication
        final errorMsg = data?['message']?.toString() ??
            "Invalid username or password. Please try again.";

        if (!mounted) return;

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMsg,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFC62828),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } on DioException catch (dioErr) {
      debugPrint("Dio error during login: ${dioErr.type} - ${dioErr.message}");

      // Check for offline cached credentials as fallback when network is down
      final prefs = await SharedPreferences.getInstance();
      final cachedPassword = prefs.getString('user_$enteredUsername');

      if (cachedPassword != null && cachedPassword == enteredPassword) {
        await prefs.setString('logged_in_user', enteredUsername);

        if (!mounted) return;

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.wifi_off_rounded, color: Color(0xFFFFD166)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Offline mode: Logged in as $enteredUsername (Cached)",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFE65100),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        navigator.pushReplacement(
          MaterialPageRoute(
            builder: (context) => GameModeScreen(
              username: enteredUsername,
            ),
          ),
        );
        return;
      }

      // No offline cache and network failed: show helpful error
      String errorMsg = "Unable to connect to Google Sheets server. Please check your internet connection.";
      if (dioErr.type == DioExceptionType.connectionTimeout ||
          dioErr.type == DioExceptionType.sendTimeout ||
          dioErr.type == DioExceptionType.receiveTimeout) {
        errorMsg = "Connection timed out. Please check your internet connection.";
      } else if (dioErr.type == DioExceptionType.badResponse) {
        errorMsg = "Server error (${dioErr.response?.statusCode}). Please try again later.";
      }

      if (!mounted) return;

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  errorMsg,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      debugPrint("Unexpected error during login: $e");

      if (!mounted) return;

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "An unexpected error occurred: $e",
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumGameBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWideScreen = constraints.maxWidth >= 820;

              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: isWideScreen
                          ? _buildDesktopLayout()
                          : _buildMobileLayout(),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DESKTOP TWO-COLUMN LAYOUT
  // ============================================================
  Widget _buildDesktopLayout() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left Branding Panel
        Expanded(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.only(right: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildBrandingBadge(),
                const SizedBox(height: 24),
                const Text(
                  "SNAKE & LADDER",
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Color(0xFF6C5CE7),
                        blurRadius: 18,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "Roll. Climb. Conquer.",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFFD166),
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Experience the classic board game redesigned with modern aesthetics, smart AI robot opponents, and smooth gameplay.",
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFFB8B4D9),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                _buildFeatureBadge(Icons.people_alt_rounded, "Pass & Play 2-Player Mode"),
                const SizedBox(height: 12),
                _buildFeatureBadge(Icons.smart_toy_rounded, "Play Against Smart Robot AI"),
                const SizedBox(height: 12),
                _buildFeatureBadge(Icons.cloud_sync_rounded, "Google Sheets Cloud Storage"),
              ],
            ),
          ),
        ),

        // Right Glass Card
        Container(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _buildLoginCard(),
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE SINGLE-COLUMN LAYOUT
  // ============================================================
  Widget _buildMobileLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCompactHeader(),
          const SizedBox(height: 24),
          _buildLoginCard(),
        ],
      ),
    );
  }

  // ============================================================
  // COMPACT TOP HEADER (For Mobile)
  // ============================================================
  Widget _buildCompactHeader() {
    return Column(
      children: [
        _buildBrandingBadge(size: 78),
        const SizedBox(height: 14),
        const Text(
          "SNAKE & LADDER",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BRANDING BADGE WITH GLOW
  // ============================================================
  Widget _buildBrandingBadge({double size = 96}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF281E52), Color(0xFF140F30)],
        ),
        border: Border.all(
          color: const Color(0xFFFFD166).withValues(alpha: 0.45),
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C5CE7).withValues(alpha: 0.4),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size),
        child: Image.asset(
          "assets/images/logo.png",
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  // ============================================================
  // FEATURE PILL BADGE
  // ============================================================
  Widget _buildFeatureBadge(IconData icon, String text) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF6C5CE7).withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: const Color(0xFF6C5CE7).withValues(alpha: 0.35),
            ),
          ),
          child: Icon(icon, color: const Color(0xFFFFD166), size: 16),
        ),
        const SizedBox(width: 12),
        Text(
          text,
          style: const TextStyle(
            color: Color(0xFFE2E0F5),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // GLASSMORPHIC LOGIN CARD
  // ============================================================
  Widget _buildLoginCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1438).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFF6C5CE7).withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card Title
            const Text(
              "Welcome Back",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Ready for your next roll?",
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFFB8B4D9),
              ),
            ),

            const SizedBox(height: 28),

            // Username Input Field
            _buildInputField(
              controller: txtUsername,
              label: "Username",
              hintText: "Enter your username",
              prefixIcon: Icons.person_rounded,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter username";
                }
                return null;
              },
            ),

            const SizedBox(height: 18),

            // Password Input Field
            _buildInputField(
              controller: txtPassword,
              label: "Password",
              hintText: "Enter your password",
              prefixIcon: Icons.lock_rounded,
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFFB8B4D9),
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Please enter password";
                }
                if (value.length < 6) {
                  return "Password must be at least 6 characters";
                }
                return null;
              },
            ),

            const SizedBox(height: 30),

            // Premium Login Button
            _buildGradientButton(
              text: "LOGIN",
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _handleLogin,
            ),

            const SizedBox(height: 24),

            // Divider with soft glow
            Row(
              children: [
                Expanded(
                  child: Divider(
                    color: Colors.white.withValues(alpha: 0.12),
                    thickness: 1,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "OR",
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.35),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: Colors.white.withValues(alpha: 0.12),
                    thickness: 1,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Create Account Link
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Don't have an account? ",
                  style: TextStyle(
                    color: Color(0xFFB8B4D9),
                    fontSize: 13.5,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SignupScreen(),
                      ),
                    );
                  },
                  child: const Text(
                    "Create Account",
                    style: TextStyle(
                      color: Color(0xFFFFD166),
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                      decoration: TextDecoration.underline,
                      decorationColor: Color(0xFFFFD166),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MODERN INPUT FIELD BUILDER
  // ============================================================
  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFE2E0F5),
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.5,
          ),
          cursorColor: const Color(0xFFFFD166),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.3),
              fontSize: 13.5,
            ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.06),
            prefixIcon: Icon(
              prefixIcon,
              color: const Color(0xFF6C5CE7),
              size: 21,
            ),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFF6C5CE7),
                width: 1.8,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFFFF5252),
                width: 1.2,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFFFF5252),
                width: 1.8,
              ),
            ),
            errorStyle: const TextStyle(
              color: Color(0xFFFF8A80),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }

  // ============================================================
  // GRADIENT BUTTON BUILDER
  // ============================================================
  Widget _buildGradientButton({
    required String text,
    required bool isLoading,
    required VoidCallback? onPressed,
  }) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: onPressed == null
              ? [
                  const Color(0xFF4A3E72),
                  const Color(0xFF352C58),
                ]
              : [
                  const Color(0xFF7048E8),
                  const Color(0xFF4C6EF5),
                  const Color(0xFF3B5BDB),
                ],
        ),
        boxShadow: onPressed == null
            ? []
            : [
                BoxShadow(
                  color: const Color(0xFF5C7CFA).withValues(alpha: 0.40),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.white.withValues(alpha: 0.2),
          highlightColor: Colors.transparent,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}