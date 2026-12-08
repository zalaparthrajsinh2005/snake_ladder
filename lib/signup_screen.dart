import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:snake_ladder/models/user_model.dart';
import 'package:snake_ladder/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/game_background.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Loading state for the register button
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // Retrofit API service
  final ApiService apiService = createApiService();

  final TextEditingController txtName = TextEditingController();
  final TextEditingController txtEmail = TextEditingController();
  final TextEditingController txtMobile = TextEditingController();
  final TextEditingController txtUsername = TextEditingController();
  final TextEditingController txtPassword = TextEditingController();
  final TextEditingController txtConfirmPassword = TextEditingController();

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
    txtName.dispose();
    txtEmail.dispose();
    txtMobile.dispose();
    txtUsername.dispose();
    txtPassword.dispose();
    txtConfirmPassword.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  // ============================================================
  // REGISTRATION & GOOGLE SHEETS HANDLER (Preserved Exactly)
  // ============================================================
  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() {
      _isLoading = true;
    });

    // Create UserModel from form data
    final user = UserModel(
      name: txtName.text.trim(),
      email: txtEmail.text.trim(),
      mobile: txtMobile.text.trim(),
      username: txtUsername.text.trim(),
      password: txtPassword.text,
    );

    // Debug: print data being sent (password masked)
    final debugData = user.toJson();
    debugData['password'] = '***';
    debugPrint("Sending registration data: $debugData");

    try {
      // Call the Retrofit API
      final response = await apiService.registerUser(user);
      debugPrint("API RESPONSE: $response");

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

      // Check if API returned success
      if (data != null && data['success'] == true) {
        // Save credentials locally in SharedPreferences for session caching
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_${user.username}', user.password);
        await prefs.setString('user_name_${user.username}', user.name);
        await prefs.setString('user_email_${user.username}', user.email);

        List<String> registeredUsers =
            prefs.getStringList('registered_users') ?? [];
        if (!registeredUsers.contains(user.username)) {
          registeredUsers.add(user.username);
          await prefs.setStringList('registered_users', registeredUsers);
        }

        if (!mounted) return;

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFFFFD166)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Registration Successful! Welcome to Snake & Ladder.",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );

        // Go back to login screen
        navigator.pop();
      } else {
        final msg = data?['message']?.toString() ??
            'Registration failed. Please check your details and try again.';

        if (!mounted) return;

        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(child: Text(msg)),
              ],
            ),
            backgroundColor: const Color(0xFFC62828),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } on DioException catch (error) {
      debugPrint("DIO ERROR: ${error.type} - ${error.message}");
      String errorMsg = "Unable to connect to Google Sheets server. Please check your internet connection.";
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        errorMsg = "Connection timed out. Please check your internet connection.";
      } else if (error.type == DioExceptionType.badResponse) {
        errorMsg = "Server error (${error.response?.statusCode}). Please try again later.";
      } else if (error.message != null && error.message!.isNotEmpty) {
        errorMsg = "Network error: ${error.message}";
      }

      if (!mounted) return;

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(errorMsg)),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (error) {
      debugPrint("ERROR: $error");
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text("Error: $error")),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
              final bool isWideScreen = constraints.maxWidth >= 860;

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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Branding Panel
        Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.only(right: 36, top: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildBrandingBadge(),
              const SizedBox(height: 24),
              const Text(
                "JOIN THE ROYAL LEAGUE",
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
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
                "Create your account & roll the dice!",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFFFD166),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Your player profile is saved securely and synchronized with the game server so you can challenge friends or compete against smart Robot opponents.",
                style: TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFFB8B4D9),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              _buildFeatureBadge(Icons.cloud_done_rounded, "Cloud Database Integration"),
              const SizedBox(height: 12),
              _buildFeatureBadge(Icons.military_tech_rounded, "Official College Project BCA Sem 5"),
              const SizedBox(height: 12),
              _buildFeatureBadge(Icons.security_rounded, "Encrypted Local Storage"),
            ],
          ),
        ),

        // Right Glass Signup Card
        Container(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _buildSignupCard(),
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE SINGLE-COLUMN LAYOUT
  // ============================================================
  Widget _buildMobileLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCompactHeader(),
          const SizedBox(height: 20),
          _buildSignupCard(),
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
        _buildBrandingBadge(size: 74),
        const SizedBox(height: 12),
        const Text(
          "SNAKE & LADDER",
          style: TextStyle(
            fontSize: 20,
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
  Widget _buildBrandingBadge({double size = 90}) {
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
  // GLASSMORPHIC SIGNUP CARD
  // ============================================================
  Widget _buildSignupCard() {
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
      padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title Header
            const Text(
              "Create Account",
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              "Join the game and start your journey",
              style: TextStyle(
                fontSize: 13.5,
                color: Color(0xFFB8B4D9),
              ),
            ),

            const SizedBox(height: 24),

            // ==========================================
            // GROUP 1: PERSONAL DETAILS
            // ==========================================
            _buildSectionHeader("PERSONAL DETAILS", Icons.person_pin_rounded),
            const SizedBox(height: 14),

            // Full Name
            _buildInputField(
              controller: txtName,
              label: "Full Name",
              hintText: "Enter your full name",
              prefixIcon: Icons.person_rounded,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter your name";
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            // Email
            _buildInputField(
              controller: txtEmail,
              label: "Email Address",
              hintText: "example@domain.com",
              prefixIcon: Icons.email_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter your email";
                }
                final email = value.trim();
                final emailRegex =
                    RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
                if (!emailRegex.hasMatch(email)) {
                  return "Please enter a valid email address";
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            // Mobile Number
            _buildInputField(
              controller: txtMobile,
              label: "Mobile Number",
              hintText: "10-digit mobile number",
              prefixIcon: Icons.phone_android_rounded,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter mobile number";
                }
                if (value.trim().length != 10) {
                  return "Mobile number must be exactly 10 digits";
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            // ==========================================
            // GROUP 2: ACCOUNT DETAILS
            // ==========================================
            _buildSectionHeader("ACCOUNT DETAILS", Icons.security_rounded),
            const SizedBox(height: 14),

            // Username
            _buildInputField(
              controller: txtUsername,
              label: "Username",
              hintText: "Choose a unique username",
              prefixIcon: Icons.badge_rounded,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter username";
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            // Password
            _buildInputField(
              controller: txtPassword,
              label: "Password",
              hintText: "Minimum 6 characters",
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

            const SizedBox(height: 14),

            // Confirm Password
            _buildInputField(
              controller: txtConfirmPassword,
              label: "Confirm Password",
              hintText: "Re-enter your password",
              prefixIcon: Icons.lock_reset_rounded,
              obscureText: _obscureConfirmPassword,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFFB8B4D9),
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _obscureConfirmPassword = !_obscureConfirmPassword;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Please confirm password";
                }
                if (value != txtPassword.text) {
                  return "Passwords do not match";
                }
                return null;
              },
            ),

            const SizedBox(height: 30),

            // Premium Register Button
            _buildGradientButton(
              text: "CREATE ACCOUNT",
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _handleRegister,
            ),

            const SizedBox(height: 22),

            // Back to Login Link
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Already have an account? ",
                  style: TextStyle(
                    color: Color(0xFFB8B4D9),
                    fontSize: 13.5,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    "Login",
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
  // SECTION HEADER WITH GOLD BADGE
  // ============================================================
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFFFD166), size: 16),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            color: Color(0xFFFFD166),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Divider(
            color: const Color(0xFFFFD166).withValues(alpha: 0.25),
            thickness: 0.8,
          ),
        ),
      ],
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
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFE2E0F5),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.5,
          ),
          cursorColor: const Color(0xFFFFD166),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.3),
              fontSize: 13,
            ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.06),
            prefixIcon: Icon(
              prefixIcon,
              color: const Color(0xFF6C5CE7),
              size: 20,
            ),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 13,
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
              fontSize: 11,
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