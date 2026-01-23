import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  bool _loading = false;
  String? _msg;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(email);
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _msg = "Please enter your email address");
      return;
    }

    if (!_isValidEmail(email)) {
      setState(() => _msg = "Please enter a valid email address");
      return;
    }

    setState(() {
      _loading = true;
      _msg = null;
    });

    // Debug print removed
    // Debug print removed

    try {
      final api = ref.read(apiClientProvider);
      // Debug print removed

      final res = await api.sendPasswordResetCode(email);

      // Debug logging
      // Debug print removed
      // Debug print removed
      // Debug print removed

      // Check if the response is successful
      if (res.statusCode == 200 || res.statusCode == 201) {
        setState(
          () => _msg =
              "Reset code sent! Check your email or backend logs for the code.",
        );

        // Navigate to reset password page
        if (!mounted) return;
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          context.pushNamed('reset-password', extra: {'email': email});
        }
      } else {
        // Handle non-success status codes
        final errorMessage =
            res.data?['message'] ?? 'Failed to send reset code';
        // Debug print removed
        setState(() => _msg = errorMessage);
      }
    } catch (e, stackTrace) {
      // Debug print removed
      // Debug print removed
      // Debug print removed

      // Show the actual error to the user instead of hiding it
      setState(() => _msg = "Failed to send reset code: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text("Forgot Password"),
        backgroundColor: AppTheme.surfaceColor,
        foregroundColor: AppTheme.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.spacingL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppTheme.spacingXL),
              const Text(
                "Forgot your password?",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: AppTheme.spacingM),
              const Text(
                "Enter your email address and we'll send you a code to reset your password.",
                style: TextStyle(fontSize: 14, color: Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: AppTheme.spacingXL),

              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                style: const TextStyle(color: Color(0xFFFFFFFF)),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppTheme.surfaceColor,
                  hintText: "Enter your email address",
                  hintStyle: const TextStyle(color: Color(0xFF808080)),
                  prefixIcon: const Icon(
                    Icons.email_outlined,
                    color: Color(0xFF808080),
                  ),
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
                    borderSide: const BorderSide(
                      color: Color(0xFF6B73FF),
                      width: 2,
                    ),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusM),
                    borderSide: const BorderSide(
                      color: Color(0xFFF44336),
                      width: 1,
                    ),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusM),
                    borderSide: const BorderSide(
                      color: Color(0xFFF44336),
                      width: 2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacingM,
                    vertical: AppTheme.spacingM,
                  ),
                ),
              ),

              const SizedBox(height: AppTheme.spacingXL),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  ),
                  child: ElevatedButton(
                    onPressed: _loading ? null : _sendCode,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      ),
                    ),
                    child: _loading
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
                            "Send Reset Code",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),

              if (_msg != null) ...[
                const SizedBox(height: AppTheme.spacingL),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusM),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Text(
                    _msg!,
                    style:
                        const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB0B0B0),
                        ).copyWith(
                          color:
                              _msg!.toLowerCase().contains("sent") ||
                                  _msg!.toLowerCase().contains("exists")
                              ? Color(0xFF4CAF50)
                              : Color(0xFFF44336),
                        ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],

              const SizedBox(height: AppTheme.spacingXL),
              Center(
                child: TextButton(
                  onPressed: () => context.pushReplacementNamed('login'),
                  style: TextButton.styleFrom(
                    foregroundColor: Color(0xFF6B73FF),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text("Back to Login"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
