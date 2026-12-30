import 'package:flutter/material.dart';

/// Smooth page transition used across the app instead of the stock
/// [MaterialPageRoute]: a gentle fade with a small upward slide.
/// Lightweight (opacity/transform only, ~270ms) so it never weighs
/// down navigation the way heavy animations do.
class AppSmoothRoute<T> extends PageRouteBuilder<T> {
  AppSmoothRoute({
    required Widget page,
    super.settings,
    super.fullscreenDialog,
    super.maintainState,
  }) : super(
          transitionDuration: const Duration(milliseconds: 155),
          reverseTransitionDuration: const Duration(milliseconds: 130),
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: Tween<double>(begin: 0.72, end: 1.0).animate(curved),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.018),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}

/// Subtle press feedback: the child scales down slightly while pressed
/// and springs back on release. Uses [Listener] so it never consumes
/// taps meant for inner InkWells/buttons.
class AppPressScale extends StatefulWidget {
  final Widget child;
  final double scale;
  final Duration duration;

  const AppPressScale({
    super.key,
    required this.child,
    this.scale = 0.985,
    this.duration = const Duration(milliseconds: 85),
  });

  @override
  State<AppPressScale> createState() => _AppPressScaleState();
}

class _AppPressScaleState extends State<AppPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Gentle staggered entrance (fade + 10px rise) for list items.
/// Only the first 15 items animate; the rest render statically so
/// long lists stay fast.
class AppEntrance extends StatelessWidget {
  final Widget child;
  final int index;

  const AppEntrance({super.key, required this.child, required this.index});

  @override
  Widget build(BuildContext context) {
    // Keep scrolling lists static on entry; avoid repeated opacity/transform layers.
    return child;
    // The legacy staggered entrance below is intentionally disabled for
    // predictable frame pacing on lower-memory Android devices.
    /*
    if (index > 7) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      duration: Duration(milliseconds: 165 + index * 12),
      builder: (context, t, child) {
        final clamped = t.clamp(0.0, 1.0);
        return Opacity(
          opacity: clamped,
          child: Transform.translate(
            offset: Offset(0, (1 - clamped) * 10),
            child: child,
          ),
        );
      },
      child: child,
    );
    */
  }
}
