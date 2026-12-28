import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_state.dart';
import '../data/cities.dart';
import '../models/prayer_models.dart';
import '../services/prayer_service.dart';
import '../services/widget_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_soft_backdrop.dart';
import 'main_shell.dart';

/// Concise, luxury 3-step onboarding tour for brand-new users:
/// 1. Welcome to TAA'A & core daily essentials (pure B&W Quran, Adhan, Adhkar).
/// 2. Full-screen Adhan, Muezzin selection & smart daily reminders.
/// 3. Automatic GPS location & regional prayer calculation setup with live
///    preview of today's 5 prayer times + manual city fallback.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _locating = false;
  bool _finishing = false;
  String? _statusMessage;
  bool _statusOk = false;

  static const List<String> _quickCities = [
    'القاهرة',
    'بنها',
    'الإسكندرية',
    'مكة المكرمة',
    'المدينة المنورة',
    'الرياض',
    'جدة',
    'دبي',
    'الكويت',
    'الدوحة',
    'عمّان',
    'بغداد',
    'القدس',
    'الدار البيضاء',
    'إسطنبول',
    'لندن',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _detectLocationAndSchedule() async {
    if (_locating) return;
    HapticFeedback.lightImpact();
    setState(() {
      _locating = true;
      _statusMessage = 'جارٍ تحديد موقعك وضبط مواقيت الصلاة...';
      _statusOk = false;
    });

    final services = AppServices.of(context);
    final ok = await services.prayer.detectGpsLocation();
    if (!mounted) return;

    if (ok) {
      await services.notifications.scheduleDailyPrayers(
        settings: services.settings,
        prayerService: services.prayer,
      );
      await WidgetService.updatePrayerWidget(
        settings: services.settings,
        prayerService: services.prayer,
      );
      if (!mounted) return;
      final methodLabel = kCalcMethods
          .firstWhere(
            (m) => m.key == services.settings.calcMethod,
            orElse: () => kCalcMethods.first,
          )
          .label;
      setState(() {
        _locating = false;
        _statusOk = true;
        _statusMessage =
            'تم ضبط موقعك: ${services.settings.cityName} • $methodLabel';
      });
    } else {
      setState(() {
        _locating = false;
        _statusOk = false;
        _statusMessage =
            'تعذّر تحديد الموقع تلقائياً — يمكنك اختيار مدينتك من القائمة بالأسفل';
      });
    }
  }

  Future<void> _selectCity(CityPreset city) async {
    HapticFeedback.selectionClick();
    final services = AppServices.of(context);
    await services.prayer.applyCityPreset(city);
    await services.notifications.scheduleDailyPrayers(
      settings: services.settings,
      prayerService: services.prayer,
    );
    await WidgetService.updatePrayerWidget(
      settings: services.settings,
      prayerService: services.prayer,
    );
    if (!mounted) return;
    final methodLabel = kCalcMethods
        .firstWhere(
          (m) => m.key == services.settings.calcMethod,
          orElse: () => kCalcMethods.first,
        )
        .label;
    setState(() {
      _statusOk = true;
      _statusMessage = 'تم ضبط ${city.name} تلقائياً • $methodLabel';
    });
  }

  Future<void> _openCityPicker() async {
    final c = context.appColors;
    final selected = await showModalBottomSheet<CityPreset>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.45,
          maxChildSize: 0.90,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.line,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Row(
                    children: [
                      Icon(Icons.location_city_rounded,
                          color: c.gold, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        'اختر مدينتك',
                        style: AppTextStyles.screenTitle(c.text, size: 19),
                      ),
                    ],
                  ),
                ),
                Divider(color: c.line, height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: kCities.length,
                    itemBuilder: (_, i) {
                      final city = kCities[i];
                      final methodKey = PrayerService.recommendedCalcMethod(
                        city.lat,
                        city.lng,
                        tz: city.timezone,
                      );
                      final methodName = kCalcMethods
                          .firstWhere(
                            (m) => m.key == methodKey,
                            orElse: () => kCalcMethods.first,
                          )
                          .label;
                      return ListTile(
                        leading: Icon(Icons.place_rounded,
                            color: c.gold, size: 20),
                        title: Text(
                          city.name,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        subtitle: Text(
                          methodName,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontSize: 12,
                            color: c.muted,
                          ),
                        ),
                        onTap: () => Navigator.of(sheetCtx).pop(city),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    if (selected != null && mounted) {
      await _selectCity(selected);
    }
  }

  void _nextPage() {
    HapticFeedback.selectionClick();
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finishOnboarding() async {
    if (_finishing) return;
    HapticFeedback.mediumImpact();
    setState(() => _finishing = true);

    final services = AppServices.of(context);
    // Request notification permission cleanly on first entry (non-blocking if denied)
    try {
      await services.notifications.requestPermissions();
    } catch (_) {}
    await services.notifications.scheduleDailyPrayers(
      settings: services.settings,
      prayerService: services.prayer,
    );
    await WidgetService.updatePrayerWidget(
      settings: services.settings,
      prayerService: services.prayer,
    );
    await services.settings.setOnboardingDone(true);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const MainShell(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return Scaffold(
      body: AmbientSoftBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // Top bar: brand & skip button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: c.card.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded,
                              size: 14, color: c.gold),
                          const SizedBox(width: 6),
                          Text(
                            'جولة سريعة',
                            style: TextStyle(
                              fontFamily: AppFonts.tasees,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (_page < 2)
                      TextButton(
                        onPressed: () {
                          _pageController.animateToPage(
                            2,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: Text(
                          'ضبط الموقع مباشرة',
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.gold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Swipeable 3-step pages
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (idx) => setState(() => _page = idx),
                  children: [
                    _buildWelcomeStep(c),
                    _buildAdhanStep(c),
                    _buildLocationSetupStep(c),
                  ],
                ),
              ),

              // Bottom progress dots & primary CTA
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final active = i == _page;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 6,
                          width: active ? 26 : 8,
                          decoration: BoxDecoration(
                            color: active
                                ? c.gold
                                : c.muted.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: AppGradients.roseGoldAction(),
                          boxShadow: [
                            BoxShadow(
                              color: TaaaBrand.darkAbyss.withValues(alpha: 0.32),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: _finishing
                                ? null
                                : (_page < 2 ? _nextPage : _finishOnboarding),
                            child: Center(
                              child: _finishing
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: TaaaBrand.darkWine,
                                      ),
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _page < 2
                                              ? 'التالي'
                                              : 'ابدأ استخدام طاعة',
                                          style: const TextStyle(
                                            fontFamily: AppFonts.bunyaad,
                                            fontFamilyFallback: [AppFonts.body],
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            color: TaaaBrand.darkWine,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          _page < 2
                                              ? Icons.arrow_back_rounded
                                              : Icons.check_circle_rounded,
                                          size: 20,
                                          color: TaaaBrand.darkWine,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeStep(AppColors c) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: c.gold.withValues(alpha: 0.60),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: TaaaBrand.darkAbyss.withValues(alpha: 0.42),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/images/app_icon.png', fit: BoxFit.cover),
          ),
          const SizedBox(height: 22),
          Text(
            'أهلاً بك في طاعة',
            textAlign: TextAlign.center,
            style: AppTextStyles.screenTitle(c.text, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            'رفيقك اليومي للعبادة والسكينة',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionHeading(c.gold, size: 16),
          ),
          const SizedBox(height: 24),
          _featureRow(
            c,
            Icons.menu_book_rounded,
            'المصحف الشريف بالأبيض والأسود',
            'صفحة قراءة نقية عالية التباين بخط المدينة والتفسير الميسر بدون تشويش.',
          ),
          const SizedBox(height: 12),
          _featureRow(
            c,
            Icons.access_time_filled_rounded,
            'مواقيت دقيقة وأذكار يومية',
            'حساب أوفلاين دقيق لمواقيت الصلاة، وأذكار الصباح والمساء، والختمة، والقبلة.',
          ),
          const SizedBox(height: 12),
          _featureRow(
            c,
            Icons.explore_rounded,
            'تجربة هادئة وسريعة',
            'تصميم عربي متناسق بوضعين فاتح وداكن يعمل دون إنترنت في كل وقت.',
          ),
        ],
      ),
    );
  }

  Widget _buildAdhanStep(AppColors c) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.burgundyHero(),
              border: Border.all(
                color: c.gold.withValues(alpha: 0.70),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: c.gold.withValues(alpha: 0.22),
                  blurRadius: 28,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(Icons.mosque_rounded, size: 44, color: c.gold),
          ),
          const SizedBox(height: 22),
          Text(
            'أذان كامل بوقته',
            textAlign: TextAlign.center,
            style: AppTextStyles.screenTitle(c.text, size: 27),
          ),
          const SizedBox(height: 8),
          Text(
            'شاشة أذان كاملة وخطوط واضحة وموزونة',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionHeading(c.gold, size: 15.5),
          ),
          const SizedBox(height: 24),
          _featureRow(
            c,
            Icons.fullscreen_rounded,
            'شاشة أذان كاملة من الحافة للحافة',
            'تغطي كامل الشاشة مع أزرار واضحة لإيقاف الأذان أو كتمه أو الانتقال للصلاة.',
          ),
          const SizedBox(height: 12),
          _featureRow(
            c,
            Icons.record_voice_over_rounded,
            'اختيار المؤذن ودعاء ما بعد الأذان',
            'يمكنك تخصيص صوت المؤذن لكل صلاة مع دعاء ما بعد الأذان بصوت الشيخ الشعراوي.',
          ),
          const SizedBox(height: 12),
          _featureRow(
            c,
            Icons.notifications_active_rounded,
            'تنبيهات الأذكار الصوتية واليومية',
            'رسائل تذكير لطيفة بأذكار الصباح والمساء وبعد الصلاة وقبل النوم.',
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSetupStep(AppColors c) {
    final services = AppServices.of(context);
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final s = services.settings;
        final todayTimes = services.prayer.calculateForDate(DateTime.now());
        final methodLabel = kCalcMethods
            .firstWhere(
              (m) => m.key == s.calcMethod,
              orElse: () => kCalcMethods.first,
            )
            .label;
        final quickList = kCities
            .where((city) => _quickCities.contains(city.name))
            .toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            children: [
              Text(
                'ضبط موقعك والمواقيت',
                textAlign: TextAlign.center,
                style: AppTextStyles.screenTitle(c.text, size: 25),
              ),
              const SizedBox(height: 6),
              Text(
                'حدد موقعك تلقائياً أو اختر مدينتك لحساب أوقات الصلاة بدقة',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 13.5,
                  color: c.muted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),

              // Auto GPS detect button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: TaaaBrand.royalBurgundy,
                    foregroundColor: TaaaBrand.dustyRose,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: c.gold.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  onPressed: _locating ? null : _detectLocationAndSchedule,
                  icon: _locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: TaaaBrand.dustyRose,
                          ),
                        )
                      : Icon(Icons.my_location_rounded, color: c.gold),
                  label: Text(
                    _locating
                        ? 'جارٍ تحديد الموقع...'
                        : 'تحديد موقعي وضبط المواقيت تلقائياً',
                    style: const TextStyle(
                      fontFamily: AppFonts.bunyaad,
                      fontFamilyFallback: [AppFonts.body],
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              if (_statusMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: _statusOk
                        ? TaaaBrand.royalBurgundy.withValues(alpha: 0.42)
                        : c.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _statusOk ? c.gold.withValues(alpha: 0.6) : c.line,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _statusOk
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: _statusOk ? c.gold : c.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // Live preview of today's 5 prayers
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded,
                            size: 18, color: c.gold),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            s.cityName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.cardTitle(c.text, size: 15.5),
                          ),
                        ),
                        Text(
                          methodLabel,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.gold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: todayTimes
                          .where((p) => p.isPrayer)
                          .map(
                            (p) => Expanded(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 8, horizontal: 2),
                                decoration: BoxDecoration(
                                  color: c.cardElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.line),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      p.name,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: AppFonts.tasees,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: c.gold,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        PrayerService.formatTime(p.time),
                                        style: TextStyle(
                                          fontFamily: AppFonts.body,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.text,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Quick-pick cities row + full picker button
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  children: [
                    Text(
                      'أو اختر مدينتك يدوياً:',
                      style: AppTextStyles.sectionHeading(c.text, size: 14),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _openCityPicker,
                      icon: Icon(Icons.search_rounded, size: 16, color: c.gold),
                      label: Text(
                        'كل المدن',
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.gold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: quickList.map((city) {
                  final active = !s.useGps && s.cityName == city.name;
                  return ChoiceChip(
                    label: Text(city.name),
                    selected: active,
                    selectedColor: TaaaBrand.royalBurgundy,
                    backgroundColor: c.card,
                    side: BorderSide(
                      color: active ? c.gold : c.line,
                    ),
                    labelStyle: TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? TaaaBrand.dustyRose : c.text,
                    ),
                    onSelected: (_) => _selectCity(city),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _featureRow(
    AppColors c,
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: TaaaBrand.royalBurgundy.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.gold.withValues(alpha: 0.45)),
            ),
            child: Icon(icon, color: c.gold, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.cardTitle(c.text, size: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 12.8,
                    height: 1.5,
                    color: c.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
