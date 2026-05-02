/// Represents a row in the app_features Supabase table.
class FeatureItemModel {
  final int id;
  final String key;
  final String label;
  final String description;
  final bool isFree;
  final bool isYetToBeImplemented;
  final int displayOrder;

  const FeatureItemModel({
    required this.id,
    required this.key,
    required this.label,
    required this.description,
    required this.isFree,
    required this.isYetToBeImplemented,
    required this.displayOrder,
  });

  factory FeatureItemModel.fromJson(Map<String, dynamic> json) {
    return FeatureItemModel(
      id: json['id'] as int,
      key: json['key'] as String,
      label: json['label'] as String,
      description: json['description'] as String,
      isFree: json['is_free'] as bool,
      isYetToBeImplemented: json['is_yet_to_be_implemented'] as bool,
      displayOrder: json['display_order'] as int,
    );
  }
}
