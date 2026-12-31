import 'dart:async';

import 'package:flutter/material.dart';
import 'package:quran_library/quran_library.dart';
import '../widgets/app_motion.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_state.dart';
import '../services/prayer_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adhan_overlay.dart';
import '../widgets/ambient_soft_backdrop.dart';
import '../widgets/app_spotlight_tour.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/mini_audio_bar.dart';
import 'adhkar_screen.dart';
import 'home_screen.dart';
import 'more_screen.dart';
import 'prayer_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// Increment this from anywhere (e.g. Settings) to replay the in-app spotlight tour.
  static final ValueNotifier<int> replayTourTrigger = ValueNotifier<int>(0);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const String _tourDoneKey = 'taaa_spotlight_tour_done_v1';

  int _index = 0;
  bool _checkedPendingAdhan = false;
  bool _showTour = false;
  final List<GlobalKey> _navKeys = List.generate(5, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MainShell.replayTourTrigger.addListener(_onReplayTourRequested);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final services = AppServices.of(context);
    services.notifications.scheduleIfStale(
      settings: services.settings,
      prayerService: services.prayer,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    MainShell.replayTourTrigger.removeListener(_onReplayTourRequested);
    super.dispose();
  }

  void _onReplayTourRequested() {
    if (!mounted) return;
    setState(() {
      _index = 0;
      _showTour = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedPendingAdhan) {
      _checkedPendingAdhan = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _openPendingAdhan();
        await _maybeShowSpotlightTour();
      });
    }
  }

  Future<void> _maybeShowSpotlightTour() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_tourDoneKey) == true) return;
      if (!mounted) return;
      // Delay briefly so bottom nav layout rects are fully laid out
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() {
        _index = 0;
        _showTour = true;
      });
    } catch (_) {}
  }

  Future<void> _completeTour() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_tourDoneKey, true);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _showTour = false;
      _index = 0;
    });
  }

  List<SpotlightStep> _buildTourSteps() => [
        SpotlightStep(
          targetKey: _navKeys[0],
          icon: Icons.home_rounded,
          title: 'الصفحة الرئيسية',
          description:
              'هنا تبدأ يومك وتتابع أهم ما تحتاجه من تطبيق طاعة.',
          onBeforeShow: () => _setTab(0),
        ),
        SpotlightStep(
          targetKey: _navKeys[1],
          icon: Icons.access_time_filled_rounded,
          title: 'الصلاة والأذان',
          description:
              'تابع مواقيت الصلاة واضبط تنبيهات الأذان وإعداداته.',
          onBeforeShow: () => _setTab(1),
        ),
        SpotlightStep(
          targetKey: _navKeys[2],
          icon: Icons.menu_book_rounded,
          title: 'المصحف الشريف',
          description:
              'اقرأ القرآن من المصحف، واحفظ موضع قراءتك والفاصل الذي وصلت إليه.',
          onBeforeShow: () => _setTab(2),
        ),
        SpotlightStep(
          targetKey: _navKeys[3],
          icon: Icons.spa_rounded,
          title: 'الأذكار',
          description:
              'تصفح الأذكار اليومية وسجّل ما تقرؤه منها.',
          onBeforeShow: () => _setTab(3),
        ),
        SpotlightStep(
          targetKey: _navKeys[4],
          icon: Icons.grid_view_rounded,
          title: 'باقي أدوات التطبيق',
          description:
              'من هنا تصل إلى بقية خدمات طاعة وإعدادات التطبيق.',
          onBeforeShow: () => _setTab(4),
        ),
      ];

  Future<void> _openPendingAdhan() async {
    try {
      const ch = MethodChannel('app.mr1.taaa/overlay');
      final data =
          await ch.invokeMapMethod<String, dynamic>('consumePendingAdhan');
      if (!mounted || data == null) return;
      final name = (data['prayerName'] as String?) ?? 'الصلاة';
      final idx = (data['prayerIndex'] as int?) ?? -1;
      final now = DateTime.now();
      Navigator.of(context).push(
        AppSmoothRoute(
          fullscreenDialog: true,
          page: AdhanOverlayScreen(
            prayerName: name,
            prayerIndex: idx,
            timeLabel: PrayerService.formatTime(now),
          ),
        ),
      );
    } catch (_) {}
  }

  static const _navItems = [
    NavItemData(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'الرئيسية',
    ),
    NavItemData(
      icon: Icons.access_time_outlined,
      activeIcon: Icons.access_time_filled_rounded,
      label: 'الصلاة',
    ),
    NavItemData(
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      label: 'المصحف',
    ),
    NavItemData(
      icon: Icons.spa_outlined,
      activeIcon: Icons.spa_rounded,
      label: 'الأذكار',
    ),
    NavItemData(
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      label: 'المزيد',
    ),
  ];

  void _setTab(int i) {
    if (i == _index) return;
    setState(() => _index = i);
  }

  // _tabFade is kept (unused for opacity now) so the controller wiring
  // in initState/dispose stays stable; the fade itself was removed in
  // Phase 22 for tap responsiveness.

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isTablet = width >= 720;
    final c = context.appColors;
    final topInset = systemTopInset(context);
    final bottomInset = systemBottomInset(context);

    final pages = [
      HomeScreen(onSwitchTab: _setTab),
      const PrayerScreen(),
      QuranLibraryScreen(
        parentContext: context,
        isDark: Theme.of(context).brightness == Brightness.dark,
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? null
            : const Color(0xFFFDF8E8),
        useDefaultAppBar: true,
        isShowTasmeeControl: false,
        onPageChanged: (_) => unawaited(
          AppServices.of(context).settings.recordPageRead(),
        ),
      ),
      const AdhkarScreen(),
      const MoreScreen(),
    ];

    // Zero-lag tab switching keeping scroll positions alive.
    // Phase 22: dropped the per-switch FadeTransition — fading the whole
    // IndexedStack forces an offscreen save-layer of the entire tab on
    // every switch, which made taps feel laggy. Instant switch instead;
    // visual feedback comes from the pill navigation itself.
    final animatedPages = IndexedStack(
      index: _index,
      children: pages,
    );

    if (isTablet) {
      return AmbientSoftBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Row(
            children: [
              SafeArea(
                right: false,
                child: NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _setTab,
                  backgroundColor: c.card,
                  indicatorColor: c.soft,
                  labelType: NavigationRailLabelType.all,
                  destinations: _navItems
                      .map(
                        (it) => NavigationRailDestination(
                          icon: Icon(it.icon),
                          selectedIcon: Icon(it.activeIcon, color: c.main),
                          label: Text(it.label),
                        ),
                      )
                      .toList(),
                ),
              ),
              VerticalDivider(width: 1, color: c.line),
              Expanded(
                child: Stack(
                  children: [
                    animatedPages,
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: bottomInset + 8),
                        child: const MiniAudioBar(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: AmbientSoftBackdrop(
        child: Stack(
          children: [
            // Main tab views (each reserves dynamic top & bottom clearance)
            animatedPages,

            // Soft status bar / camera cutout gradient scrim (never harsh black)
            if (topInset > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 14,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          c.bg.withValues(alpha: 0.45),
                          c.bg.withValues(alpha: 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Soft bottom fade scrim extending all the way under Android nav buttons
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: bottomInset + 110,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        c.bg.withValues(alpha: 0.88),
                        c.bg.withValues(alpha: 0.56),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Floating MiniAudioBar + FloatingPillNav safely above system nav buttons
            Align(
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _UpdateReadyBanner(updates: AppServices.of(context).updates),
                  const MiniAudioBar(),
                  FloatingPillNav(
                    currentIndex: _index,
                    onTap: _setTab,
                    items: _navItems,
                    itemKeys: _navKeys,
                  ),
                ],
              ),
            ),

            // Interactive in-app spotlight coach-mark tour
            if (_showTour)
              Positioned.fill(
                child: AppSpotlightTour(
                  steps: _buildTourSteps(),
                  onComplete: _completeTour,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Subtle, dismissible one-time banner shown when a Shorebird OTA patch has
/// finished downloading and awaits an app restart to take effect.
class _UpdateReadyBanner extends StatelessWidget {
  final UpdateService updates;
  const _UpdateReadyBanner({required this.updates});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        if (!updates.shouldShowRestartBanner) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Material(
            color: c.card,
            elevation: 6,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.gold.withValues(alpha: 0.55)),
              ),
              child: Row(
                children: [
                  Icon(Icons.system_update_rounded, color: c.gold, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'تحديث جاهز للتطبيق',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          'أعد فتح التطبيق لتفعيل أحدث التحسينات.',
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, color: c.muted, size: 19),
                    onPressed: updates.dismissRestartBanner,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
