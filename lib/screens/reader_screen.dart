import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app_state.dart';
import '../data/sajdah_ayahs.dart';
import '../data/quran_divisions.dart';
import '../models/quran_models.dart';
import '../services/qcf4_mushaf_service.dart';
import '../services/tafseer_service.dart';
import '../theme/app_theme.dart';
import '../utils/arabic_numerals.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/surah_cartouche.dart';

enum _ReaderTone { parchment, pure, night }

const Color _kMushafStopRed = Color(0xFFB3262F);

const List<(String slug, String name)> _kEveryAyahReciters = [
  ('Alafasy_128kbps', 'مشاري العفاسي'),
  ('Husary_128kbps', 'محمود خليل الحصري'),
  ('Minshawy_Murattal_128kbps', 'محمد صديق المنشاوي'),
  ('Abdul_Basit_Murattal_192kbps', 'عبد الباسط عبد الصمد'),
  ('MaherAlMuaiqly128kbps', 'ماهر المعيقلي'),
];

class ReaderScreen extends StatefulWidget {
  final int initialPage;
  final String? initialHighlightKey;

  const ReaderScreen({
    super.key,
    this.initialPage = 1,
    this.initialHighlightKey,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _controller;
  late int _currentPage;
  late final ValueNotifier<int> _currentPageNotifier;

  final Map<int, Future<Qcf4MushafPage>> _pageFutures = {};
  // Phase 22: per-page "display" futures raced against a short timeout so
  // the readable offline fallback appears immediately instead of after a
  // long network timeout when the user has no internet.
  final Map<int, Future<Qcf4MushafPage?>> _displayFutures = {};
  Timer? _savePageTimer;
  int? _pendingSavePage;
  int _pendingPagesRead = 0;
  bool _wakelockInitialized = false;
  AppServices? _services;

  Verse? _selectedVerse;
  Offset? _selectedAnchor;
  String? _searchHighlightKey;
  bool _showControls = false;
  _ReaderTone? _toneOverride;
  int _repeatRemaining = 1;
  String? _repeatingKey;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
    _currentPageNotifier = ValueNotifier<int>(_currentPage);
    _searchHighlightKey = widget.initialHighlightKey;
    _controller = PageController(initialPage: _currentPage - 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppServices.of(context);
    _services = services;
    final settings = services.settings;
    _toneOverride ??= switch (settings.readerToneDefault) {
      'parchment' => _ReaderTone.pure,
      'pure' => _ReaderTone.pure,
      'night' => _ReaderTone.night,
      _ => null,
    };
    if (!_wakelockInitialized) {
      _wakelockInitialized = true;
      if (settings.keepScreenOn) {
        WakelockPlus.enable();
      } else {
        WakelockPlus.disable();
      }
    }
  }

  void _scheduleSaveProgress(int pageNumber, AppServices services) {
    _pendingSavePage = pageNumber;
    _pendingPagesRead++;
    _savePageTimer?.cancel();
    _savePageTimer = Timer(const Duration(milliseconds: 700), () {
      _flushPendingProgress(services);
    });
  }

  void _flushPendingProgress(AppServices services) {
    _savePageTimer?.cancel();
    _savePageTimer = null;
    final page = _pendingSavePage;
    final count = _pendingPagesRead;
    _pendingSavePage = null;
    _pendingPagesRead = 0;
    if (page != null) {
      services.settings.setLastPage(page);
    }
    if (count > 0) {
      services.settings.recordPageRead();
    }
  }

  @override
  void dispose() {
    final services = _services;
    if (services != null) {
      _flushPendingProgress(services);
    } else {
      _savePageTimer?.cancel();
    }
    _currentPageNotifier.dispose();
    WakelockPlus.disable();
    _controller.dispose();
    super.dispose();
  }

  Future<Qcf4MushafPage> _pageFuture(int page, AppServices services) {
    final future = _pageFutures.putIfAbsent(
      page,
      () => Qcf4MushafService.instance.loadPage(page, services.repo),
    );
    // Phase 22: prefetch neighbouring pages (data + font) in the
    // background so swiping feels instant — the next page is already
    // loaded by the time the finger lands on it.
    for (final neighbour in [page - 1, page + 1, page + 2]) {
      if (neighbour >= 1 && neighbour <= 604) {
        _pageFutures.putIfAbsent(
          neighbour,
          () => Qcf4MushafService.instance.loadPage(neighbour, services.repo),
        );
      }
    }
    return future;
  }

  /// Display future: resolves to the QCF4 page, or null if it takes too
  /// long (slow/no connection) — the UI then shows the readable offline
  /// fallback from the bundled text while QCF4 keeps loading underneath;
  /// the exact page swaps in on the next rebuild (swipe away/back or
  /// the fallback's retry button).
  Future<Qcf4MushafPage?> _displayFuture(int page, AppServices services) {
    return _displayFutures.putIfAbsent(page, () {
      return _pageFuture(page, services)
          .then<Qcf4MushafPage?>((p) => p)
          .timeout(
        const Duration(milliseconds: 1400),
        onTimeout: () {
          // Forget this raced future so a later rebuild re-races: by
          // then the real QCF4 load underneath may have finished and
          // the exact page swaps in. The fallback's retry button also
          // forces a fresh attempt immediately.
          _displayFutures.remove(page);
          return null;
        },
      );
    });
  }

  void _retryPage(int page) {
    _pageFutures.remove(page);
    _displayFutures.remove(page);
    Qcf4MushafService.instance.retryPage(page);
    setState(() {});
  }

  _ReaderTone _effectiveTone(AppColors colors) {
    if (_toneOverride != null) return _toneOverride!;
    return colors.isDark ? _ReaderTone.night : _ReaderTone.pure;
  }

  Color _backgroundForTone(_ReaderTone tone) => switch (tone) {
        _ReaderTone.parchment => const Color(0xFFFFFEFC),
        _ReaderTone.pure => const Color(0xFFFFFEFC),
        _ReaderTone.night => const Color(0xFF1B1B1B),
      };

  Color _inkForTone(_ReaderTone tone) => switch (tone) {
        _ReaderTone.parchment => const Color(0xFF1B1B1B),
        _ReaderTone.pure => const Color(0xFF1B1B1B),
        _ReaderTone.night => const Color(0xFFF1EFEB),
      };

  Color _mutedForTone(_ReaderTone tone) => switch (tone) {
        _ReaderTone.parchment => const Color(0xFF66615D),
        _ReaderTone.pure => const Color(0xFF686868),
        _ReaderTone.night => const Color(0xFFA7A7A7),
      };

  AppColors _monoColors(_ReaderTone tone) => tone == _ReaderTone.night
      ? const AppColors(
          bg: Color(0xFF1B1B1B),
          card: Color(0xFF252525),
          text: Color(0xFFF1EFEB),
          muted: Color(0xFFA7A7A7),
          line: Color(0xFF3B3B3B),
          main: Color(0xFFF1EFEB),
          soft: Color(0xFF333333),
          gold: Color(0xFFBEBEBE),
          isDark: true,
        )
      : const AppColors(
          bg: Color(0xFFFFFEFC),
          card: Color(0xFFFAF9F6),
          text: Color(0xFF1B1B1B),
          muted: Color(0xFF686868),
          line: Color(0xFFE1DED8),
          main: Color(0xFF1B1B1B),
          soft: Color(0xFFF0EEE9),
          gold: Color(0xFF777777),
          isDark: false,
        );

  Color _ornamentForTone(_ReaderTone tone) => switch (tone) {
        _ReaderTone.parchment => const Color(0xFF5D5852),
        _ReaderTone.pure => const Color(0xFF5A5A5A),
        _ReaderTone.night => const Color(0xFF929292),
      };

  String _arabicDigits(int value) {
    const western = '0123456789';
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    return value.toString().split('').map((digit) {
      final index = western.indexOf(digit);
      return index < 0 ? digit : eastern[index];
    }).join();
  }

  Verse? _nextVerse(AppServices services, Verse current) {
    final all = services.repo.allVerses;
    final idx = all.indexWhere(
      (v) => v.surahId == current.surahId && v.num == current.num,
    );
    if (idx < 0 || idx + 1 >= all.length) return null;
    return all[idx + 1];
  }

  void _playFromVerse(
    AppServices services,
    Verse verse, {
    bool isRepeatContinuation = false,
  }) {
    if (verse.page != _currentPage) {
      _jumpToPage(verse.page);
    }
    final key = '${verse.surahId}:${verse.num}';
    final repeatMode = services.settings.ayahRepeat; // 1, 3, 5, or 0 (infinite)
    if (!isRepeatContinuation || _repeatingKey != key) {
      _repeatingKey = key;
      _repeatRemaining = repeatMode;
    }

    final reciterSlug = services.settings.ayahReciter;
    final reciterEntry = _kEveryAyahReciters.firstWhere(
      (r) => r.$1 == reciterSlug,
      orElse: () => _kEveryAyahReciters.first,
    );

    services.audio.playAyah(
      surahId: verse.surahId,
      ayahNum: verse.num,
      surahName: verse.surahName,
      reciterFolder: reciterEntry.$1,
      reciterName: reciterEntry.$2,
      onCompleted: () {
        if (!mounted) return;
        // Infinite repeat (0) or remaining loops (>1)
        if (repeatMode == 0) {
          _playFromVerse(services, verse, isRepeatContinuation: true);
          return;
        }
        if (_repeatRemaining > 1) {
          _repeatRemaining--;
          _playFromVerse(services, verse, isRepeatContinuation: true);
          return;
        }
        // Advance sequentially to next ayah
        final next = _nextVerse(services, verse);
        if (next != null) {
          if (mounted && next.page != _currentPage) {
            _controller.animateToPage(
              next.page - 1,
              duration: const Duration(milliseconds: 210),
              curve: Curves.easeOutQuart,
            );
            _currentPage = next.page;
            _currentPageNotifier.value = next.page;
            _scheduleSaveProgress(next.page, services);
          }
          _playFromVerse(services, next);
        }
      },
    );
  }

  void _showOfflineDownloadSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.appColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        final c = context.appColors;
        var cachedCount = 0;
        var loadedCount = false;
        var downloading = false;
        var cancelled = false;
        var progress = 0;
        // Phase 22: sizes so every download shows its real size.
        var cachedBytes = 0; // size already on device
        var totalBytes = 0; // estimated full Mushaf size (0 = unknown yet)
        var liveBytes = 0; // bytes downloaded so far in this run

        return StatefulBuilder(
          builder: (ctx, setSheet) {
            if (!loadedCount) {
              loadedCount = true;
              Qcf4MushafService.instance.countCachedFonts().then((n) {
                if (ctx.mounted) setSheet(() => cachedCount = n);
              });
              Qcf4MushafService.instance.cachedFontsSizeBytes().then((b) {
                if (ctx.mounted) setSheet(() => cachedBytes = b);
              });
              Qcf4MushafService.instance.estimateFullDownloadBytes().then((b) {
                if (ctx.mounted && b > 0) setSheet(() => totalBytes = b);
              });
            }

            final pct = (cachedCount / 604.0).clamp(0.0, 1.0);
            final allDone = cachedCount >= 604;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(Icons.offline_pin_rounded,
                          color: allDone ? c.gold : c.main),
                      const SizedBox(width: 8),
                      Text(
                        'تحميل المصحف للعمل بدون إنترنت',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يمكنك الاحتفاظ بصفحات المصحف العثماني (${arNum(604)} صفحات) داخل جهازك لقراءتها في أي وقت دون اتصال بالإنترنت.${totalBytes > 0 ? ' حجم التحميل الكامل بالمصحف: ${formatBytes(totalBytes)} تقريبًا، ويُحفظ على الجهاز بنفس القدر.' : ''}',
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: downloading ? progress / 604.0 : pct,
                      minHeight: 8,
                      backgroundColor: c.soft,
                      valueColor:
                          AlwaysStoppedAnimation(allDone ? c.gold : c.main),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    downloading
                        ? 'جارٍ التحميل: ${arNum(progress)} / ${arNum(604)} صفحة (${arNum((progress * 100 / 604).round())}٪) — نُزّل ${formatBytes(liveBytes)}${totalBytes > 0 ? ' من ${formatBytes(totalBytes)} الإجمالي' : ''}'
                        : 'المحفوظ حالياً: ${arNum(cachedCount)} / ${arNum(604)} صفحة (${arNum((pct * 100).round())}٪) — الحجم على الجهاز ${formatBytes(cachedBytes)}${totalBytes > 0 ? ' من إجمالي ${formatBytes(totalBytes)}' : ''}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!downloading && !allDone)
                    FilledButton.icon(
                      onPressed: () async {
                        cancelled = false;
                        setSheet(() {
                          downloading = true;
                          progress = cachedCount;
                          liveBytes = cachedBytes;
                        });
                        final finalCount = await Qcf4MushafService.instance
                            .downloadAllFonts(
                          isCancelled: () => cancelled,
                          onProgress: (done, _, bytes) {
                            if (ctx.mounted) {
                              setSheet(() {
                                progress = done;
                                liveBytes = bytes;
                              });
                            }
                          },
                        );
                        final finalBytes = await Qcf4MushafService.instance
                            .cachedFontsSizeBytes();
                        if (ctx.mounted) {
                          setSheet(() {
                            downloading = false;
                            cachedCount = finalCount;
                            cachedBytes = finalBytes;
                          });
                        }
                      },
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        cachedCount > 0
                            ? 'استكمال التحميل (${formatBytes(totalBytes > 0 ? (totalBytes - cachedBytes).clamp(0, totalBytes) : 0)})'
                            : (totalBytes > 0
                                ? 'بدء التحميل الآن (${formatBytes(totalBytes)})'
                                : 'بدء التحميل الآن'),
                      ),
                    )
                  else if (downloading)
                    OutlinedButton.icon(
                      onPressed: () {
                        cancelled = true;
                        setSheet(() => downloading = false);
                      },
                      icon: const Icon(Icons.pause_rounded),
                      label: const Text('إيقاف مؤقت'),
                    ),
                  if (!downloading && cachedCount > 0) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () async {
                        await Qcf4MushafService.instance.clearCachedFonts();
                        if (ctx.mounted) setSheet(() => cachedCount = 0);
                      },
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: Color(0xFF9F2A2A), size: 18),
                      label: const Text(
                        'مسح الصفحات المحفوظة',
                        style: TextStyle(color: Color(0xFF9F2A2A)),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _jumpToPage(int page) {
    final target = page.clamp(1, 604);
    _controller.jumpToPage(target - 1);
    _currentPage = target;
    _currentPageNotifier.value = target;
    if (_selectedVerse != null || _selectedAnchor != null) {
      setState(() {
        _selectedVerse = null;
        _selectedAnchor = null;
      });
    }
    _scheduleSaveProgress(target, AppServices.of(context));
  }

  void _onAyahTap(Verse verse, Offset globalPosition) {
    final same = _selectedVerse != null &&
        _selectedVerse!.surahId == verse.surahId &&
        _selectedVerse!.num == verse.num;
    if (same) {
      setState(() {
        _selectedVerse = null;
        _selectedAnchor = null;
      });
      return;
    }
    setState(() {
      _selectedVerse = verse;
      _selectedAnchor = globalPosition;
    });
  }

  /// Opens a separate, dedicated bottom sheet below for Tafseer Al-Muyassar
  /// while keeping the tapped verse highlighted on the Mushaf page above.
  void _showTafseerSheet(Verse verse) {
    final tone = _effectiveTone(context.appColors);
    final colors = _monoColors(tone);
    final key = '${verse.surahId}:${verse.num}';
    final tafseerFuture =
        TafseerService.instance.getMuyassar(verse.surahId, verse.num);

    showModalBottomSheet(
      context: context,
      backgroundColor: colors.card,
      barrierColor: Colors.black.withValues(alpha: 0.18),
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        final maxH = MediaQuery.sizeOf(sheetCtx).height * 0.48;
        final bottomInset = systemBottomInset(sheetCtx);
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              10,
              18,
              16 + max(bottomInset, MediaQuery.viewInsetsOf(sheetCtx).bottom),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.auto_stories_rounded,
                        size: 18, color: colors.gold),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'التفسير الميسّر • ${verse.surahName} (${arNum(verse.num)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: colors.main,
                        ),
                      ),
                    ),
                    if (isSajdahAyah(verse.surahId, verse.num))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'سجدة',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: colors.gold,
                            ),
                          ),
                        ),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: Icon(Icons.close_rounded,
                          size: 19, color: colors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: FutureBuilder<String?>(
                      future: tafseerFuture,
                      builder: (_, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: colors.main,
                              ),
                            ),
                          );
                        }
                        final text = snap.data;
                        if (text == null || text.isEmpty) {
                          return Text(
                            'لا يتوفر تفسير مسجّل لهذه الآية.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: colors.muted,
                            ),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              text,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.85,
                                color: colors.text,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(
                                      text:
                                          '${verse.text} (${verse.surahName}: ${arNum(verse.num)})\n\nالتفسير الميسّر:\n$text',
                                    ));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text('تم نسخ الآية والتفسير')),
                                    );
                                  },
                                  icon: const Icon(Icons.copy_rounded, size: 16),
                                  label: const Text('نسخ التفسير'),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  onPressed: () => Share.share(
                                    '${verse.text}\n(${verse.surahName}: ${arNum(verse.num)})\n\nالتفسير الميسّر:\n$text',
                                  ),
                                  icon:
                                      const Icon(Icons.share_rounded, size: 16),
                                  label: const Text('مشاركة'),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                // Small key reference keeps unused warning clear if needed
                if (key.isEmpty) const SizedBox.shrink(),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Distinctive ornate double-bordered Mushaf page-number badge (Arabic digits ONLY).
  /// Traditional Mushaf page number, aligned to the outer edge of each page.
  Widget _buildArabicPageBadge(
    int pageNumber,
    Color ink,
    Color ornament,
    Color accentMain,
    bool isNight, {
    bool isKhatmaPage = false,
  }) {
    final frame = isKhatmaPage ? _kMushafStopRed : ornament;
    final fill = isNight ? const Color(0xFF242424) : const Color(0xFFF8F7F4);
    return SizedBox(
      width: 108,
      height: 34,
      child: CustomPaint(
        painter: _MushafPageNumberPainter(
          color: frame.withValues(alpha: 0.92),
          fill: fill.withValues(alpha: isNight ? 0.78 : 0.96),
        ),
        child: Center(
          child: Text(
            _arabicDigits(pageNumber),
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: isKhatmaPage ? _kMushafStopRed : ink.withValues(alpha: 0.94),
              fontFamily: 'Tajawal',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }

  /// Compact, glassmorphic floating action toolbar anchored right above the
  /// tapped ayah so the rest of the Mushaf page remains completely visible.
  Widget _buildFloatingAyahToolbar(
    BuildContext context,
    AppServices services,
    AppColors colors,
    double topPad,
  ) {
    final verse = _selectedVerse!;
    final anchor = _selectedAnchor!;
    final size = MediaQuery.sizeOf(context);
    final key = '${verse.surahId}:${verse.num}';
    final isPlaying = services.audio.playingAyahKey == key;
    final isMarkedStop = services.cache.getStopHighlightKey() == key;

    const barWidth = 286.0;
    const barHeight = 62.0;
    const pointerSize = 7.0;
    const gap = 14.0;

    final showBelow = anchor.dy < (topPad + barHeight + 48);
    final top = (showBelow
            ? (anchor.dy + gap).clamp(topPad + 8, size.height - barHeight - 28)
            : (anchor.dy - barHeight - pointerSize - gap)
                .clamp(topPad + 8, size.height - barHeight - 28))
        .toDouble();

    final left = (anchor.dx - barWidth / 2)
        .clamp(12.0, max(12.0, size.width - barWidth - 12.0))
        .toDouble();
    final arrowX = (anchor.dx - left - pointerSize)
        .clamp(18.0, barWidth - 32.0)
        .toDouble();

    final pillBg = colors.isDark
        ? const Color(0xFF111111).withValues(alpha: 0.96)
        : const Color(0xFF000000).withValues(alpha: 0.94);

    Widget actionBtn({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      Color? iconColor,
    }) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19, color: iconColor ?? Colors.white),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Positioned(
      left: left,
      top: top,
      width: barWidth,
      child: TweenAnimationBuilder<double>(
        key: ValueKey('ayah_bar_$key'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0).toDouble(),
          child: Transform.scale(
            scale: 0.88 + v * 0.12,
            alignment:
                showBelow ? Alignment.topCenter : Alignment.bottomCenter,
            child: child,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showBelow)
              Padding(
                padding: EdgeInsets.only(left: arrowX),
                child: CustomPaint(
                  size: const Size(pointerSize * 2, pointerSize),
                  painter: _ToolbarArrowPainter(color: pillBg, pointUp: true),
                ),
              ),
            Material(
              color: Colors.transparent,
              elevation: 10,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(18),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                    height: barHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        actionBtn(
                          icon: isPlaying
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          label: isPlaying ? 'إيقاف' : 'تلاوة',
                          iconColor: isPlaying
                              ? const Color(0xFFD9D9D9)
                              : Colors.white,
                          onTap: () {
                            if (isPlaying) {
                              services.audio.stop();
                            } else {
                              _playFromVerse(services, verse);
                            }
                            setState(() {
                              _selectedVerse = null;
                              _selectedAnchor = null;
                            });
                          },
                        ),
                        actionBtn(
                          icon: Icons.auto_stories_rounded,
                          label: 'تفسير',
                          iconColor: Colors.white,
                          onTap: () => _showTafseerSheet(verse),
                        ),
                        actionBtn(
                          icon: isMarkedStop
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          label: isMarkedStop ? 'الفاصل' : 'فاصل',
                          iconColor: isMarkedStop
                              ? const Color(0xFFFFFFFF)
                              : const Color(0xFFE0E0E0),
                          onTap: () async {
                            final marked =
                                await services.cache.toggleStopHighlight(key);
                            if (mounted) {
                              setState(() {
                                _selectedVerse = null;
                                _selectedAnchor = null;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(marked
                                      ? 'تم وضع الفاصل عند سورة ${verse.surahName} آية ${arNum(verse.num)}'
                                      : 'تمت إزالة الفاصل'),
                                ),
                              );
                            }
                          },
                        ),
                        actionBtn(
                          icon: Icons.copy_rounded,
                          label: 'نسخ',
                          onTap: () {
                            Clipboard.setData(ClipboardData(
                              text:
                                  '${verse.text} (سورة ${verse.surahName}: ${arNum(verse.num)})',
                            ));
                            setState(() {
                              _selectedVerse = null;
                              _selectedAnchor = null;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ الآية')),
                            );
                          },
                        ),
                        actionBtn(
                          icon: Icons.share_rounded,
                          label: 'مشاركة',
                          onTap: () {
                            setState(() {
                              _selectedVerse = null;
                              _selectedAnchor = null;
                            });
                            Share.share(
                              '${verse.text}\n(سورة ${verse.surahName}: ${arNum(verse.num)})',
                            );
                          },
                        ),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() {
                            _selectedVerse = null;
                            _selectedAnchor = null;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ),
            if (!showBelow)
              Padding(
                padding: EdgeInsets.only(left: arrowX),
                child: CustomPaint(
                  size: const Size(pointerSize * 2, pointerSize),
                  painter: _ToolbarArrowPainter(color: pillBg, pointUp: false),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahBanner({
    required String name,
    required int surahNumber,
    required Color ink,
    required Color ornament,
    required Color paper,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: SurahCartoucheBanner(
        surahName: name,
        surahNumber: surahNumber,
        inkColor: ink,
        goldColor: ornament,
        paperColor: paper,
        height: 52,
      ),
    );
  }

  Widget _buildGlyphLine({
    required Qcf4PageLine line,
    required String fontFamily,
    required double availableWidth,
    required double baseFontSize,
    required Color ink,
    required bool centerLine,
    required String? playingAyahKey,
    required String? stopHighlightKey,
    required Color accentMain,
    required Color accentGold,
    required bool isNight,
  }) {
    final rawLine = line.glyphs.map((glyph) => glyph.character).join('');
    final measure = TextPainter(
      text: TextSpan(
        text: rawLine,
        style: TextStyle(fontFamily: fontFamily, fontSize: baseFontSize),
      ),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();

    final safeWidth = max(1.0, availableWidth - (line.glyphs.length * 2.5 + 6.0));
    final fitRatio = measure.width <= 0
        ? 1.0
        : min(1.0, safeWidth / measure.width);
    final fittedFontSize = (baseFontSize * fitRatio).clamp(9.0, 30.0).toDouble();

    return SizedBox(
      width: availableWidth,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: centerLine ? MainAxisSize.min : MainAxisSize.max,
          textDirection: TextDirection.rtl,
          mainAxisAlignment: centerLine
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: line.glyphs.map((glyph) {
            final glyphKey = '${glyph.verse.surahId}:${glyph.verse.num}';
            final isPlayingAyah =
                playingAyahKey != null && playingAyahKey == glyphKey;
            final isMarkedStop =
                stopHighlightKey != null && stopHighlightKey == glyphKey;
            final selected = (_selectedVerse != null &&
                    _selectedVerse!.surahId == glyph.verse.surahId &&
                    _selectedVerse!.num == glyph.verse.num) ||
                (_searchHighlightKey != null &&
                    _searchHighlightKey == glyphKey);

            final bgColor = isPlayingAyah
                ? accentGold.withValues(alpha: isNight ? 0.34 : 0.30)
                : isMarkedStop
                    ? _kMushafStopRed.withValues(alpha: isNight ? 0.26 : 0.14)
                    : selected
                        ? accentMain.withValues(alpha: isNight ? 0.28 : 0.18)
                        : Colors.transparent;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  _onAyahTap(glyph.verse, details.globalPosition),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6),
                  border: (isPlayingAyah || isMarkedStop)
                      ? Border(
                          bottom: BorderSide(
                            color: isMarkedStop
                                ? _kMushafStopRed.withValues(alpha: 0.94)
                                : accentGold.withValues(
                                    alpha: isPlayingAyah ? 0.92 : 0.78),
                            width: isPlayingAyah ? 1.8 : 1.5,
                          ),
                        )
                      : null,
                ),
                child: Text(
                  glyph.character,
                  maxLines: 1,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: fittedFontSize,
                    height: 1.15,
                    color: ink,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  Widget _buildPageBody({
    required Qcf4MushafPage page,
    required double height,
    required double maxWidth,
    required Color ink,
    required Color ornament,
    required Color paper,
    required double fontScale,
    required String? playingAyahKey,
    required String? stopHighlightKey,
    required Color accentMain,
    required Color accentGold,
    required bool isNight,
  }) {
    var extraUnits = 0.0;
    for (final line in page.lines) {
      if (line.surahStart != null) {
        extraUnits += 0.65;
        if (line.surahStart!.surahId != 1 && line.surahStart!.surahId != 9) {
          extraUnits += 0.7;
        }
      }
    }

    final totalUnits = page.lines.length + extraUnits;
    final rowHeight = height / max(1.0, totalUnits);
    final baseFontSize =
        (rowHeight * 0.64 * fontScale).clamp(12.0, 29.0).toDouble();

    final children = <Widget>[];
    for (final line in page.lines) {
      final surahStart = line.surahStart;
      if (surahStart != null) {
        children.add(
          Expanded(
            flex: 65,
            child: Center(
              child: _buildSurahBanner(
                name: surahStart.surahName,
                surahNumber: surahStart.surahId,
                ink: ink,
                ornament: ornament,
                paper: paper,
              ),
            ),
          ),
        );

        if (surahStart.surahId != 1 && surahStart.surahId != 9) {
          children.add(
            Expanded(
              flex: 70,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: BasmalaCalligraphy(
                    color: ink,
                    fontSize: baseFontSize * 1.78,
                  ),
                ),
              ),
            ),
          );
        }
      }

      children.add(
        Expanded(
          flex: 100,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: _buildGlyphLine(
                line: line,
                fontFamily: page.fontFamily,
                availableWidth: max(1, maxWidth - 2),
                baseFontSize: baseFontSize,
                ink: ink,
                centerLine: page.pageNumber <= 2 || line.glyphs.length <= 7,
                playingAyahKey: playingAyahKey,
                stopHighlightKey: stopHighlightKey,
                accentMain: accentMain,
                accentGold: accentGold,
                isNight: isNight,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }

  Widget _buildOfflineFallbackPage({
    required int pageNumber,
    required AppServices services,
    required _ReaderTone tone,
    required AppColors colors,
    required String? playingAyahKey,
  }) {
    final ink = _inkForTone(tone);
    final muted = _mutedForTone(tone);
    final ornament = _ornamentForTone(tone);
    final paper = _backgroundForTone(tone);
    final verses = services.repo.pages[pageNumber] ?? const <Verse>[];
    final topInset = systemTopInset(context);
    final bottomInset = systemBottomInset(context);
    final fontScale = services.settings.mushafFontScale;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, bottomInset + 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ornament.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ornament.withValues(alpha: 0.55)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_rounded, size: 13, color: muted),
                    const SizedBox(width: 4),
                    Text(
                      'عرض أوفلاين',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _retryPage(pageNumber),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    'إعادة محاولة QCF4',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: colors.main,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'ص ${arNum(pageNumber)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 3),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...verses.expand((v) {
                    final widgets = <Widget>[];
                    if (v.num == 1) {
                      widgets.add(
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: SurahCartoucheBanner(
                            surahName: v.surahName,
                            surahNumber: v.surahId,
                            inkColor: ink,
                            goldColor: ornament,
                            paperColor: paper,
                            height: 58,
                          ),
                        ),
                      );
                      if (v.surahId != 1 && v.surahId != 9) {
                        widgets.add(
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Center(
                              child: BasmalaCalligraphy(
                                color: ink,
                                fontSize: 40 * fontScale,
                              ),
                            ),
                          ),
                        );
                      }
                    }
                    final vKey = '${v.surahId}:${v.num}';
                    final stopKey = services.cache.getStopHighlightKey();
                    final isMarkedStop = stopKey == vKey;
                    final active = playingAyahKey == vKey ||
                        _searchHighlightKey == vKey ||
                        isMarkedStop;
                    widgets.add(
                      GestureDetector(
                        onTapUp: (details) =>
                            _onAyahTap(v, details.globalPosition),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: isMarkedStop
                                ? _kMushafStopRed.withValues(alpha: 0.14)
                                : active
                                    ? colors.gold.withValues(alpha: 0.18)
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${v.text} ﴿${_arabicDigits(v.num)}﴾',
                            textAlign: TextAlign.justify,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              fontSize: 21 * fontScale,
                              height: 1.9,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                    );
                    return widgets;
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          const SizedBox(height: 7),
          Align(
            alignment: pageNumber.isOdd
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: _buildArabicPageBadge(
              pageNumber,
              ink,
              ornament,
              colors.main,
              tone == _ReaderTone.night,
              isKhatmaPage: services.settings.khatmaPages.contains(pageNumber),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(
    int pageNumber,
    AppServices services,
    _ReaderTone tone,
    AppColors colors,
    String? playingAyahKey,
  ) {
    final ink = _inkForTone(tone);
    final muted = _mutedForTone(tone);
    final ornament = _ornamentForTone(tone);

    return FutureBuilder<Qcf4MushafPage?>(
      future: _displayFuture(pageNumber, services),
      builder: (context, snapshot) {
        // Phase 22: show the readable offline fallback (a) on error and
        // (b) when QCF4 takes too long — e.g. no internet on first use.
        // The QCF4 load continues underneath and the exact page swaps in
        // automatically once ready (FutureBuilder rebuilds on completion
        // of... note: timeout resolves null permanently for this page
        // view; use "إعادة محاولة QCF4" in the fallback header to retry).
        if (snapshot.hasError ||
            (snapshot.connectionState == ConnectionState.done &&
                snapshot.data == null)) {
          return _buildOfflineFallbackPage(
            pageNumber: pageNumber,
            services: services,
            tone: tone,
            colors: colors,
            playingAyahKey: playingAyahKey,
          );
        }

        if (!snapshot.hasData) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 25,
                  height: 25,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: ornament,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'تهيئة صفحة المصحف ${_arabicDigits(pageNumber)}',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final page = snapshot.data!;
        final topInset = systemTopInset(context);
        final bottomInset = systemBottomInset(context);

        return Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            topInset + 8,
            12,
            bottomInset + 12,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          page.firstVerse?.surahName ?? '',
                          textAlign: TextAlign.left,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontFamily: 'UthmanicHafs',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'الجزء ${_arabicDigits(page.juz)}  •  الحزب ${_arabicDigits(hizbNumberForVerse(page.firstVerse?.surahId ?? 1, page.firstVerse?.num ?? 1))}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 3),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                  child: LayoutBuilder(
                    builder: (context, constraints) => _buildPageBody(
                      page: page,
                      height: constraints.maxHeight,
                      maxWidth: constraints.maxWidth,
                      ink: ink,
                      ornament: ornament,
                      paper: _backgroundForTone(tone),
                      fontScale: services.settings.mushafFontScale,
                      playingAyahKey: playingAyahKey,
                      stopHighlightKey: services.cache.getStopHighlightKey(),
                      accentMain: colors.main,
                      accentGold: colors.gold,
                      isNight: tone == _ReaderTone.night,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              const SizedBox(height: 7),
              Align(
                alignment: page.pageNumber.isOdd
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: _buildArabicPageBadge(
                  page.pageNumber,
                  ink,
                  ornament,
                  colors.main,
                  tone == _ReaderTone.night,
                  isKhatmaPage: services.settings.khatmaPages.contains(page.pageNumber),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    final tone = _effectiveTone(context.appColors);
    final colors = _monoColors(tone);
    final pageBackground = _backgroundForTone(tone);
    final topPad = systemTopInset(context);
    final bottomPad = systemBottomInset(context);

    return ListenableBuilder(
      listenable: services.audio,
      builder: (context, _) {
        final playingAyahKey = services.audio.playingAyahKey;
        final hasAyahAudio = playingAyahKey != null;

        return Scaffold(
          backgroundColor: pageBackground,
          body: Stack(
            children: [
              GestureDetector(
                onTap: () {
                  if (_selectedVerse != null) {
                    setState(() {
                      _selectedVerse = null;
                      _selectedAnchor = null;
                    });
                    return;
                  }
                  setState(() => _showControls = !_showControls);
                },
                child: PageView.builder(
                  controller: _controller,
                  // Phase 22: preload adjacent pages during the swipe
                  // itself so the next page is ready under the finger.
                  allowImplicitScrolling: true,
                  dragStartBehavior: DragStartBehavior.down,
                  physics: const BouncingScrollPhysics(
                    parent: PageScrollPhysics(),
                  ),
                  itemCount: 604,
                  onPageChanged: (index) {
                    final pageNumber = index + 1;
                    _currentPage = pageNumber;
                    _currentPageNotifier.value = pageNumber;
                    if (_selectedVerse != null ||
                        _selectedAnchor != null ||
                        _searchHighlightKey != null) {
                      setState(() {
                        _selectedVerse = null;
                        _selectedAnchor = null;
                        _searchHighlightKey = null;
                      });
                    }
                    _scheduleSaveProgress(pageNumber, services);
                  },
                  itemBuilder: (context, index) => RepaintBoundary(
                    child: _buildPage(
                      index + 1,
                      services,
                      tone,
                      colors,
                      playingAyahKey,
                    ),
                  ),
                ),
              ),

              // Always-accessible subtle exit pill (no need for phone back button!)
              if (!_showControls)
                Positioned(
                  top: topPad + 6,
                  right: 10,
                  child: Material(
                    color: colors.card.withValues(alpha: 0.78),
                    shape: const CircleBorder(),
                    elevation: 1,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: colors.text.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ),
                ),

              // Live floating playback bar when an ayah is playing
              if (hasAyahAudio && !_showControls)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: bottomPad + 12,
                  child: Material(
                    color: colors.card.withValues(alpha: 0.94),
                    elevation: 6,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colors.gold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.graphic_eq_rounded,
                              color: colors.gold, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  services.audio.currentTitle ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: colors.text,
                                  ),
                                ),
                                Text(
                                  services.audio.currentSubtitle ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: services.audio.togglePlayPause,
                            icon: Icon(
                              services.audio.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_filled_rounded,
                              color: colors.main,
                              size: 30,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: services.audio.stop,
                            icon: const Icon(
                              Icons.stop_circle_outlined,
                              color: Color(0xFF9F2A2A),
                              size: 26,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

          // Compact floating toolbar anchored above tapped ayah
          if (_selectedVerse != null && _selectedAnchor != null)
            _buildFloatingAyahToolbar(context, services, colors, topPad),

          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            top: _showControls ? 0 : -(topPad + 74),
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                  padding: EdgeInsets.fromLTRB(10, topPad + 5, 10, 8),
                  decoration: BoxDecoration(
                    color: colors.card,
                    border: Border(bottom: BorderSide(color: colors.line)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.arrow_forward_rounded, color: colors.text),
                      ),
                      Expanded(
                        child: ValueListenableBuilder<int>(
                          valueListenable: _currentPageNotifier,
                          builder: (_, pageNum, __) => Text(
                            'صفحة ${arNum(pageNum)} / ${arNum(604)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.text,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'الذهاب إلى الفاصل',
                        onPressed: () {
                          final stopKey = services.cache.getStopHighlightKey();
                          final stopVerse = services.repo.verseByKey(stopKey);
                          if (stopVerse == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'لم تضع فاصلاً بعد — انقر على أي آية واختر «فاصل»',
                                ),
                              ),
                            );
                            return;
                          }
                          _jumpToPage(stopVerse.page);
                          setState(() => _searchHighlightKey = stopKey);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'تم الانتقال إلى الفاصل: سورة ${stopVerse.surahName} — آية ${arNum(stopVerse.num)}',
                              ),
                            ),
                          );
                        },
                        icon: Icon(
                          Icons.push_pin_rounded,
                          color: services.cache.getStopHighlightKey() != null
                              ? colors.gold
                              : colors.muted,
                        ),
                      ),
                      IconButton(
                        tooltip: 'تحميل المصحف للعمل بدون إنترنت',
                        onPressed: () => _showOfflineDownloadSheet(context),
                        icon: Icon(
                          Icons.offline_pin_rounded,
                          color: colors.main,
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: _currentPageNotifier,
                        builder: (_, pageNum, __) => IconButton(
                          tooltip: 'تحديد صفحة للختمة',
                          onPressed: () async {
                            await services.settings.toggleKhatmaPage(pageNum);
                            if (mounted) setState(() {});
                          },
                          icon: Icon(
                            services.settings.khatmaPages.contains(pageNum)
                                ? Icons.verified_rounded
                                : Icons.bookmark_border_rounded,
                            color: services.settings.khatmaPages.contains(pageNum)
                                ? _kMushafStopRed
                                : colors.gold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ),
          ),

          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            bottom: _showControls ? 0 : -(bottomPad + 204),
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                  padding: EdgeInsets.fromLTRB(14, 8, 14, bottomPad + 10),
                  decoration: BoxDecoration(
                    color: colors.card,
                    border: Border(top: BorderSide(color: colors.line)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Clean Arabic-only page indicator in ornate frame (slider removed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _currentPageNotifier,
                          builder: (_, pageNum, __) => _buildArabicPageBadge(
                            pageNum,
                            _inkForTone(tone),
                            _ornamentForTone(tone),
                            colors.main,
                            tone == _ReaderTone.night,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _toneDot(
                            _ReaderTone.pure,
                            const Color(0xFFFFFEFC),
                            'نهاري',
                            tone,
                            colors,
                          ),
                          const SizedBox(width: 10),
                          _toneDot(
                            _ReaderTone.night,
                            const Color(0xFF1B1B1B),
                            'ليلي',
                            tone,
                            colors,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Multi-reciter selector & Ayah Repeat Loop (1x / 3x / 5x / ∞)
                      ListenableBuilder(
                        listenable: services.settings,
                        builder: (context, _) {
                          final reciter = services.settings.ayahReciter;
                          final repeat = services.settings.ayahRepeat;
                          return Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: colors.bg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: colors.line),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _kEveryAyahReciters
                                              .any((r) => r.$1 == reciter)
                                          ? reciter
                                          : _kEveryAyahReciters.first.$1,
                                      isDense: true,
                                      isExpanded: true,
                                      dropdownColor: colors.card,
                                      icon: Icon(Icons.keyboard_arrow_down,
                                          size: 18, color: colors.muted),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: colors.text,
                                        fontFamily: 'Tajawal',
                                      ),
                                      items: _kEveryAyahReciters
                                          .map(
                                            (r) => DropdownMenuItem(
                                              value: r.$1,
                                              child: Text(
                                                r.$2,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          services.settings.setAyahReciter(v);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Wrap(
                                spacing: 4,
                                children: [1, 3, 5, 0].map((m) {
                                  final active = repeat == m;
                                  final lbl = m == 0 ? '∞' : '$m×';
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      services.settings.setAyahRepeat(m);
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? colors.main
                                            : colors.bg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: active
                                              ? colors.main
                                              : colors.line,
                                        ),
                                      ),
                                      child: Text(
                                        lbl,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: active
                                              ? (colors.isDark
                                                  ? Colors.black
                                                  : Colors.white)
                                              : colors.text,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ),
          ),
        ],
      ),
    );
      },
    );
  }

  Widget _toneDot(
    _ReaderTone selectedTone,
    Color color,
    String label,
    _ReaderTone activeTone,
    AppColors colors,
  ) {
    final selected = selectedTone == activeTone;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _toneOverride = selectedTone);
        final services = _services;
        if (services != null) {
          unawaited(services.settings.setReaderToneDefault(
            selectedTone == _ReaderTone.night ? 'night' : 'pure',
          ));
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.soft : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? colors.main : colors.line,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: colors.muted.withValues(alpha: 0.5)),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? colors.main : colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _MushafPageNumberPainter extends CustomPainter {
  final Color color;
  final Color fill;
  const _MushafPageNumberPainter({required this.color, required this.fill});

  Path _frame(Size size, {double inset = 0}) {
    final left = inset + 2.5;
    final right = size.width - inset - 2.5;
    final top = inset + 2.5;
    final bottom = size.height - inset - 2.5;
    final mid = (top + bottom) / 2;
    final center = size.width / 2;
    return Path()
      ..moveTo(left + 8, mid)
      ..cubicTo(left - 1, mid - 6, left + 1, top + 1, left + 13, top + 1)
      ..quadraticBezierTo(center, top - 1, right - 13, top + 1)
      ..cubicTo(right - 1, top + 1, right + 1, mid - 6, right - 8, mid)
      ..cubicTo(right + 1, mid + 6, right - 1, bottom - 1, right - 13, bottom - 1)
      ..quadraticBezierTo(center, bottom + 1, left + 13, bottom - 1)
      ..cubicTo(left + 1, bottom - 1, left - 1, mid + 6, left + 8, mid)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _frame(size);
    canvas.drawPath(outer, Paint()..color = fill);
    canvas.drawPath(outer, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0);
    canvas.drawPath(_frame(size, inset: 2.2), Paint()
      ..color = color.withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55);
    final mid = size.height / 2;
    final flourish = Paint()
      ..color = color.withValues(alpha: 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..strokeCap = StrokeCap.round;
    for (final rightSide in [false, true]) {
      final x = rightSide ? size.width - 9.0 : 9.0;
      final direction = rightSide ? -1.0 : 1.0;
      final curl = Path()
        ..moveTo(x, mid - 5)
        ..quadraticBezierTo(x + direction * 5, mid - 2, x, mid)
        ..quadraticBezierTo(x + direction * 5, mid + 2, x, mid + 5);
      canvas.drawPath(curl, flourish);
      canvas.drawCircle(Offset(x + direction * 4, mid), 1.05,
        Paint()..color = color.withValues(alpha: 0.9));
    }
  }

  @override
  bool shouldRepaint(covariant _MushafPageNumberPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fill != fill;
}

class _ToolbarArrowPainter extends CustomPainter {
  final Color color;
  final bool pointUp;
  const _ToolbarArrowPainter({required this.color, required this.pointUp});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointUp) {
      path.moveTo(0, size.height);
      path.lineTo(size.width / 2, 0);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(0, 0);
      path.lineTo(size.width / 2, size.height);
      path.lineTo(size.width, 0);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ToolbarArrowPainter old) =>
      old.color != color || old.pointUp != pointUp;
}
