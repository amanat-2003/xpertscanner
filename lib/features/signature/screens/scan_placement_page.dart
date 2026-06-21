import 'package:flutter/material.dart';
import '../../library/models/scan_model.dart';

class ScanPlacementPage extends StatelessWidget {
  final ScanModel scan;

  const ScanPlacementPage({super.key, required this.scan});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Place Signature'),
      ),
      body: Center(
        child: Text(
          'Placement Screen Placeholder for Scan: ${scan.scanName}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
