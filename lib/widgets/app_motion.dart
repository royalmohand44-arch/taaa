import 'package:flutter/material.dart';

/// Smooth page transition used across the app instead of the stock
/// [MaterialPageRoute]: a short slide only (no fade).
///
/// Phase 22 perf note: a fade over a full page forces an offscreen
/// save-layer of the whole incoming screen every frame — that is what
/// made navigation + the Mushaf feel heavy. A pure [SlideTransition]
/// is a GPU transform of an already-rasterized surface, so it stays
/// smooth without the layer cost.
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
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.018),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
        );
}

/// Subtle press feedback: the child scales down slightly while pressed
/// and springs back on release. Uses [Listener] so it never consumes
/// taps meant for inner InkWells/buttons.
///
/// Perf guidance (Phase 22): wrap only small/lightweight elements
/// (rows, chips, tiles). Scaling a large photo card re-rasterizes the
/// whole image each frame — heavy cards rely on InkWell splash instead.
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

/// Gentle staggered entrance (10px rise) for list items.
///
/// Phase 22 perf note: NO opacity here anymore — per-item [Opacity]
/// forces a save-layer per card and was a visible source of scroll
/// jank on long lists. Transform-only is rasterization-cheap.
/// Only the first 10 items animate; the rest render statically.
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
        return Transform.translate(
          offset: Offset(0, (1 - clamped) * 8),
          child: child,
        );
      },
      child: child,
    );
    */
  }
}
