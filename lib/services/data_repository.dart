import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../data/adhkar_virtues.dart';
import '../models/adhkar_models.dart';
import '../models/quran_models.dart';
import 'cache_service.dart';

class DataRepository {
  final CacheService cache;

  DataRepository(this.cache);

  List<Surah> surahs = [];
  Map<int, List<Verse>> pages = {};
  List<Verse> allVerses = [];
  List<ZikrItem> adhkar = [];
  List<HisnItem> hisn = [];
  List<AllahName> names = [];
  bool loaded = false;

  Future<void> loadAll() async {
    if (loaded) return;

    // 1. Quran JSON (cached in Hive for instant offline loads)
    String? rawQuran = cache.quranBox.get('quran_json') as String?;
    if (rawQuran == null || rawQuran.isEmpty) {
      rawQuran = await rootBundle.loadString('assets/data/quran.json');
      await cache.quranBox.put('quran_json', rawQuran);
    }
    final quranList = jsonDecode(rawQuran) as List<dynamic>;
    surahs = quranList
        .map((e) => Surah.fromJson(e as Map<String, dynamic>))
        .toList();

    pages = {};
    allVerses = [];
    for (final s in surahs) {
      for (final v in s.verses) {
        allVerses.add(v);
        pages.putIfAbsent(v.page, () => []).add(v);
      }
    }

    // 2. Adhkar JSON
    String? rawAdhkar = cache.adhkarBox.get('adhkar_json') as String?;
    if (rawAdhkar == null || rawAdhkar.isEmpty) {
      rawAdhkar = await rootBundle.loadString('assets/data/adhkar.json');
      await cache.adhkarBox.put('adhkar_json', rawAdhkar);
    }
    adhkar = (jsonDecode(rawAdhkar) as List<dynamic>)
        .map((e) => ZikrItem.fromJson(e as Map<String, dynamic>))
        .toList();

    // 3. Hisn Al-Muslim JSON
    String? rawHisn = cache.adhkarBox.get('hisn_json') as String?;
    if (rawHisn == null || rawHisn.isEmpty) {
      rawHisn = await rootBundle.loadString('assets/data/hisn.json');
      await cache.adhkarBox.put('hisn_json', rawHisn);
    }
    final loadedHisn = (jsonDecode(rawHisn) as List<dynamic>)
        .map((e) => HisnItem.fromJson(e as Map<String, dynamic>))
        .where((item) => item.isUsable)
        .toList();

    // دمج الأذكار مع منع تكرار النص داخل الباب نفسه، حتى لو اختلف
    // تنسيق العدد أو المصدر. نحتفظ بترتيب أول ظهور ونكمّل الفضل/المرجع
    // من السجل الآخر عند الحاجة، من غير حذف اختلافات النصوص الحقيقية.
    final mergedHisn = <String, HisnItem>{};
    void mergeHisn(HisnItem item) {
      final key = '${adhkarNorm(item.name)}|${adhkarNorm(item.content)}';
      final existing = mergedHisn[key];
      if (existing == null) {
        mergedHisn[key] = item;
      } else {
        mergedHisn[key] = existing.copyWith(
          source: existing.source.isNotEmpty ? existing.source : item.source,
          description: existing.description.isNotEmpty
              ? existing.description
              : item.description,
          reference: existing.reference.isNotEmpty
              ? existing.reference
              : item.reference,
        );
      }
    }

    for (final item in loadedHisn) {
      mergeHisn(item);
    }

    // استيراد قاعدة الأذكار الجديدة من المصدر المرسل، مع حفظ نسخة محلية
    // لتظل الإضافات متاحة دون إنترنت بعد أول تنزيل ناجح.
    final apiHisn = await _loadAzkarApiItems();
    for (final item in apiHisn) {
      mergeHisn(item);
    }

    // المصدر الثاني باب مشترك للصباح والمساء؛ لا نضيف منه إلا السجلات
    // التي لا يظهر نصها أصلًا في البابين المنفصلين.
    final hisnApiItems = await _loadHisnMuslimApiItems(
      <HisnItem>[...loadedHisn, ...apiHisn],
    );
    for (final item in hisnApiItems) {
      mergeHisn(item);
    }

    // استكمال الأذكار الناقصة من طبقة Dart نفسها، مع نفس منع التكرار.
    for (final extra in kSupplementalHisnItems) {
      mergeHisn(extra);
    }
    hisn = mergedHisn.values.toList();

    // 4. 99 Names of Allah
    final rawNames = await rootBundle.loadString('assets/data/names.json');
    names = (jsonDecode(rawNames) as List<dynamic>)
        .map((e) => AllahName.fromJson(e as Map<String, dynamic>))
        .toList();

    loaded = true;
  }

  static const String _azkarApiUrl =
      'https://raw.githubusercontent.com/nawafalqari/azkar-api/56df51279ab6eb86dc2f6202c7de26c8948331c1/azkar.json';
  static const String _azkarApiCacheKey = 'azkar_api_snapshot_v1';

