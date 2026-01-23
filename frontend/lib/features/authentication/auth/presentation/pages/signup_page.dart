import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as provider_package;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/auth/env.dart';
import '../../../../../core/auth/logger.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import 'login_page.dart';
import '../../../../../services/auth_service.dart';

class SignupPage extends ConsumerStatefulWidget {
  const SignupPage({super.key});

  @override
  ConsumerState<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends ConsumerState<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final ValueNotifier<bool> _loadingNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _googleLoadingNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _obscurePasswordNotifier = ValueNotifier(true);
  final ValueNotifier<bool> _obscureConfirmPasswordNotifier = ValueNotifier(true);
  final ValueNotifier<String?> _messageNotifier = ValueNotifier(null);
  final ValueNotifier<String> _passwordStrengthNotifier = ValueNotifier('');
  final ValueNotifier<Color> _passwordStrengthColorNotifier = ValueNotifier(Colors.grey);
  final ValueNotifier<String?> _emailErrorNotifier = ValueNotifier(null);

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _loadingNotifier.dispose();
    _googleLoadingNotifier.dispose();
    _obscurePasswordNotifier.dispose();
    _obscureConfirmPasswordNotifier.dispose();
    _messageNotifier.dispose();
    _passwordStrengthNotifier.dispose();
    _passwordStrengthColorNotifier.dispose();
    _emailErrorNotifier.dispose();
    super.dispose();
  }

  void _validateEmailRealTime(String value) {
    if (value.trim().isEmpty) {
      _emailErrorNotifier.value = null;
    } else {
      final campusEmailPattern = RegExp(
        r'^[a-zA-Z0-9]+@students\.au\.edu\.pk$',
      );
      if (!campusEmailPattern.hasMatch(value.trim())) {
        _emailErrorNotifier.value = 'Please enter a valid campus email address';
      } else {
        _emailErrorNotifier.value = null;
      }
    }
  }

  void _checkPasswordStrength(String password) {
    if (password.isEmpty) {
      _passwordStrengthNotifier.value = '';
      _passwordStrengthColorNotifier.value = Colors.grey;
      return;
    }

    int score = 0;
    
    // Length check
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    
    // Character type checks
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) score++;
    
    if (score <= 2) {
      _passwordStrengthNotifier.value = 'Weak';
      _passwordStrengthColorNotifier.value = Colors.red;
    } else if (score <= 4) {
      _passwordStrengthNotifier.value = 'Normal';
      _passwordStrengthColorNotifier.value = Colors.orange;
    } else {
      _passwordStrengthNotifier.value = 'Strong';
      _passwordStrengthColorNotifier.value = Colors.green;
    }
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    _loadingNotifier.value = true;
    _messageNotifier.value = null;

    try {
      // Step 1: Send verification code first
      AppLogger.debug(
        'Sending verification code to email: ${_emailController.text.trim()}',
        'SignupPage',
      );
      final api = ref.read(apiClientProvider);

      final verificationRes = await api.sendVerificationCode(
        _emailController.text.trim(),
      );

      if (verificationRes.statusCode == 200 &&
          verificationRes.data['success'] == true) {
        _messageNotifier.value = "Verification code sent! Please check your email.";

        AppLogger.success('Verification code sent successfully', 'SignupPage');

        // Navigate to verification page with user data
        if (mounted) {
          // FIXED: Use GoRouter's context.pushNamed instead of Navigator.pushNamed
          context.pushNamed(
            'verify-email',
            extra: {
              'email': _emailController.text.trim(),
              'fullName': _fullNameController.text.trim(),
              'password': _passwordController.text.trim(),
              'confirmPassword': _confirmPasswordController.text.trim(),
              'isSignup': true, // Flag to indicate this is for signup flow
            },
          );
        }
      } else {
        _messageNotifier.value =
            "Failed to send verification code: ${verificationRes.data['message'] ?? 'Unknown error'}";
      }
    } catch (e) {
      AppLogger.error('Send verification code error: $e', 'SignupPage', e);
      _messageNotifier.value = "Error sending verification code: ${e.toString()}";
    } finally {
      _googleLoadingNotifier.value = false;
    }
  }

  Future<void> _googleSignup() async {
    _googleLoadingNotifier.value = true;
    _messageNotifier.value = null;

    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: Env.googleWebClientId,
        scopes: ['email', 'profile'],
      );

      // Sign out any existing user first to avoid conflicts
      await googleSignIn.signOut();

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        _messageNotifier.value = "Google signup cancelled";
        return;
      }

      // Validate email domain
      if (!googleUser.email.endsWith('@students.au.edu.pk')) {
        await googleSignIn.signOut();
        _messageNotifier.value = "Only campus emails (@students.au.edu.pk) are allowed";
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        _messageNotifier.value = "Failed to retrieve Google ID token";
        return;
      }

      final api = ref.read(apiClientProvider);
      final storage = ref.read(tokenStorageProvider);

      final res = await api.googleSignup(idToken);

      if (res.statusCode == 200 && res.data['success'] == true) {
        _messageNotifier.value = "Google signup successful";

        final data = res.data['data'] ?? {};
        if (data['token'] != null && data['refreshToken'] != null) {
          await storage.saveTokens(
            data['token'],
            data['refreshToken'],
          );

          if (mounted) {
            // Update AuthService with user data
            final fullName =
                data['userName'] ??
                data['name'] ??
                googleUser.displayName ??
                googleUser.email.split('@')[0];
            final authService = provider_package.Provider.of<AuthService>(
              context,
              listen: false,
            );
            authService.updateUserData(fullName, googleUser.email);

            // Check user role from response
            final userRole = data['role'] ?? 1; // 1 = user, 2 = admin

            // Route based on user role
            if (userRole == 2) {
              // Admin role
              context.pushNamed('dashboard');
            } else {
              // Regular user role
              context.pushNamed('user-dashboard');
            }
          }
        }
      } else {
        _messageNotifier.value =
            "Google signup failed: ${res.data['message'] ?? 'Unknown'}";
      }
    } on PlatformException catch (e) {
      // Handle specific Google Sign-In errors
      String errorMessage = "Google Sign-Up failed";
      if (e.code == "sign_in_failed") {
        if (e.message?.contains("10") == true) {
          errorMessage =
              "Google Sign-Up configuration error. Please check your Firebase configuration.";
        } else if (e.message?.contains("12500") == true) {
          errorMessage =
              "Google Sign-Up failed due to a network error. Please try again.";
        } else if (e.message?.contains("12501") == true) {
          errorMessage = "Google Sign-Up canceled by user.";
        } else {
          errorMessage = "Google Sign-Up failed: ${e.message}";
        }
      }
      _messageNotifier.value = errorMessage;
    } catch (e) {
      _messageNotifier.value = "Error: ${e.toString()}";
    } finally {
      _loadingNotifier.value = false;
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
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFFFFFFFF),
                    ),
                    onPressed: () => context.pop(),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(AppTheme.radiusS),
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
                  const SizedBox(width: 12),
                  const Text(
                    'SwiftShare',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),

            // Main Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Form(
                  key: _formKey,
                  child: ListView(
                    children: [
                      const SizedBox(height: 32),
                      const Text(
                        'Create account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Join SwiftShare to start streaming',
                        style: TextStyle(
                          color: Color(0xFFB0B0B0),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 32),

                      _buildInputField(
                        controller: _fullNameController,
                        hintText: 'Full name',
                        prefixIcon: Icons.person_outline,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter your name'
                            : null,
                      ),
                      const SizedBox(height: 16),

                      _buildInputField(
                        controller: _emailController,
                        hintText: 'Campus Email',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        onChanged: _validateEmailRealTime,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter your campus email';
                          }
                          // Campus email validation pattern
                          final campusEmailPattern = RegExp(
                            r'^[a-zA-Z0-9]+@students\.au\.edu\.pk$',
                          );
                          if (!campusEmailPattern.hasMatch(value.trim())) {
                            return 'Please enter a valid campus email address';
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
                      
                      // Password Strength Indicator
                      ValueListenableBuilder<String>(
                        valueListenable: _passwordStrengthNotifier,
                        builder: (context, passwordStrength, child) {
                          if (passwordStrength.isNotEmpty) {
                            return ValueListenableBuilder<Color>(
                              valueListenable: _passwordStrengthColorNotifier,
                              builder: (context, passwordStrengthColor, child) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8.0, left: 4.0),
                                  child: Row(
                                    children: [
                                      Icon(
                                        passwordStrength == 'Strong'
                                            ? Icons.check_circle
                                            : passwordStrength == 'Normal'
                                                ? Icons.warning
                                                : Icons.error,
                                        color: passwordStrengthColor,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Password strength: $passwordStrength',
                                        style: TextStyle(
                                          color: passwordStrengthColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                      const SizedBox(height: 16),

                      ValueListenableBuilder<bool>(
                        valueListenable: _obscurePasswordNotifier,
                        builder: (context, obscurePassword, child) {
                          return _buildInputField(
                            controller: _passwordController,
                            hintText: 'Password',
                            prefixIcon: Icons.lock_outline,
                            obscureText: obscurePassword,
                            onChanged: (value) {
                              _checkPasswordStrength(value);
                            },
                            suffixIcon: _passwordController.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      obscurePassword
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      color: const Color(0xFFB0B0B0),
                                    ),
                                    onPressed: () => _obscurePasswordNotifier.value = !_obscurePasswordNotifier.value,
                                  )
                                : null,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Enter your password';
                              }
                              if (value.length < 8) {
                                return 'Password must be at least 8 characters';
                              }
                              
                              // Check for at least one uppercase letter
                              if (!RegExp(r'[A-Z]').hasMatch(value)) {
                                return 'Password must contain at least one uppercase letter';
                              }
                              
                              // Check for at least one lowercase letter
                              if (!RegExp(r'[a-z]').hasMatch(value)) {
                                return 'Password must contain at least one lowercase letter';
                              }
                              
                              // Check for at least one number
                              if (!RegExp(r'[0-9]').hasMatch(value)) {
                                return 'Password must contain at least one number';
                              }
                              
                              // Check for at least one special character
                              if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(value)) {
                                return 'Password must contain at least one special character';
                              }
                              
                              return null;
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      ValueListenableBuilder<bool>(
                        valueListenable: _obscureConfirmPasswordNotifier,
                        builder: (context, obscureConfirmPassword, child) {
                          return _buildInputField(
                            controller: _confirmPasswordController,
                            hintText: 'Confirm Password',
                            prefixIcon: Icons.lock_outline,
                            obscureText: obscureConfirmPassword,
                            onChanged: (value) {
                              // No setState needed
                            },
                            suffixIcon: _confirmPasswordController.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      obscureConfirmPassword
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      color: const Color(0xFFB0B0B0),
                                    ),
                                    onPressed: () => _obscureConfirmPasswordNotifier.value = !_obscureConfirmPasswordNotifier.value,
                                  )
                                : null,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Confirm your password';
                              }
                              if (value != _passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Signup Button
                      ValueListenableBuilder<bool>(
                        valueListenable: _loadingNotifier,
                        builder: (context, loading, child) {
                          return SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: AppTheme.primaryGradient,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusM,
                                ),
                              ),
                              child: ElevatedButton(
                                onPressed: loading ? null : _signup,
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
                                        'Create Account',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: AppTheme.spacingM),

                      // Or Divider
                      Row(
                        children: [
                          const Expanded(
                            child: Divider(
                              color: Color(0xFF404040),
                              thickness: 1,
                            ),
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
                            child: Divider(
                              color: Color(0xFF404040),
                              thickness: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.spacingM),

                      // Google Signup
                      ValueListenableBuilder<bool>(
                        valueListenable: _loadingNotifier,
                        builder: (context, loading, child) {
                          return ValueListenableBuilder<bool>(
                            valueListenable: _googleLoadingNotifier,
                            builder: (context, googleLoading, child) {
                              return SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: OutlinedButton(
                                  onPressed: (loading || googleLoading) ? null : _googleSignup,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.textPrimary,
                                    side: const BorderSide(color: Color(0xFFB0B0B0)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(AppTheme.radiusM),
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
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            SvgPicture.asset(
                                              'assets/images/google_logo.svg',
                                              width: 24,
                                              height: 24,
                                            ),
                                            const SizedBox(width: 12),
                                            const Text('Sign up with Google'),
                                          ],
                                        ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Sign In Link
                      ValueListenableBuilder<bool>(
                        valueListenable: _loadingNotifier,
                        builder: (context, loading, child) {
                          return Center(
                            child: RichText(
                              text: TextSpan(
                                text: 'Already have an account? ',
                                style: const TextStyle(color: Color(0xFF808080)),
                                children: [
                                  WidgetSpan(
                                    child: GestureDetector(
                                      onTap: loading ? null : () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => const LoginPage(),
                                          ),
                                        );
                                      },
                                      child: const Text(
                                        'Sign in',
                                        style: TextStyle(
                                          color: Color(0xFF6B73FF),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      // Message Box
                      ValueListenableBuilder<String?>(
                        valueListenable: _messageNotifier,
                        builder: (context, message, child) {
                          if (message == null) return const SizedBox.shrink();
                          return Column(
                            children: [
                              const SizedBox(height: 20),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: message.contains("successful")
                                      ? Colors.green.withValues(alpha: 0.1)
                                      : Colors.red.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusM,
                                  ),
                                  border: Border.all(
                                    color: message.contains("successful")
                                        ? Colors.green
                                        : Colors.red,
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
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
