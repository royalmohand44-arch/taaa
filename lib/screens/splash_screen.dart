import 'package:flutter/material.dart';
import '../app_state.dart';
import '../theme/app_theme.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';

/// Fast, clean static splash screen (Royal Burgundy, Dark Wine, Dusty Rose &
/// Rose Gold identity) with zero looping animations for instant launch.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 420), _goHome);
  }

  void _goHome() {
    if (_navigated || !mounted) return;
    _navigated = true;
    final done = AppServices.of(context).settings.onboardingDone;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) =>
            done ? const MainShell() : const OnboardingScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TaaaBrand.darkWine,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goHome,
        child: SizedBox.expand(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: AppGradients.burgundyNight,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const _SplashEmblem(),
                const SizedBox(height: 18),
                Text(
                  'طاعة',
                  style: AppTextStyles.splashBrand(TaaaBrand.dustyRose),
                ),
                const SizedBox(height: 6),
                Text(
                  'الصلاة • القرآن • الأذكار',
                  style: AppTextStyles.splashTagline(TaaaBrand.roseGoldLight),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashEmblem extends StatelessWidget {
  const _SplashEmblem();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: TaaaBrand.roseGold.withValues(alpha: 0.55),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: TaaaBrand.darkAbyss.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/app_icon.png',
        fit: BoxFit.cover,
      ),
    );
  }
}
