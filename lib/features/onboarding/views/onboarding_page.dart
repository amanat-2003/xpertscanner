import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/onboarding_provider.dart';
import 'widgets/feature_card.dart';
import 'widgets/onboarding_indicator.dart';

/// Onboarding page — shows app features split across pages, then
/// directs the user to sign in.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    // Load features on first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OnboardingProvider>().loadFeatures();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<OnboardingProvider>(
          builder: (_, provider, __) {
            if (provider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (provider.error != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Failed to load features',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => provider.loadFeatures(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Split features into two groups: free and premium.
            final free = provider.features.where((f) => f.isFree).toList();
            final premium = provider.features.where((f) => !f.isFree).toList();

            const totalPages = 2; // Free features page + Premium features page

            return Column(
              children: [
                const SizedBox(height: 24),

                // ── Title ──
                Text(
                  'XpertScanner',
                  style: context.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your powerful document scanner',
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                // ── PageView ──
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: provider.setCurrentPage,
                    children: [
                      // Page 1: Free features
                      _FeatureListPage(
                        title: 'Free Features',
                        subtitle: 'Everything you need to get started',
                        features: free,
                      ),
                      // Page 2: Premium features
                      _FeatureListPage(
                        title: 'Pro Features',
                        subtitle: 'Unlock the full power',
                        features: premium,
                      ),
                    ],
                  ),
                ),

                // ── Page indicator ──
                OnboardingIndicator(
                  count: totalPages,
                  currentIndex: provider.currentPage,
                ),
                const SizedBox(height: 24),

                // ── CTA button ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => context.go(RoutePaths.signIn),
                      child: const Text('Get Started'),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A single page within the onboarding PageView.
class _FeatureListPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List features;

  const _FeatureListPage({
    required this.title,
    required this.subtitle,
    required this.features,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              title,
              style: context.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              subtitle,
              style: context.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: features.length,
              padding: EdgeInsets.zero,
              itemBuilder: (_, i) => FeatureCard(feature: features[i]),
            ),
          ),
        ],
      ),
    );
  }
}
