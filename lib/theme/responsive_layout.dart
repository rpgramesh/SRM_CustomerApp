import 'package:flutter/material.dart';

/// Responsive website layout helpers.
/// Mobile (<900) keeps the exact current app layout. Desktop website
/// (>=1024) gets a wider, top-navigation layout with the same brand.
class ResponsiveLayout {
  static const double tabletBreakpoint = 700;
  static const double desktopBreakpoint = 1024;
  static const double maxContentWidth = 1280;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopBreakpoint;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= tabletBreakpoint && width < desktopBreakpoint;
  }

  static int menuColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 1280) return 4;
    if (width >= desktopBreakpoint) return 3;
    if (width >= tabletBreakpoint) return 3;
    return 2;
  }

  static double pagePadding(BuildContext context) =>
      isDesktop(context) ? 32 : 16;
}

/// Centers page content at a website max width on desktop,
/// full width on mobile/tablet.
class DesktopContent extends StatelessWidget {
  final Widget child;
  const DesktopContent({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!ResponsiveLayout.isDesktop(context)) return child;
    // Align + full height so scrollable children keep the whole
    // body height instead of shrink-wrapping inside a Center.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(maxWidth: ResponsiveLayout.maxContentWidth),
        child: SizedBox(height: double.infinity, child: child),
      ),
    );
  }
}
