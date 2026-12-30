/// تحويل الأرقام اللاتينية (0123456789) إلى أرقام عربية مشرقية (٠١٢٣٤٥٦٧٨٩)
/// في كل نصوص العرض — الأوقات والعدادات والتواريخ والأحجام والنتائج.
/// لا يُستخدم في حقول الإدخال الرقمية (تبقى لاتينية للتحليل الآمن).
String arNum(Object? value) {
  const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return value
      .toString()
      .replaceAllMapped(RegExp(r'[0-9]'), (m) => eastern[int.parse(m[0]!)]);
}

/// تنسيق حجم ملف/تنزيل بأرقام عربية دائمًا، مهما صغُر الحجم:
/// بايتات دقيقة تحت الكيلوبايت، ثم ك.ب / م.ب / ج.ب بمنزلة عشرية واحدة.
String formatBytes(int bytes) {
  if (bytes < 0) bytes = 0;
  if (bytes < 1024) {
    return '${arNum(bytes)} بايت';
  }
  String scaled(double v) =>
      arNum(v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
          .replaceAll('.', '٫');
  if (bytes < 1024 * 1024) {
    return '${scaled(bytes / 1024)} ك.ب';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${scaled(bytes / (1024 * 1024))} م.ب';
  }
  return '${scaled(bytes / (1024 * 1024 * 1024))} ج.ب';
}
