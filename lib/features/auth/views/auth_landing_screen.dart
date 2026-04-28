import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../providers/auth_provider.dart';
import 'widgets/apple_sign_in_button.dart';
import 'widgets/google_sign_in_button.dart';

class AuthLandingScreen extends StatelessWidget {
  const AuthLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.document_scanner_outlined,
                  size: 64, color: colors.primary),
              const SizedBox(height: AppSpacing.lg),
              Text(
                AppStrings.appName,
                style: Theme.of(context).textTheme.displayLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                AppStrings.appTagline,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
              const Spacer(flex: 2),
              if (Platform.isIOS) ...[
                AppleSignInButton(
                  onPressed: auth.loading ? null : auth.signInWithApple,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              GoogleSignInButton(
                onPressed: auth.loading ? null : auth.signInWithGoogle,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton.icon(
                onPressed: auth.loading
                    ? null
                    : () => context.push(RoutePaths.authSignIn),
                icon: const Icon(Icons.email_outlined),
                label: const Text(AppStrings.continueWithEmail),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (auth.loading) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
