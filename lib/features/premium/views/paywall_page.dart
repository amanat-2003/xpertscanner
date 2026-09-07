import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../models/purchase_error.dart';
import '../providers/premium_provider.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';

/// Full-screen paywall using RevenueCat's native UI.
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

  void _onPremiumChanged() {
    if (!mounted) return;

    final err = _premium.lastError;
    if (err != null && err.userMessage.isNotEmpty) {
      if (err.type == PurchaseErrorType.noPreviousPurchases) {
        SnackbarUtils.showInfo(context, err.userMessage);
      } else {
        SnackbarUtils.showError(context, err.userMessage);
      }
      _premium.clearError();
    }

    if (_premium.isPro && !_wasProOnEntry) {
      SnackbarUtils.showSuccess(context, 'Pro access unlocked!');
      if (context.canPop()) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkBackground
          : AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            const PaywallView(),
            if (widget.isDismissible)
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => context.pop(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