  Future<List<HisnItem>> _loadAzkarApiItems() async {
    String? raw = cache.adhkarBox.get(_azkarApiCacheKey) as String?;
    if (raw == null || raw.isEmpty) {
      try {
        final response = await http
            .get(Uri.parse(_azkarApiUrl))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          raw = utf8.decode(response.bodyBytes);
          await cache.adhkarBox.put(_azkarApiCacheKey, raw);
        }
      } catch (_) {
        // لا نعطّل الأذكار الأساسية إذا تعذر الاتصال بالمصدر.
        return const <HisnItem>[];
      }
    }
    if (raw == null || raw.isEmpty) return const <HisnItem>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const <HisnItem>[];

      final result = <HisnItem>[];

      void collect(dynamic value, String inheritedCategory) {
        if (value is List) {
          for (final child in value) {
            collect(child, inheritedCategory);
          }
          return;
        }

        if (value is! Map) return;

        if (!value.containsKey('content')) {
          for (final entry in value.entries) {
            collect(entry.value, entry.key.toString());
          }
          return;
        }

        final rawCategory =
            (value['category'] ?? inheritedCategory).toString().trim();
        final category = _canonicalApiChapter(rawCategory);
        final count = int.tryParse((value['count'] ?? '').toString().trim());
        final content = _cleanApiAdhkarContent(
          (value['content'] ?? '').toString(),
        );

        if (category.isEmpty ||
            count == null ||
            count < 1 ||
            content.isEmpty) {
          return;
        }

        final reference = (value['reference'] ?? '').toString().trim();
        final item = HisnItem(
          name: category,
          content: content,
          count: count,
          source: reference,
          reference: reference,
          description: (value['description'] ?? '').toString().trim(),
        );
        if (item.isUsable) result.add(item);
      }

