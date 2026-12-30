class ZikrItem {
  final int type;
  final int count;
  final String content;

  const ZikrItem({
    required this.type,
    required this.count,
    required this.content,
  });

  factory ZikrItem.fromJson(Map<String, dynamic> json) {
    return ZikrItem(
      type: (json['type'] as num?)?.toInt() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 1,
      content: (json['content'] ?? '').toString(),
    );
  }
}

class HisnItem {
  final String name;
  final String content;
  final int count;
  final String source;
  final String description;
  final String reference;

  const HisnItem({
    required this.name,
    required this.content,
    required this.count,
    this.source = '',
    this.description = '',
    this.reference = '',
  });

  bool get isUsable =>
      name.isNotEmpty &&
      content.isNotEmpty &&
      name.toLowerCase() != 'stop' &&
      content.toLowerCase() != 'stop' &&
      count > 0;

  HisnItem copyWith({
    String? name,
    String? content,
    int? count,
    String? source,
    String? description,
    String? reference,
  }) {
    return HisnItem(
      name: name ?? this.name,
      content: content ?? this.content,
      count: count ?? this.count,
      source: source ?? this.source,
      description: description ?? this.description,
      reference: reference ?? this.reference,
    );
  }

  /// Diacritic-stripped Arabic chapter name for reliable grouping & search.
  String get normalizedName => stripArabicTashkeel(name);

  static String stripArabicTashkeel(String s) {
    return s
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
        .trim();
  }

  factory HisnItem.fromJson(Map<String, dynamic> json) {
    final countValue = int.tryParse(
      (json['count'] ?? 1).toString().trim(),
    );
    final reference = (json['reference'] ?? '').toString().trim();
    return HisnItem(
      name: (json['name'] ?? json['category'] ?? '').toString().trim(),
      content: (json['content'] ?? '')
          .toString()
          .replaceAll('\\r\\n', '\\n')
          .trim(),
      count: countValue != null && countValue > 0 ? countValue : 1,
      source: (json['source'] ?? reference).toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      reference: reference,
    );
  }
}

class AllahName {
  final String name;
  final String meaning;

  const AllahName({required this.name, required this.meaning});

  factory AllahName.fromJson(Map<String, dynamic> json) {
    return AllahName(
      name: (json['name'] ?? '').toString(),
      meaning: (json['meaning'] ?? '').toString(),
    );
  }
}
