import 'package:flutter/material.dart';

/// Dialog that lets the user select which pages to save to the gallery.
class SaveToGalleryDialog extends StatefulWidget {
  final int pageCount;

  const SaveToGalleryDialog({super.key, required this.pageCount});

  /// Show the dialog. Returns a list of selected page indices, or null.
  static Future<List<int>?> show(BuildContext context, int pageCount) {
    return showDialog<List<int>>(
      context: context,
      builder: (_) => SaveToGalleryDialog(pageCount: pageCount),
    );
  }

  @override
  State<SaveToGalleryDialog> createState() => _SaveToGalleryDialogState();
}

class _SaveToGalleryDialogState extends State<SaveToGalleryDialog> {
  late final Set<int> _selected;

  @override
  void initState() {
    super.initState();
    // Select all by default.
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save to Gallery'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Select all toggle ──
            CheckboxListTile(
              title: const Text('Select All'),
              value: _selected.length == widget.pageCount,
              onChanged: (_) => _toggleAll(),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const Divider(),

            // ── Individual pages ──
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.pageCount,
                itemBuilder: (_, i) {
                  return CheckboxListTile(
                    title: Text('Page ${i + 1}'),
                    value: _selected.contains(i),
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, _selected.toList()..sort()),
          child: Text('Save ${_selected.length} page(s)'),
        ),
      ],
    );
  }
}
