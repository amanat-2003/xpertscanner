import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/drag_handle.dart';
import '../../../../core/widgets/glass_container.dart';

/// Bottom sheet that lets the user select which pages to save to the gallery.
class SaveToGalleryDialog {
  SaveToGalleryDialog._();

  static Future<List<int>?> show(BuildContext context, int pageCount) {
    return showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SaveToGallerySheet(pageCount: pageCount),
    );
  }
}

class _SaveToGallerySheet extends StatefulWidget {
  final int pageCount;
  const _SaveToGallerySheet({required this.pageCount});

  @override
  State<_SaveToGallerySheet> createState() => _SaveToGallerySheetState();
}

class _SaveToGallerySheetState extends State<_SaveToGallerySheet> {
  late final Set<int> _selected;

  @override
  void initState() {
    super.initState();
    _selected = Set<int>.from(List.generate(widget.pageCount, (i) => i));
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == widget.pageCount) {
        _selected.clear();
      } else {
        _selected.addAll(List.generate(widget.pageCount, (i) => i));
      }
    });
  }

  void _submit() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(_selected.toList()..sort());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return GlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollController) {
          return Column(
            children: [
              const DragHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: Row(
                  children: [
                    Text(
                      'Save to Gallery',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              // Select all toggle
              CheckboxListTile(
                title: const Text('Select All'),
                value: _selected.length == widget.pageCount,
                activeColor: accentColor,
                onChanged: (_) => _toggleAll(),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const Divider(height: 1),
              // Page list
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: widget.pageCount,
                  itemBuilder: (_, i) {
                    return CheckboxListTile(
                      title: Text('Page ${i + 1}'),
                      value: _selected.contains(i),
                      activeColor: accentColor,
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selected.add(i);
                          } else {
                            _selected.remove(i);
                          }
                        });
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  12,
                  24,
                  MediaQuery.viewInsetsOf(context).bottom + 24,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: BouncyTap(
                    onTap: _selected.isEmpty ? null : _submit,
                    child: ElevatedButton(
                      onPressed: null,
                      child: Text('Save ${_selected.length} page(s)'),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
