import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class SpotlightStep {
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onBeforeShow;
  final double padding;
  final double borderRadius;

  const SpotlightStep({
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
    this.onBeforeShow,
    this.padding = 6,
    this.borderRadius = 22,
  });
}

/// Zero-lag interactive coach-mark spotlight tour that cuts a crisp rounded hole
/// over real app icons and buttons, pointing to each with an arrow and Arabic card.
class AppSpotlightTour extends StatefulWidget {
  final List<SpotlightStep> steps;
  final VoidCallback onComplete;

  const AppSpotlightTour({
    super.key,
    required this.steps,
    required this.onComplete,
  });

  @override
  State<AppSpotlightTour> createState() => _AppSpotlightTourState();
}

class _AppSpotlightTourState extends State<AppSpotlightTour> {
  int _index = 0;
  Rect? _targetRect;

  @override
  void initState() {
    super.initState();
    _activateStep(0);
  }

  void _activateStep(int idx) {
    if (idx < 0 || idx >= widget.steps.length) return;
    _index = idx;
    widget.steps[idx].onBeforeShow?.call();
    _targetRect = null;
    if (mounted) setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTarget());
  }

  void _measureTarget() {
    if (!mounted) return;
    final key = widget.steps[_index].targetKey;
    final ctx = key.currentContext;
    if (ctx == null) {
      // Retry once next frame in case tab layout is still settling
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final retryCtx = key.currentContext;
        if (retryCtx == null) return;
        _updateRectFromContext(retryCtx);
      });
      return;
    }
    _updateRectFromContext(ctx);
  }

  void _updateRectFromContext(BuildContext ctx) {
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    final topLeft = box.localToGlobal(Offset.zero);
    final pad = widget.steps[_index].padding;
    final rect = Rect.fromLTWH(
      topLeft.dx - pad,
      topLeft.dy - pad,
      box.size.width + pad * 2,
      box.size.height + pad * 2,
    );
    if (mounted) {
      setState(() => _targetRect = rect);
    }
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_index + 1 < widget.steps.length) {
      _activateStep(_index + 1);
    } else {
      widget.onComplete();
    }
  }

  void _prev() {
    HapticFeedback.selectionClick();
    if (_index > 0) {
      _activateStep(_index - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final size = MediaQuery.sizeOf(context);
    final mqPadding = MediaQuery.viewPaddingOf(context);
    final rect = _targetRect;
    final isLast = _index == widget.steps.length - 1;

    final placeCardAbove =
        rect != null ? rect.center.dy > size.height * 0.56 : false;

    const cardMarginH = 18.0;
    const arrowHeight = 10.0;
    const gap = 12.0;

    double? cardTop;
    double? cardBottom;
    double arrowX = size.width / 2;

    if (rect != null) {
      arrowX = rect.center.dx.clamp(38.0, size.width - 38.0);
      if (placeCardAbove) {
        cardBottom =
            (size.height - rect.top + gap + arrowHeight).clamp(
              mqPadding.bottom + 16,
              size.height - 200,
            );
      } else {
        cardTop = (rect.bottom + gap + arrowHeight).clamp(
          mqPadding.top + 16,
          size.height - 220,
        );
      }
    } else {
      cardTop = size.height * 0.34;
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Tapping backdrop advances cleanly to next step
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _next,
            child: CustomPaint(
              size: size,
              painter: _SpotlightHolePainter(
                hole: rect,
                radius: step.borderRadius,
                scrimColor: const Color(0xCC140509),
                ringColor: TaaaBrand.roseGoldLight,
              ),
            ),
          ),

          // Directional arrow pointing directly at the highlighted icon
          if (rect != null)
            Positioned(
              left: (arrowX - 10).clamp(cardMarginH + 14, size.width - cardMarginH - 34),
              top: placeCardAbove ? null : (rect.bottom + gap),
              bottom: placeCardAbove ? (size.height - rect.top + gap) : null,
              child: IgnorePointer(
                child: CustomPaint(
                  size: const Size(20, arrowHeight),
                  painter: _SpotlightArrowPainter(
                    color: TaaaBrand.darkCardElevated,
                    borderColor: TaaaBrand.roseGold.withValues(alpha: 0.72),
                    pointDown: placeCardAbove,
                  ),
                ),
              ),
            ),

          // Sleek Arabic tooltip card
          Positioned(
            left: cardMarginH,
            right: cardMarginH,
            top: cardTop,
            bottom: cardBottom,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
              decoration: BoxDecoration(
                color: TaaaBrand.darkCardElevated,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: TaaaBrand.roseGold.withValues(alpha: 0.72),
                  width: 1.25,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: TaaaBrand.royalBurgundy,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: TaaaBrand.roseGoldLight.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Icon(
                          step.icon,
                          color: TaaaBrand.roseGoldLight,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.title,
                              style: const TextStyle(
                                fontFamily: AppFonts.body,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'خطوة ${_index + 1} من ${widget.steps.length}',
                              style: TextStyle(
                                fontFamily: AppFonts.body,
                                fontSize: 11.2,
                                fontWeight: FontWeight.w600,
                                color: TaaaBrand.roseGoldLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFD9C7C2),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          minimumSize: const Size(0, 30),
                        ),
                        onPressed: widget.onComplete,
                        child: const Text(
                          'تخطّي',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    step.description,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 13.2,
                      height: 1.55,
                      color: Color(0xFFF3EAE7),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Progress dots
                      Row(
                        children: List.generate(widget.steps.length, (i) {
                          final active = i == _index;
                          return Container(
                            margin: const EdgeInsetsDirectional.only(end: 5),
                            width: active ? 18 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: active
                                  ? TaaaBrand.roseGoldLight
                                  : Colors.white.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                      const Spacer(),
                      if (_index > 0) ...[
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: _prev,
                          child: const Text(
                            'السابق',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: TaaaBrand.roseGoldLight,
                          foregroundColor: TaaaBrand.darkWine,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: _next,
                        child: Text(
                          isLast ? 'ابدأ الاستخدام' : 'التالي',
                          style: const TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightHolePainter extends CustomPainter {
  final Rect? hole;
  final double radius;
  final Color scrimColor;
  final Color ringColor;

  _SpotlightHolePainter({
    required this.hole,
    required this.radius,
    required this.scrimColor,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()..addRect(Offset.zero & size);
    final holeRect = hole;
    if (holeRect == null) {
      canvas.drawPath(fullPath, Paint()..color = scrimColor);
      return;
    }

    final clampedRadius = math.min(
      radius,
      math.min(holeRect.width, holeRect.height) / 2,
    );
    final rrect = RRect.fromRectAndRadius(
      holeRect,
      Radius.circular(clampedRadius),
    );
    final holePath = Path()..addRRect(rrect);
    final combined = Path.combine(PathOperation.difference, fullPath, holePath);

    canvas.drawPath(combined, Paint()..color = scrimColor);

    // Outer soft halo ring
    canvas.drawRRect(
      rrect.inflate(4),
      Paint()
        ..color = ringColor.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    // Crisp inner rose-gold focus ring
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightHolePainter oldDelegate) =>
      oldDelegate.hole != hole ||
      oldDelegate.radius != radius ||
      oldDelegate.scrimColor != scrimColor ||
      oldDelegate.ringColor != ringColor;
}

class _SpotlightArrowPainter extends CustomPainter {
  final Color color;
  final Color borderColor;
  final bool pointDown;

  _SpotlightArrowPainter({
    required this.color,
    required this.borderColor,
    required this.pointDown,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointDown) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close();
    } else {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);

    final edge = Path();
    if (pointDown) {
      edge
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0);
    } else {
      edge
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height);
    }
    canvas.drawPath(
      edge,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightArrowPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.pointDown != pointDown;
}
