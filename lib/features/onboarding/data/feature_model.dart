/// Mirrors public.features. Drives onboarding cards.
class FeatureItem {
  const FeatureItem({
    required this.id,
    required this.key,
    required this.label,
    required this.description,
    required this.isFree,
    required this.isYetToBeImplemented,
    required this.sortOrder,
  });

  final int id;
  final String key;
  final String label;
  final String? description;
  final bool isFree;
  final bool isYetToBeImplemented;
  final int sortOrder;

  factory FeatureItem.fromJson(Map<String, dynamic> json) {
    return FeatureItem(
      id: json['id'] as int,
      key: json['key'] as String,
      label: json['label'] as String,
      description: json['description'] as String?,
      isFree: (json['is_free'] as bool?) ?? false,
      isYetToBeImplemented:
          (json['is_yet_to_be_implemented'] as bool?) ?? false,
      sortOrder: (json['sort_order'] as int?) ?? 0,
    );
  }
}
