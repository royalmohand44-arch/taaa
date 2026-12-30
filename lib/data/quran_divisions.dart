/// Standard 60-hizb division boundaries used by the Madinah Mushaf.
/// Each entry is the first verse of that hizb (surah number, ayah number).
const List<({int surah, int ayah})> quranHizbStarts = [
  (surah: 1, ayah: 1),
  (surah: 2, ayah: 75),
  (surah: 2, ayah: 142),
  (surah: 2, ayah: 203),
  (surah: 2, ayah: 253),
  (surah: 3, ayah: 15),
  (surah: 3, ayah: 93),
  (surah: 3, ayah: 171),
  (surah: 4, ayah: 24),
  (surah: 4, ayah: 88),
  (surah: 4, ayah: 148),
  (surah: 5, ayah: 27),
  (surah: 5, ayah: 82),
  (surah: 6, ayah: 36),
  (surah: 6, ayah: 111),
  (surah: 7, ayah: 1),
  (surah: 7, ayah: 88),
  (surah: 7, ayah: 171),
  (surah: 8, ayah: 41),
  (surah: 9, ayah: 34),
  (surah: 9, ayah: 93),
  (surah: 10, ayah: 26),
  (surah: 11, ayah: 6),
  (surah: 11, ayah: 84),
  (surah: 12, ayah: 53),
  (surah: 13, ayah: 19),
  (surah: 15, ayah: 1),
  (surah: 16, ayah: 51),
  (surah: 17, ayah: 1),
  (surah: 17, ayah: 99),
  (surah: 18, ayah: 75),
  (surah: 20, ayah: 1),
  (surah: 21, ayah: 1),
  (surah: 22, ayah: 1),
  (surah: 23, ayah: 1),
  (surah: 24, ayah: 21),
  (surah: 25, ayah: 21),
  (surah: 26, ayah: 111),
  (surah: 27, ayah: 56),
  (surah: 28, ayah: 51),
  (surah: 29, ayah: 46),
  (surah: 31, ayah: 22),
  (surah: 33, ayah: 31),
  (surah: 34, ayah: 24),
  (surah: 36, ayah: 28),
  (surah: 37, ayah: 145),
  (surah: 39, ayah: 32),
  (surah: 40, ayah: 41),
  (surah: 41, ayah: 47),
  (surah: 43, ayah: 24),
  (surah: 46, ayah: 1),
  (surah: 48, ayah: 18),
  (surah: 51, ayah: 31),
  (surah: 55, ayah: 1),
  (surah: 58, ayah: 1),
  (surah: 62, ayah: 1),
  (surah: 67, ayah: 1),
  (surah: 72, ayah: 1),
  (surah: 78, ayah: 1),
  (surah: 87, ayah: 1),
];

/// Returns the hizb containing a verse (numbered 1–60).
int hizbNumberForVerse(int surahNumber, int ayahNumber) {
  for (var i = quranHizbStarts.length - 1; i >= 0; i--) {
    final start = quranHizbStarts[i];
    if (surahNumber > start.surah ||
        (surahNumber == start.surah && ayahNumber >= start.ayah)) {
      return i + 1;
    }
  }
  return 1;
}
