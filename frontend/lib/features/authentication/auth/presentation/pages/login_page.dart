import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ignore: unused_import
import 'package:provider/provider.dart'
    as provider_package; // Use prefix to avoid conflicts
import 'package:flutter/services.dart'; // Add services import for PlatformException
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Add SharedPreferences import
import '../../../../../core/theme/app_theme.dart';
// ignore: unused_import
import '../../../../../core/auth/env.dart';
// ignore: unused_import
import 'package:google_sign_in/google_sign_in.dart';
import '../providers/auth_provider.dart';
import 'signup_page.dart';
import 'forgot_password_page.dart'; // 🔹 New import
import 'package:go_router/go_router.dart'; // Add go_router import
// ignore: unused_import
import '../../../../../services/auth_service.dart'; // Add auth service import

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Replace bool states with ValueNotifiers for better performance
  final ValueNotifier<bool> _loadingNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _googleLoadingNotifier = ValueNotifier(false);
  final ValueNotifier<String?> _messageNotifier = ValueNotifier(null);
  final ValueNotifier<bool> _obscurePasswordNotifier = ValueNotifier(true);
  final ValueNotifier<String?> _emailErrorNotifier = ValueNotifier(null);
  final ValueNotifier<bool> _passwordVisibleNotifier = ValueNotifier(false);

  static const String _campusDomain = 'students.au.edu.pk';

  String _normalizeLoginIdentifier(String input) {
    final value = input.trim().toLowerCase();
    if (value.contains('@')) {
      return value;
    }
    return '$value@$_campusDomain';
  }

  bool _isValidCampusEmail(String value) {
    final campusEmailPattern = RegExp(r'^[a-zA-Z0-9]+@students\.au\.edu\.pk$');
    return campusEmailPattern.hasMatch(value.trim());
  }

  bool _isValidUsernameOrCampusEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;

    if (trimmed.contains('@')) {
      return _isValidCampusEmail(trimmed);
    }

    final usernamePattern = RegExp(r'^[a-zA-Z0-9]+$');
    return usernamePattern.hasMatch(trimmed);
  }

  String _toUserFriendlyLoginError(Object error) {
    final raw = error.toString().toLowerCase();

    if (raw.contains('email or password is wrong') ||
        raw.contains('invalid email or password') ||
        raw.contains('unauthorized') ||
        raw.contains('401')) {
      return 'Email or password is wrong';
    }

    return 'Login failed. Please try again.';
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _loadingNotifier.dispose();
    _googleLoadingNotifier.dispose();
    _messageNotifier.dispose();
    _obscurePasswordNotifier.dispose();
    _emailErrorNotifier.dispose();
    _passwordVisibleNotifier.dispose();
    super.dispose();
  }

  void _validateEmailRealTime(String value) {
    if (value.trim().isEmpty) {
      _emailErrorNotifier.value = null;
    } else {
      if (!_isValidUsernameOrCampusEmail(value)) {
        _emailErrorNotifier.value =
            'Enter username or campus email (name@students.au.edu.pk)';
      } else {
        _emailErrorNotifier.value = null;
      }
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    _loadingNotifier.value = true;
    _messageNotifier.value = null;

    try {
      final authNotifier = ref.read(authProvider.notifier);
      final normalizedEmail = _normalizeLoginIdentifier(_emailController.text);
      final userRole = await authNotifier.login(
        normalizedEmail,
        _passwordController.text.trim(),
        context,
      );

      _messageNotifier.value = "Login successful";

      if (mounted) {
        // Debug print removed

        // Route based on user role
        if (userRole == 2) {
          // Admin role
          // Debug print removed
          context.go('/dashboard');
        } else {
          // Regular user role
          // Debug print removed
          context.go('/user-dashboard');
        }
      }
    } catch (e) {
      final friendly = _toUserFriendlyLoginError(e);
      _messageNotifier.value = friendly;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendly),
            backgroundColor: const Color(0xFFF44336),
          ),
        );
      }
    } finally {
      if (mounted) _loadingNotifier.value = false;
    }
  }

  Future<void> _googleLogin() async {
    _googleLoadingNotifier.value = true;
    _messageNotifier.value = null;

    try {
      final authNotifier = ref.read(authProvider.notifier);
      await authNotifier.googleLogin(context);

      _messageNotifier.value = "Google login successful";

      if (mounted) {
        // Check user role from SharedPreferences directly (more reliable than AuthService getter)
        final prefs = await SharedPreferences.getInstance();
        final userRole = prefs.getInt('userRole') ?? 1; // 1 = user, 2 = admin

        // Route based on user role
        if (userRole == 2) {
          // Admin role
          context.go('/dashboard');
        } else {
          // Regular user role
          context.go('/user-dashboard');
        }
      }
    } on PlatformException catch (e) {
      // Handle specific Google Sign-In errors
      String errorMessage = "Google Sign-In failed";
      if (e.code == "sign_in_failed") {
        if (e.message?.contains("10") == true) {
          errorMessage =
              "Google Sign-In configuration error. Please check your Firebase configuration.";
        } else if (e.message?.contains("12500") == true) {
          errorMessage =
              "Google Sign-In failed due to a network error. Please try again.";
        } else if (e.message?.contains("12501") == true) {
          errorMessage = "Google Sign-In canceled by user.";
        } else {
          errorMessage = "Google Sign-In failed: ${e.message}";
        }
      }
      _messageNotifier.value = errorMessage;
    } catch (e) {
      _messageNotifier.value = "Error: ${e.toString()}";
    } finally {
      if (mounted) _googleLoadingNotifier.value = false;
    }
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppTheme.surfaceColor,
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF808080)),
        prefixIcon: Icon(prefixIcon, color: Color(0xFF808080)),
        suffixIcon: suffixIcon,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
          borderSide: const BorderSide(color: Color(0xFF6B73FF), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
          borderSide: const BorderSide(color: Color(0xFFF44336), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
          borderSide: const BorderSide(color: Color(0xFFF44336), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingM,
          vertical: AppTheme.spacingS,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppTheme.spacingL),

                  // 🔹 Logo + Title
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: AppTheme.primaryGradient,
                          borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        ),
                        child: const Center(
                          child: Text(
                            'S',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTheme.spacingM),
                      const Text(
                        'SwiftShare',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 60),

                  // 🔹 Welcome back
                  const Text(
                    'Welcome back',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingS),
                  const Text(
                    'Sign in to your SwiftShare account',
                    style: TextStyle(fontSize: 14, color: Color(0xFFB0B0B0)),
                  ),
                  const SizedBox(height: 40),

                  // 🔹 Email Input
                  _buildInputField(
                    controller: _emailController,
                    hintText: 'Username or Campus Email',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: _validateEmailRealTime,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter username or campus email';
                      }
                      if (!_isValidUsernameOrCampusEmail(value)) {
                        return 'Use username or name@students.au.edu.pk';
                      }
                      return null;
                    },
                  ),

                  // Real-time email validation error
                  ValueListenableBuilder<String?>(
                    valueListenable: _emailErrorNotifier,
                    builder: (context, emailError, child) {
                      if (emailError != null) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0, left: 4.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error,
                                color: Color(0xFFF44336),
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  emailError,
                                  style: const TextStyle(
                                    color: Color(0xFFF44336),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  const SizedBox(height: AppTheme.spacingM),

                  // 🔹 Password Input
                  ValueListenableBuilder<bool>(
                    valueListenable: _obscurePasswordNotifier,
                    builder: (context, obscurePassword, child) {
                      return ValueListenableBuilder<bool>(
                        valueListenable: _passwordVisibleNotifier,
                        builder: (context, passwordVisible, child) {
                          return _buildInputField(
                            controller: _passwordController,
                            hintText: 'Password',
                            prefixIcon: Icons.lock_outline,
                            obscureText: obscurePassword,
                            onChanged: (value) {
                              _passwordVisibleNotifier.value = value.isNotEmpty;
                            },
                            suffixIcon: passwordVisible
                                ? IconButton(
                                    icon: Icon(
                                      obscurePassword
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      color: AppTheme.textTertiary,
                                    ),
                                    onPressed: () {
                                      _obscurePasswordNotifier.value =
                                          !obscurePassword;
                                    },
                                  )
                                : null,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              if (value.length < 8) {
                                return 'Password must be at least 8 characters';
                              }
                              return null;
                            },
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: AppTheme.spacingM),

                  // 🔹 Forgot Password
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _loadingNotifier,
                      builder: (context, loading, child) {
                        return TextButton(
                          onPressed: loading
                              ? null
                              : () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const ForgotPasswordPage(),
                                    ),
                                  );
                                },
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(
                              color: Color(0xFF6B73FF),
                              fontSize: 14,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingL),

                  // 🔹 Sign In Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      ),
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _loadingNotifier,
                        builder: (context, loading, child) {
                          return ElevatedButton(
                            onPressed: loading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusM,
                                ),
                              ),
                            ),
                            child: loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Sign In',
                                    style: TextStyle(color: Colors.white),
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingL),

                  // 🔹 Or Divider
                  Row(
                    children: [
                      const Expanded(
                        child: Divider(color: Color(0xFF404040), thickness: 1),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'or',
                          style: TextStyle(
                            color: Color(0xFF808080),
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Divider(color: Color(0xFF404040), thickness: 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.spacingL),

                  // 🔹 Continue with Google
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _loadingNotifier,
                      builder: (context, loading, child) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _googleLoadingNotifier,
                          builder: (context, googleLoading, child) {
                            return OutlinedButton(
                              onPressed: (loading || googleLoading)
                                  ? null
                                  : _googleLogin,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.textPrimary,
                                side: const BorderSide(
                                  color: Color(0xFFB0B0B0),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusM,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTheme.spacingL,
                                  vertical: AppTheme.spacingM,
                                ),
                              ),
                              child: googleLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        // Google Logo
                                        SvgPicture.asset(
                                          'assets/images/google_logo.svg',
                                          width: 24,
                                          height: 24,
                                        ),
                                        const SizedBox(width: 12),
                                        const Text('Continue with Google'),
                                      ],
                                    ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingXL),

                  // 🔹 Signup Link
                  Center(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _loadingNotifier,
                      builder: (context, loading, child) {
                        return RichText(
                          text: TextSpan(
                            text: "Don't have an account? ",
                            style: const TextStyle(color: Color(0xFF808080)),
                            children: [
                              WidgetSpan(
                                child: GestureDetector(
                                  onTap: loading
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const SignupPage(),
                                            ),
                                          );
                                        },
                                  child: const Text(
                                    'Sign up',
                                    style: TextStyle(
                                      color: Color(0xFF6B73FF),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // 🔹 Message Display
                  ValueListenableBuilder<String?>(
                    valueListenable: _messageNotifier,
                    builder: (context, message, child) {
                      if (message != null) {
                        return Column(
                          children: [
                            const SizedBox(height: AppTheme.spacingL),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppTheme.spacingM),
                              decoration: BoxDecoration(
                                color: message.contains("successful")
                                    ? Color(0xFF4CAF50).withValues(alpha: 0.1)
                                    : Color(0xFFF44336).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusM,
                                ),
                                border: Border.all(
                                  color: message.contains("successful")
                                      ? Color(0xFF4CAF50)
                                      : Color(0xFFF44336),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                message,
                                style: TextStyle(
                                  color: message.contains("successful")
                                      ? Color(0xFF4CAF50)
                                      : Color(0xFFF44336),
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
