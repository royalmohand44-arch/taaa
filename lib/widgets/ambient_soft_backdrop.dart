import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Unified, GPU-cached diagonal screen backdrop derived strictly from the
/// official **Royal Burgundy & Rose Gold** palette:
/// - **Dark Mode:** Dark Wine `#2E0D16` → `#4B1422` → Royal Burgundy `#6E1B2E`.
/// - **Light Mode:** Soft Dusty Rose `#F5ECEA` → `#EADCD9` → `#DEC8C3`.
///
/// Wrapped in a [RepaintBoundary] so scrolling and interactions never cause
/// expensive backdrop repaints.
class AmbientSoftBackdrop extends StatelessWidget {
  final Widget child;

  const AmbientSoftBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.scaffold(c),
        ),
        child: child,
      ),
    );
  }
}
