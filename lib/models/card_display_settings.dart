import 'dart:convert';

/// Only card previews are affected; detail dialogs always retain the full data.
class CardDisplaySettings {
  const CardDisplaySettings({
    this.showTime = true,
    this.showLocation = true,
    this.showTeacher = true,
    this.showCategory = true,
    this.showDuration = false,
    this.showDescription = false,
  });

  final bool showTime;
  final bool showLocation;
  final bool showTeacher;
  final bool showCategory;
  final bool showDuration;
  final bool showDescription;

  CardDisplaySettings copyWith({
    bool? showTime,
    bool? showLocation,
    bool? showTeacher,
    bool? showCategory,
    bool? showDuration,
    bool? showDescription,
  }) => CardDisplaySettings(
    showTime: showTime ?? this.showTime,
    showLocation: showLocation ?? this.showLocation,
    showTeacher: showTeacher ?? this.showTeacher,
    showCategory: showCategory ?? this.showCategory,
    showDuration: showDuration ?? this.showDuration,
    showDescription: showDescription ?? this.showDescription,
  );

  Map<String, bool> toMap() => {
    'time': showTime,
    'location': showLocation,
    'teacher': showTeacher,
    'category': showCategory,
    'duration': showDuration,
    'description': showDescription,
  };

  static CardDisplaySettings fromStored(Object? value) {
    try {
      final decoded = value is String ? jsonDecode(value) : value;
      if (decoded is! Map) return const CardDisplaySettings();
      bool read(String key, bool fallback) =>
          decoded[key] is bool ? decoded[key] as bool : fallback;
      return CardDisplaySettings(
        showTime: read('time', true),
        showLocation: read('location', true),
        showTeacher: read('teacher', true),
        showCategory: read('category', true),
        showDuration: read('duration', false),
        showDescription: read('description', false),
      );
    } catch (_) {
      return const CardDisplaySettings();
    }
  }
}
