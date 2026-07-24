import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/page_indicator.dart';
import '../providers/onboarding_provider.dart';
import 'widgets/feature_card.dart';

/// Onboarding page — edge-to-edge with Lottie background and staggered card entrances.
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<OnboardingProvider>().loadFeatures();
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background Lottie ──
          Lottie.asset(
            'assets/lottie/onboarding_bg.json',
            fit: BoxFit.cover,
            repeat: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),

          // ── Gradient overlay ──
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  (isDark ? AppColors.darkBackground : Colors.white).withValues(
                    alpha: 0.32,
                  ),
                  (isDark ? AppColors.darkBackground : Colors.white).withValues(
                    alpha: 0.66,
                  ),
                ],
              ),
            ),
          ),

          // ── Content ──
          Consumer<OnboardingProvider>(
            builder: (context, provider, child) {
              if (provider.isLoading) {
                return Center(
                  child: GlassContainer(
                    borderRadius: BorderRadius.circular(20),
                    child: const Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                );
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
                        BouncyTapButton(
                          variant: ButtonVariant.primary,
                          onPressed: provider.loadFeatures,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final free = provider.features.where((f) => f.isFree).toList();
              final premium = provider.features
                  .where((f) => !f.isFree)
                  .toList();
              const totalPages = 2;

              return Column(
                children: [
                  SizedBox(height: topPadding + 32),

                  // ── Title ──
                  Text(
                    'XpertScanner',
                    style: context.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your powerful document scanner',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── PageView ──
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: provider.setCurrentPage,
                      children: [
                        _FeatureListPage(
                          title: 'Free Features',
                          subtitle: 'Everything you need to get started',
                          features: free,
                        ),
                        _FeatureListPage(
                          title: 'Pro Features',
                          subtitle: 'Unlock the full power',
                          features: premium,
                        ),
                      ],
                    ),
                  ),

                  // ── Page indicator ──
                  PageIndicator(
                    count: totalPages,
                    currentIndex: provider.currentPage,
                    onPageSelected: (index, isDragging) {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // ── CTA button ──
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, 0, 24, bottomPadding + 24),
                    child: SizedBox(
                      width: double.infinity,
                      child: BouncyTapButton(
                        variant: ButtonVariant.primary,
                        onPressed: () {
                          context.go(RoutePaths.signIn);
                        },
                        child: const Text('Get Started'),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              subtitle,
              style: context.textTheme.bodySmall?.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: features.length,
              padding: EdgeInsets.zero,
              itemBuilder: (_, i) =>
                  FeatureCard(feature: features[i], animationIndex: i),
            ),
          ),
        ],
      ),
    );
  }
}
