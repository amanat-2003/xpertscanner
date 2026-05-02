import 'package:flutter/material.dart';
import '../../../../core/widgets/shimmer_box.dart';

/// Skeleton placeholder that mirrors the [ScanCard] layout while data loads.
class ShimmerScanCard extends StatelessWidget {
  const ShimmerScanCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: icon + title/subtitle
          Row(
            children: [
              const ShimmerBox(width: 28, height: 28, borderRadius: BorderRadius.all(Radius.circular(6))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    ShimmerBox(height: 14, borderRadius: BorderRadius.all(Radius.circular(4))),
                    SizedBox(height: 6),
                    ShimmerBox(width: 120, height: 11, borderRadius: BorderRadius.all(Radius.circular(4))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Action chips row
          Row(
            children: const [
              ShimmerBox(width: 80, height: 28, borderRadius: BorderRadius.all(Radius.circular(20))),
              SizedBox(width: 8),
              ShimmerBox(width: 90, height: 28, borderRadius: BorderRadius.all(Radius.circular(20))),
              SizedBox(width: 8),
              ShimmerBox(width: 70, height: 28, borderRadius: BorderRadius.all(Radius.circular(20))),
            ],
          ),
        ],
      ),
    );
  }
}
