import 'package:flutter/material.dart';
import '../app_state.dart';
import '../data/reciters.dart';
import '../theme/app_theme.dart';
import '../utils/arabic_numerals.dart';
import '../widgets/photo_card.dart';
import '../widgets/ambient_soft_backdrop.dart';

class AudioScreen extends StatefulWidget {
  const AudioScreen({super.key});

  @override
  State<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  ReciterOption _reciter = kReciters.first;
  int _tab = 0; // 0 = all surahs, 1 = downloaded offline, 2 = radios

  String _formatCountdown(Duration d) {
    final total = d.inSeconds.clamp(0, 86400);
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    String p(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '${p(h)}:${p(m)}:${p(s)}' : '${p(m)}:${p(s)}';
  }

  String _formatDurationArabic(int totalMinutes) {
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (h == 0) return '${arNum(m)} دقيقة';
    if (m == 0) return h == 1 ? 'ساعة واحدة' : '${arNum(h)} ساعات';
    final hLabel = h == 1 ? 'ساعة' : '${arNum(h)} ساعات';
    return '$hLabel و ${arNum(m)} دقيقة';
  }

  void _showSleepTimerSheet() {
    final audio = AppServices.of(context).audio;
    final c = context.appColors;
    final existing = audio.sleepRemaining;
    int selectedHours = existing != null ? existing.inHours.clamp(0, 8) : 0;
    int selectedMinutes = existing != null
        ? ((existing.inSeconds + 59) ~/ 60 % 60).clamp(0, 59)
        : 30;
    if (selectedHours == 0 && selectedMinutes == 0) selectedMinutes = 15;
    final hoursCtrl = TextEditingController(text: '$selectedHours');
    final minsCtrl = TextEditingController(text: '$selectedMinutes');

    void syncControllers(int h, int m) {
      hoursCtrl.text = '$h';
      minsCtrl.text = '$m';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final totalMin =
              (selectedHours * 60 + selectedMinutes).clamp(0, 480);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SafeArea(
              top: false,
              child: ListenableBuilder(
                listenable: audio,
                builder: (_, __) {
                  final activeLeft = audio.sleepRemaining;
                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bedtime_rounded,
                                color: c.gold, size: 22),
                            const SizedBox(width: 8),
                            Text(
                              'مؤقت التلاوة المخصّص',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                            const Spacer(),
                            if (activeLeft != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: c.gold.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: c.gold.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Text(
                                  _formatCountdown(activeLeft),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.gold,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'اختر مدة جاهزة أو خصّص الساعات والدقائق كما تريد (حتى 8 ساعات).',
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                        const SizedBox(height: 14),

                        // Quick presets
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [5, 15, 30, 45, 60, 90].map((m) {
                            final active = totalMin == m;
                            return ChoiceChip(
                              selected: active,
                              label: Text(
                                m >= 60 && m % 60 == 0
                                    ? '${arNum(m ~/ 60)} ساعة'
                                    : '${arNum(m)} د',
                              ),
                              onSelected: (_) {
                                setSheetState(() {
                                  selectedHours = m ~/ 60;
                                  selectedMinutes = m % 60;
                                  syncControllers(
                                      selectedHours, selectedMinutes);
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),

                        // Slider (1..180 min) for fast dragging
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                          decoration: BoxDecoration(
                            color: c.soft.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.line),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'المدة المختارة',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.muted,
                                    ),
                                  ),
                                  Text(
                                    totalMin > 0
                                        ? _formatDurationArabic(totalMin)
                                        : 'اختر دقيقة على الأقل',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: totalMin > 0 ? c.main : c.muted,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                min: 1,
                                max: 180,
                                divisions: 179,
                                value: totalMin.clamp(1, 180).toDouble(),
                                onChanged: (val) {
                                  final rounded = val.round();
                                  setSheetState(() {
                                    selectedHours = rounded ~/ 60;
                                    selectedMinutes = rounded % 60;
                                    syncControllers(
                                        selectedHours, selectedMinutes);
                                  });
                                },
                              ),
                              const SizedBox(height: 6),

                              // Exact Hours & Minutes input + steppers
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: hoursCtrl,
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      decoration: InputDecoration(
                                        labelText: 'ساعات (${arNum(0)}–${arNum(8)})',
                                        isDense: true,
                                        prefixIcon: IconButton(
                                          icon: const Icon(
                                              Icons.remove_rounded,
                                              size: 18),
                                          onPressed: () {
                                            final next = (selectedHours - 1)
                                                .clamp(0, 8);
                                            setSheetState(() {
                                              selectedHours = next;
                                              syncControllers(selectedHours,
                                                  selectedMinutes);
                                            });
                                          },
                                        ),
                                        suffixIcon: IconButton(
                                          icon: const Icon(Icons.add_rounded,
                                              size: 18),
                                          onPressed: () {
                                            final next = (selectedHours + 1)
                                                .clamp(0, 8);
                                            setSheetState(() {
                                              selectedHours = next;
                                              syncControllers(selectedHours,
                                                  selectedMinutes);
                                            });
                                          },
                                        ),
                                      ),
                                      onChanged: (v) {
                                        final parsed = int.tryParse(v.trim());
                                        if (parsed != null) {
                                          setSheetState(() {
                                            selectedHours =
                                                parsed.clamp(0, 8);
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: minsCtrl,
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      decoration: InputDecoration(
                                        labelText: 'دقائق (${arNum(0)}–${arNum(59)})',
                                        isDense: true,
                                        prefixIcon: IconButton(
                                          icon: const Icon(
                                              Icons.remove_rounded,
                                              size: 18),
                                          onPressed: () {
                                            final next = (selectedMinutes - 1)
                                                .clamp(0, 59);
                                            setSheetState(() {
                                              selectedMinutes = next;
                                              syncControllers(selectedHours,
                                                  selectedMinutes);
                                            });
                                          },
                                        ),
                                        suffixIcon: IconButton(
                                          icon: const Icon(Icons.add_rounded,
                                              size: 18),
                                          onPressed: () {
                                            final next = (selectedMinutes + 1)
                                                .clamp(0, 59);
                                            setSheetState(() {
                                              selectedMinutes = next;
                                              syncControllers(selectedHours,
                                                  selectedMinutes);
                                            });
                                          },
                                        ),
                                      ),
                                      onChanged: (v) {
                                        final parsed = int.tryParse(v.trim());
                                        if (parsed != null) {
                                          setSheetState(() {
                                            selectedMinutes =
                                                parsed.clamp(0, 59);
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Start custom timer button
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: totalMin <= 0
                              ? null
                              : () {
                                  audio.setSleepTimerDuration(
                                      Duration(minutes: totalMin));
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'سيُوقف الصوت تلقائياً بعد ${_formatDurationArabic(totalMin)}',
                                      ),
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.timer_rounded, size: 18),
                          label: Text(
                            totalMin > 0
                                ? 'تشغيل المؤقت (${_formatDurationArabic(totalMin)})'
                                : 'اختر مدة للمؤقت',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (activeLeft != null) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () {
                              audio.cancelSleepTimer();
                              Navigator.pop(ctx);
                            },
                            icon:
                                const Icon(Icons.timer_off_rounded, size: 16),
                            label: const Text('إلغاء المؤقت الحالي'),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      hoursCtrl.dispose();
      minsCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    final audio = services.audio;
    final c = context.appColors;

    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        final sleepLeft = audio.sleepRemaining;
        final downloadedList = services.repo.surahs
            .where((s) => audio.isSurahDownloaded(_reciter.id, s.id))
            .toList();
        final listToShow = _tab == 1 ? downloadedList : services.repo.surahs;

        return AmbientSoftBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('التلاوات والإذاعات'),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: FilledButton.tonalIcon(
                  onPressed: _showSleepTimerSheet,
                  icon: Icon(
                    sleepLeft != null
                        ? Icons.bedtime_rounded
                        : Icons.bedtime_outlined,
                    size: 16,
                  ),
                  label: Text(
                    sleepLeft != null ? _formatCountdown(sleepLeft) : 'مؤقت',
                    style: const TextStyle(
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Column(
                  children: [
                    TaaaPhotoBackdrop(
                      assetPath: TaaaPhotos.audioRecitation,
                      fallbackIcon: Icons.headphones_rounded,
                      alignment: const Alignment(0.0, -0.2),
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      scrimColors: [
                        const Color(0xFF2E0D16).withValues(alpha: 0.48),
                        const Color(0xFF2E0D16).withValues(alpha: 0.88),
                      ],
                      child: Row(
                        children: [
                          const Icon(Icons.headphones_rounded,
                              color: Color(0xFFEADCD9), size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'التلاوات العطرة والإذاعات المباشرة',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'استمع مباشرة أو حمّل السور للعمل بدون إنترنت',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.80),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            selected: _tab == 0,
                            showCheckmark: false,
                            selectedColor: c.main,
                            label: Text(
                              'السور (بث وتنزيل)',
                              style: TextStyle(
                                color: _tab == 0
                                    ? (c.isDark ? c.bg : Colors.white)
                                    : c.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onSelected: (_) => setState(() => _tab = 0),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            selected: _tab == 1,
                            showCheckmark: false,
                            selectedColor: c.main,
                            label: Text(
                              'المحمّلة (${arNum(downloadedList.length)})',
                              style: TextStyle(
                                color: _tab == 1
                                    ? (c.isDark ? c.bg : Colors.white)
                                    : c.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onSelected: (_) => setState(() => _tab = 1),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            selected: _tab == 2,
                            showCheckmark: false,
                            selectedColor: c.main,
                            label: Text(
                              'الإذاعات المباشرة',
                              style: TextStyle(
                                color: _tab == 2
                                    ? (c.isDark ? c.bg : Colors.white)
                                    : c.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onSelected: (_) => setState(() => _tab = 2),
                          ),
                        ],
                      ),
                    ),
                    if (_tab != 2) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _reciter.id,
                        decoration:
                            const InputDecoration(labelText: 'القارئ'),
                        items: kReciters
                            .map((r) => DropdownMenuItem(
                                  value: r.id,
                                  child: Text(r.name),
                                ))
                            .toList(),
                        onChanged: (id) {
                          if (id == null) return;
                          setState(() {
                            _reciter = kReciters.firstWhere((r) => r.id == id);
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _tab == 2
                    ? ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          28 + MediaQuery.viewPaddingOf(context).bottom,
                        ),
                        itemCount: kRadios.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final r = kRadios[i];
                          final isThisRadio =
                              audio.currentId == 'radio:${r.id}';
                          final playingThis = isThisRadio && audio.isPlaying;
                          final loadingThis = isThisRadio && audio.isLoading;
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: playingThis ? c.main : c.soft,
                                foregroundColor: playingThis
                                    ? (c.isDark ? c.bg : Colors.white)
                                    : c.main,
                                child: loadingThis
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.main,
                                        ),
                                      )
                                    : Icon(playingThis
                                        ? Icons.pause_rounded
                                        : Icons.radio_rounded),
                              ),
                              title: Text(r.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                audio.currentId == 'radio:${r.id}' &&
                                        audio.playbackError != null
                                    ? audio.playbackError!
                                    : playingThis
                                        ? 'قيد البث المباشر'
                                        : audio.currentId == 'radio:${r.id}' &&
                                                audio.isLoading
                                            ? 'جارٍ الاتصال بالبث...'
                                            : 'بث مباشر على مدار الساعة',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () async {
                                if (playingThis) {
                                  audio.stop();
                                } else {
                                  // Phase 22: try every HTTPS mirror in
                                  // order and tell the user on failure
                                  // instead of failing silently.
                                  await audio.playStream(
                                    id: 'radio:${r.id}',
                                    title: r.name,
                                    subtitle: 'بث مباشر',
                                    url: r.url,
                                    fallbackUrls: r.urls.skip(1).toList(),
                                  );
                                  if (context.mounted &&
                                      audio.streamError != null) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(audio.streamError!),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          );
                        },
                      )
                    : listToShow.isEmpty
                        ? Center(
                            child: Text(
                              'لم تقم بتنزيل أي سورة لهذا القارئ بعد.\nاضغط زر التنزيل بجانب السورة للاستماع بدون إنترنت.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: c.muted, height: 1.7),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              28 + MediaQuery.viewPaddingOf(context).bottom,
                            ),
                            itemCount: listToShow.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final s = listToShow[i];
                              final id = 'surah:${_reciter.id}:${s.id}';
                              final key = audio.surahKey(_reciter.id, s.id);
                              final downloaded =
                                  audio.isSurahDownloaded(_reciter.id, s.id);
                              final pct = audio.surahDownloadProgress[key];
                              final playingThis =
                                  audio.currentId == id && audio.isPlaying;
                              final url = _reciter.surahUrl(s.id);

                              return Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        playingThis ? c.main : c.soft,
                                    foregroundColor: playingThis
                                        ? (c.isDark ? c.bg : Colors.white)
                                        : c.main,
                                    child: Icon(playingThis
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded),
                                  ),
                                  title: Row(
                                    children: [
                                      Text('سورة ${s.name}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      if (downloaded) ...[
                                        const SizedBox(width: 6),
                                        Icon(Icons.offline_pin_rounded,
                                            size: 16, color: c.gold),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    // Phase 22: every download shows its
                                    // real size — live while downloading,
                                    // and the file size once downloaded.
                                    pct != null
                                        ? '${_reciter.name} • نُزّل ${formatBytes(audio.surahDownloadBytes[key] ?? 0)}'
                                            '${audio.surahDownloadTotal[key] != null ? ' من ${formatBytes(audio.surahDownloadTotal[key]!)}' : ''}'
                                        : downloaded
                                            ? '${_reciter.name} • جاهزة بدون إنترنت'
                                                '${audio.surahSizes[key] != null ? ' • ${formatBytes(audio.surahSizes[key]!)}' : ''}'
                                            : '${_reciter.name} • ${arNum(s.totalVerses)} آية',
                                  ),
                                  trailing: pct != null
                                      ? SizedBox(
                                          width: 44,
                                          child: Text(
                                            '${arNum(pct)}٪',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: c.main,
                                              fontSize: 12,
                                            ),
                                          ),
                                        )
                                      : downloaded
                                          ? IconButton(
                                              tooltip: 'حذف الملف المحمّل',
                                              onPressed: () =>
                                                  audio.deleteSurah(
                                                reciterId: _reciter.id,
                                                surahId: s.id,
                                              ),
                                              icon: Icon(
                                                Icons.delete_outline_rounded,
                                                color: c.muted,
                                                size: 20,
                                              ),
                                            )
                                          : IconButton(
                                              tooltip: 'تنزيل للاستماع بدون نت',
                                              onPressed: () async {
                                                final ok =
                                                    await audio.downloadSurah(
                                                  reciterId: _reciter.id,
                                                  surahId: s.id,
                                                  url: url,
                                                );
                                                if (!ok && context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                          'تعذر تحميل السورة — تحقق من الاتصال بالإنترنت'),
                                                    ),
                                                  );
                                                }
                                              },
                                              icon: Icon(
                                                Icons.download_rounded,
                                                color: c.main,
                                              ),
                                            ),
                                  onTap: () {
                                    if (playingThis) {
                                      audio.togglePlayPause();
                                    } else {
                                      audio.playSurah(
                                        reciterId: _reciter.id,
                                        surahId: s.id,
                                        title: 'سورة ${s.name}',
                                        subtitle: _reciter.name,
                                        url: url,
                                      );
                                    }
                                  },
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
        );
      },
    );
  }
}
