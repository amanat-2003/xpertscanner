import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import 'widgets/social_sign_in_button.dart';

/// Sign-in page — edge-to-edge with gradient logo and bouncy interactions.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.signInWithGoogle();
    if (!success && mounted) {
      ErrorHandler.handle(
        context,
        auth.errorMessage ?? 'Google sign-in failed',
      );
      auth.clearError();
    }
  }

  Future<void> _signInWithApple() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.signInWithApple();
    if (!success && mounted) {
      ErrorHandler.handle(context, auth.errorMessage ?? 'Apple sign-in failed');
      auth.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, topPadding + 24, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Gradient logo ──
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accentColor, const Color(0xFF7B2FFF)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.4),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    LucideIcons.scanLine,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // ── Headline ──
              Text(
                'Welcome back',
                textAlign: TextAlign.center,
                style: context.textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in to continue',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 40),

              // ── Social sign-in ──
              Consumer<AuthProvider>(
                builder: (_, auth, _) {
                  return Column(
                    children: [
                      SocialSignInButton(
                        label: 'Continue with Google',
                        icon: Icons.g_mobiledata_rounded,
                        onPressed: _signInWithGoogle,
                        isLoading: auth.isLoading,
                      ),
                      if (Platform.isIOS) ...[
                        const SizedBox(height: 12),
                        SocialSignInButton(
                          label: 'Continue with Apple',
                          icon: Icons.apple_rounded,
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          onPressed: _signInWithApple,
                          isLoading: auth.isLoading,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
