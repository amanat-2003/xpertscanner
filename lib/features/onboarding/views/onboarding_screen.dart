import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/primary_button.dart';
import '../providers/onboarding_provider.dart';
import 'widgets/feature_card.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  @override
  void initState() {
    super.initState();
    // Trigger feature load once after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<OnboardingProvider>();
      if (p.features.isEmpty && !p.loading) p.loadFeatures();
    });
  }

  Future<void> _continue() async {
    final p = context.read<OnboardingProvider>();
    await p.markSeen();
    if (!mounted) return;
    context.go(RoutePaths.auth);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OnboardingProvider>();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppStrings.appName,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    AppStrings.onboardingTitle,
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                ],
              ),
            ),
            Expanded(child: _Body(provider: p)),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.lg,
              ),
              child: PrimaryButton(
                label: AppStrings.getStarted,
                onPressed: _continue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.provider});
  final OnboardingProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.loading && provider.features.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null && provider.features.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: AppStrings.networkError,
        action: TextButton(
          onPressed: provider.loadFeatures,
          child: const Text(AppStrings.retry),
        ),
      );
    }
    if (provider.features.isEmpty) {
      return const EmptyState(
        icon: Icons.list_alt,
        title: 'No features to show',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.sm,
      ),
      itemCount: provider.features.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, i) => FeatureCard(feature: provider.features[i]),
    );
  }
}
