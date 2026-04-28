import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/confirmation_dialog.dart';

class DiscardConfirmationDialog {
  DiscardConfirmationDialog._();

  static Future<bool> show(BuildContext context) {
    return ConfirmationDialog.show(
      context,
      title: AppStrings.discardScan,
      message: AppStrings.discardScanBody,
      confirmLabel: AppStrings.discard,
      isDestructive: true,
    );
  }
}