      for (final entry in decoded.entries) {
        collect(entry.value, entry.key.toString());
      }
      return result;
    } catch (_) {
      return const <HisnItem>[];
    }
  }

  static const String _hisnMuslimApiUrl =
      'https://www.hisnmuslim.com/api/ar/27.json';
  static const String _hisnMuslimApiCacheKey =
      'hisn_muslim_morning_evening_v1';

  Future<List<HisnItem>> _loadHisnMuslimApiItems(
    List<HisnItem> existingItems,
  ) async {
    String? raw = cache.adhkarBox.get(_hisnMuslimApiCacheKey) as String?;
    if (raw == null || raw.isEmpty) {
      try {
        final response = await http
            .get(Uri.parse(_hisnMuslimApiUrl))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          raw = utf8.decode(response.bodyBytes);
          await cache.adhkarBox.put(_hisnMuslimApiCacheKey, raw);
        }
      } catch (_) {
        return const <HisnItem>[];
      }
    }
    if (raw == null || raw.isEmpty) return const <HisnItem>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const <HisnItem>[];
      final records = decoded['أذكار الصباح والمساء'];
      if (records is! List) return const <HisnItem>[];

      final morningKey = adhkarNorm('أذكار الصباح');
      final eveningKey = adhkarNorm('أذكار المساء');
      final morningAndEvening = existingItems.where((item) {
        final name = adhkarNorm(item.name);
        return name == morningKey || name == eveningKey;
      }).toList();

      final result = <HisnItem>[];
      final seenApiTexts = <String>{};

      for (final value in records) {
        if (value is! Map) continue;
        final count = int.tryParse(
          (value['REPEAT'] ?? '').toString().trim(),
        );
        var content = (value['ARABIC_TEXT'] ?? '').toString().trim();
        if (count == null || count < 1 || content.isEmpty) continue;

        content = content
            .replaceFirst(RegExp(r'^\s*\(\(+'), '')
            .replaceFirst(RegExp(r'\)+\s*
    final normalized = adhkarNorm(category);
    if (normalized == adhkarNorm('أذكار بعد السلام من الصلاة')) {
      return 'الأذكار بعد السلام من الصلاة';
    }
    if (normalized == adhkarNorm('أدعية قرآنية')) {
      return 'أدعية من القرآن الكريم';
    }
    if (normalized == adhkarNorm('أذكار الاستيقاظ')) {
      return 'أذكار الاستيقاظ من النوم';
    }
    return category.trim();
  }

  String _cleanApiAdhkarContent(String raw) {
    var content = raw.replaceAll('\r\n', '\n').trim();
    if (content.isEmpty || content.toLowerCase() == 'stop') return '';

    // بعض أدعية القرآن في المصدر منشورة كسلاسل مقتبسة متداخلة.
    // نستخرج نصوص الأدعية المقتبسة فقط ونتجاهل فواصل التنسيق التالفة.
    if (content.contains(r"\n',") || content.contains("', '")) {
      final quoted = RegExp(r'"([^"]+)"')
          .allMatches(content)
          .map((match) => match.group(1)?.trim() ?? '')
          .where((part) => part.isNotEmpty && part.toLowerCase() != 'stop')
          .toList();
      if (quoted.isEmpty) return '';
      content = quoted.join('\n\n');
    }

    return content
        .replaceAll(RegExp(r'[\u0000-\u0008]'), '')
        .trim();
  }

  Verse dailyVerse() {
    if (allVerses.isEmpty) {
      return const Verse(
        id: 1,
        surahId: 1,
        surahName: 'الفاتحة',
        text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
        page: 1,
        juz: 1,
        num: 1,
      );
    }
    final now = DateTime.now();
    final daySeed = now.year * 372 + now.month * 31 + now.day;
    return allVerses[daySeed % allVerses.length];
  }

  Verse? verseByKey(String? key) {
    if (key == null || key.trim().isEmpty) return null;
    final parts = key.trim().split(':');
    if (parts.length != 2) return null;
    final sId = int.tryParse(parts[0]);
    final vNum = int.tryParse(parts[1]);
    if (sId == null || vNum == null) return null;
    for (final v in allVerses) {
      if (v.surahId == sId && v.num == vNum) return v;
    }
    return null;
  }
}
), '')
            .trim();
        if (content.isEmpty) continue;

        final normalized = adhkarNorm(content);
        if (normalized.length < 12 || !seenApiTexts.add(normalized)) {
          continue;
        }

        // إذا كان النص الكامل أو نصه الأساسي موجودًا بالفعل في الصباح
        // أو المساء، فلا ننشئ نسخة ثانية منه تحت باب مشترك.
        final baseText = content.split('[').first.trim();
        final normalizedBase = adhkarNorm(baseText);
        final alreadyCovered = morningAndEvening.any((item) {
          final local = adhkarNorm(item.content);
          if (local.length < 12) return false;
          return normalized.contains(local) ||
              local.contains(normalized) ||
              (normalizedBase.length >= 12 &&
                  (normalizedBase.contains(local) ||
                      local.contains(normalizedBase)));
        });
        if (alreadyCovered) continue;

        final id = (value['ID'] ?? '').toString().trim();
        final reference =
            id.isEmpty ? 'حصن المسلم' : 'حصن المسلم، رقم $id';
        result.add(
          HisnItem(
            name: 'أذكار الصباح والمساء',
            content: content,
            count: count,
            source: reference,
            reference: reference,
          ),
        );
      }

      return result;
    } catch (_) {
      return const <HisnItem>[];
    }
  }

  String _canonicalApiChapter(String category) {
    final normalized = adhkarNorm(category);
    if (normalized == adhkarNorm('أذكار بعد السلام من الصلاة')) {
      return 'الأذكار بعد السلام من الصلاة';
    }
    if (normalized == adhkarNorm('أدعية قرآنية')) {
      return 'أدعية من القرآن الكريم';
    }
    if (normalized == adhkarNorm('أذكار الاستيقاظ')) {
      return 'أذكار الاستيقاظ من النوم';
    }
    return category.trim();
  }

  String _cleanApiAdhkarContent(String raw) {
    var content = raw.replaceAll('\r\n', '\n').trim();
    if (content.isEmpty || content.toLowerCase() == 'stop') return '';

    // بعض أدعية القرآن في المصدر منشورة كسلاسل مقتبسة متداخلة.
    // نستخرج نصوص الأدعية المقتبسة فقط ونتجاهل فواصل التنسيق التالفة.
    if (content.contains(r"\n',") || content.contains("', '")) {
      final quoted = RegExp(r'"([^"]+)"')
          .allMatches(content)
          .map((match) => match.group(1)?.trim() ?? '')
          .where((part) => part.isNotEmpty && part.toLowerCase() != 'stop')
          .toList();
      if (quoted.isEmpty) return '';
      content = quoted.join('\n\n');
    }

    return content
        .replaceAll(RegExp(r'[\u0000-\u0008]'), '')
        .trim();
  }

  Verse dailyVerse() {
    if (allVerses.isEmpty) {
      return const Verse(
        id: 1,
        surahId: 1,
        surahName: 'الفاتحة',
        text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
        page: 1,
        juz: 1,
        num: 1,
      );
    }
    final now = DateTime.now();
    final daySeed = now.year * 372 + now.month * 31 + now.day;
    return allVerses[daySeed % allVerses.length];
  }

  Verse? verseByKey(String? key) {
    if (key == null || key.trim().isEmpty) return null;
    final parts = key.trim().split(':');
    if (parts.length != 2) return null;
    final sId = int.tryParse(parts[0]);
    final vNum = int.tryParse(parts[1]);
    if (sId == null || vNum == null) return null;
    for (final v in allVerses) {
      if (v.surahId == sId && v.num == vNum) return v;
    }
    return null;
  }
}
