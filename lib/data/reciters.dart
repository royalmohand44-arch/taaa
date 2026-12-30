class ReciterOption {
  final String id;
  final String name;
  final String baseUrl;
  final String subtitle;

  const ReciterOption({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.subtitle,
  });

  String surahUrl(int surahId) {
    final padded = surahId.toString().padLeft(3, '0');
    return '$baseUrl/$padded.mp3';
  }
}

class RadioStation {
  final String id;
  final String name;

  /// Ordered stream mirrors (all HTTPS). The player tries them in order
  /// and falls through on failure — a single dead URL must never again
  /// leave the radio silently broken (Phase 22 fix: Radiojar 302-
  /// downgrades HTTPS→HTTP which Android blocks, and one Qurango backup
  /// returned HTTP 500, so the old single-URL setup failed outright).
  final List<String> urls;

  const RadioStation({
    required this.id,
    required this.name,
    required this.urls,
  });

  /// Primary (first) mirror — kept for callers that only need one URL.
  String get url => urls.first;
}

const List<ReciterOption> kReciters = [
  ReciterOption(
    id: 'alafasy',
    name: 'مشاري راشد العفاسي',
    baseUrl: 'https://server8.mp3quran.net/afs',
    subtitle: 'حفص عن عاصم',
  ),
  ReciterOption(
    id: 'husary',
    name: 'محمود خليل الحصري',
    baseUrl: 'https://server13.mp3quran.net/husr',
    subtitle: 'حفص عن عاصم',
  ),
  ReciterOption(
    id: 'abdulbasit',
    name: 'عبد الباسط عبد الصمد',
    baseUrl: 'https://server7.mp3quran.net/basit/Almusshaf-Al-Mojawwad',
    subtitle: 'مجود',
  ),
  ReciterOption(
    id: 'minshawi',
    name: 'محمد صديق المنشاوي',
    baseUrl: 'https://server10.mp3quran.net/minsh',
    subtitle: 'مرتل',
  ),
  ReciterOption(
    id: 'maher',
    name: 'ماهر المعيقلي',
    baseUrl: 'https://server12.mp3quran.net/maher',
    subtitle: 'حفص عن عاصم',
  ),
  ReciterOption(
    id: 'shuraym',
    name: 'سعود الشريم',
    baseUrl: 'https://server7.mp3quran.net/shur',
    subtitle: 'حفص عن عاصم',
  ),
  ReciterOption(
    id: 'shatri',
    name: 'أبو بكر الشاطري',
    baseUrl: 'https://server11.mp3quran.net/shatri',
    subtitle: 'حفص عن عاصم',
  ),
];

const List<RadioStation> kRadios = [
  RadioStation(
    id: 'quran_cairo',
    name: 'إذاعة القرآن الكريم — القاهرة',
    // Pure-HTTPS mirrors FIRST (the old Radiojar primary 302-downgrades
    // to plain HTTP, which Android's cleartext policy rejects).
    urls: [
      'https://awwabradio.com/cairo',
      'https://radio.xecod.com/station/quran-cairo',
      'https://backup.qurango.net/radio/mix',
      'https://stream.radiojar.com/8s5u5tpdtwzuv',
    ],
  ),
  RadioStation(
    id: 'quran_makkah',
    name: 'إذاعة القرآن الكريم — السعودية',
    urls: [
      'https://qurango.net/radio/mix',
      'https://stream.radiojar.com/0tpy1h0kxtzuv',
      'https://backup.qurango.net/radio/mix',
    ],
  ),
  RadioStation(
    id: 'ruqyah',
    name: 'إذاعة الرقية الشرعية',
    urls: [
      'https://qurango.net/radio/roqiah',
      'https://backup.qurango.net/radio/roqiah',
    ],
  ),
  RadioStation(
    id: 'tafsir',
    name: 'إذاعة تفسير القرآن الكريم',
    urls: [
      'https://qurango.net/radio/mukhtasartafsir',
      'https://backup.qurango.net/radio/mukhtasartafsir',
    ],
  ),
];
