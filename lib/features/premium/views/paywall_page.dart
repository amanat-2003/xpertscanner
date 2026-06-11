import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../models/purchase_error.dart';
import '../providers/premium_provider.dart';
import 'widgets/paywall_feature_list.dart';
import 'widgets/paywall_header.dart';
import 'widgets/plan_card.dart';

/// Full-screen paywall with glassmorphism plan cards and a purchase CTA.
///
/// [isDismissible] controls whether a close (×) button is shown.
/// Pass `isDismissible: false` when the paywall is triggered by a feature gate
/// so the user must explicitly navigate back rather than accidentally dismiss.
class PaywallPage extends StatefulWidget {
  final bool isDismissible;

  const PaywallPage({super.key, this.isDismissible = true});

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends State<PaywallPage> {
  late final PremiumProvider _premium;

  // Track Pro status at page entry so we only act on *newly* unlocked Pro.
  bool _wasProOnEntry = false;

  @override
  void initState() {
    super.initState();
    _premium = context.read<PremiumProvider>();
    _wasProOnEntry = _premium.isPro;
    _premium.addListener(_onPremiumChanged);
  }

  @override
  void dispose() {
    _premium.removeListener(_onPremiumChanged);
    super.dispose();
  }

  /// Reacts to provider state changes: shows snackbars and pops on success.
  void _onPremiumChanged() {
    if (!mounted) return;

    final err = _premium.lastError;
    if (err != null && err.userMessage.isNotEmpty) {
      // Use info-level snackbar for soft messages (no subscription found).
      if (err.type == PurchaseErrorType.noPreviousPurchases) {
        SnackbarUtils.showInfo(context, err.userMessage);
      } else {
        SnackbarUtils.showError(context, err.userMessage);
      }
      _premium.clearError();
    }

    // Became Pro as a result of this session's purchase or restore.
    if (_premium.isPro && !_wasProOnEntry) {
      SnackbarUtils.showSuccess(context, 'Pro access unlocked!');
      if (context.canPop()) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CloseRow(isDismissible: widget.isDismissible),

            // Scrollable header + feature list + plan cards.
            Expanded(
              child: Consumer<PremiumProvider>(
                builder: (context, premium, _) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PaywallHeader(),
                      const PaywallFeatureList(),
                      const SizedBox(height: 24),

                      if (premium.plans.isEmpty)
                        _PlansUnavailablePlaceholder(isDark: isDark)
                      else
                        ...premium.plans.map(
                          (plan) => PlanCard(
                            plan: plan,
                            isSelected: premium.selectedPlan == plan,
                            onTap: () => premium.selectPlan(plan),
                          ),
                        ),

                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),

            // Fixed CTA pinned at the bottom.
            Consumer<PremiumProvider>(
              builder: (context, premium, _) => _PurchaseCTA(premium: premium),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _CloseRow extends StatelessWidget {
  final bool isDismissible;
  const _CloseRow({required this.isDismissible});

  @override
  Widget build(BuildContext context) {
    if (!isDismissible) return const SizedBox(height: 8);
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
        child: IconButton(
          icon: const Icon(LucideIcons.x),
          onPressed: () => context.pop(),
        ),
      ),
    );
  }
}

class _PlansUnavailablePlaceholder extends StatelessWidget {
  final bool isDark;
  const _PlansUnavailablePlaceholder({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        'Plans unavailable. Check your connection and try again.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _PurchaseCTA extends StatelessWidget {
  final PremiumProvider premium;
  const _PurchaseCTA({required this.premium});

  /// Button label changes based on whether the selected plan has a free trial.
  String get _ctaLabel {
    final trial = premium.selectedPlan?.trialLabel;
    return trial != null ? 'Start $trial' : 'Continue';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasPlans = premium.plans.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Primary action button.
          SizedBox(
            height: 52,
            child: BouncyTapButton(
              variant: ButtonVariant.primary,
              onPressed: hasPlans && !premium.isLoading
                  ? () => premium.purchase()
                  : null,
              child: premium.isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _ctaLabel,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 4),

          // Restore link.
          Center(
            child: TextButton(
              onPressed: premium.isLoading ? null : () => premium.restore(),
              child: Text(
                'Restore purchases',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),

          // Legal micro-copy.
          Text(
            'Auto-renews, cancel anytime on Google Play',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? AppColors.darkTextHint : AppColors.textHint,
            ),
          ),
        ],
      ),
    );
  }
}
