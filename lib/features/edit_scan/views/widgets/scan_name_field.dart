import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';

class ScanNameField extends StatelessWidget {
  const ScanNameField({
    super.key,
    required this.controller,
  });

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.sentences,
      validator: (v) {
        final trimmed = v?.trim() ?? '';
        if (trimmed.isEmpty) return 'Name your scan.';
        return null;
      },
      decoration: const InputDecoration(
        labelText: AppStrings.scanName,
        prefixIcon: Icon(Icons.title),
      ),
    );
  }
}
