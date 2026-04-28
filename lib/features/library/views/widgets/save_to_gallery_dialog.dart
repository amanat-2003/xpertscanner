import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_spacing.dart';

/// Lets the user pick which page indices (1-based labels, 0-based values)
/// of a scan to save to the gallery. Returns null on cancel.
class SaveToGalleryDialog extends StatefulWidget {
  const SaveToGalleryDialog({super.key, required this.totalPages});

  final int totalPages;

  static Future<List<int>?> show(BuildContext context, int totalPages) {
    return showDialog<List<int>>(
      context: context,
      builder: (_) => SaveToGalleryDialog(totalPages: totalPages),
    );
  }

  @override
  State<SaveToGalleryDialog> createState() => _SaveToGalleryDialogState();
}

class _SaveToGalleryDialogState extends State<SaveToGalleryDialog> {
  late final Set<int> _selected =
      Set<int>.from(List.generate(widget.totalPages, (i) => i));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.saveImagesToGallery),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${_selected.length} of ${widget.totalPages} selected'),
                  TextButton(
                    onPressed: () => setState(() {
                      if (_selected.length == widget.totalPages) {
                        _selected.clear();
                      } else {
                        _selected
                          ..clear()
                          ..addAll(List.generate(widget.totalPages, (i) => i));
                      }
                    }),
                    child: Text(_selected.length == widget.totalPages
                        ? 'Clear'
                        : 'Select all'),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: List.generate(widget.totalPages, (i) {
                    final selected = _selected.contains(i);
                    return FilterChip(
                      label: Text('Page ${i + 1}'),
                      selected: selected,
                      onSelected: (v) => setState(() {
                        if (v) {
                          _selected.add(i);
                        } else {
                          _selected.remove(i);
                        }
                      }),
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(AppStrings.cancel)),
        FilledButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.of(context).pop(_selected.toList()..sort()),
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
