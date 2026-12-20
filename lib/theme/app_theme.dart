import 'dart:ui';
import 'package:flutter/material.dart';

/// Fast, lag-free Frosted Glassmorphism design system for Icaller nox.
/// Uses zero-cost RadialGradients for ambient background glows and reserves
/// real BackdropFilter blur strictly for floating chrome (nav bar / modals).
class AppTheme {
  AppTheme._();

  static const Color bgDark = Color(0xFF0E141B);
  static const Color bgMid = Color(0xFF1A2530);
  static const Color bgWarm = Color(0xFF282422);

  static const Color glassFill = Color(0x1CFFFFFF);
  static const Color glassFillStrong = Color(0x2BFFFFFF);
  static const Color glassBorder = Color(0x33FFFFFF);
  static const Color glassBorderStrong = Color(0x52FFFFFF);

  static const Color voiceGreen = Color(0xFF34C759);
  static const Color videoBlue = Color(0xFF38BDF8);
  static const Color danger = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color accentPrimary = Color(0xFF38BDF8);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xCCFFFFFF);
  static const Color textMuted = Color(0x88FFFFFF);

  static const double radiusSm = 12;
  static const double radiusMd = 18;
  static const double radiusLg = 26;

  static const LinearGradient incomingCallGradient = LinearGradient(
    colors: [
      Color(0xFFA8E0F7),
      Color(0xFFCBB9F6),
      Color(0xFFD987E8),
    ],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static ThemeData get glassTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: const ColorScheme.dark(
        primary: Colors.white,
        secondary: accentPrimary,
        surface: Color(0xFF1B2430),
        error: danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      dividerColor: Colors.white12,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: Colors.white, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF1E293B),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
      ),
    );
  }
}

/// Zero-lag atmospheric backdrop using pure RadialGradients (no BackdropFilter).
class GlassBackground extends StatelessWidget {
  final Widget child;
  final bool loginStyle;

  const GlassBackground({
    super.key,
    required this.child,
    this.loginStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: loginStyle
                  ? const LinearGradient(
                      colors: [
                        Color(0xFF475C68),
                        Color(0xFF6B818E),
                        Color(0xFF8C9FA9),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : const LinearGradient(
                      colors: [
                        Color(0xFF10161D),
                        Color(0xFF1D242C),
                        Color(0xFF2B241E),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
            ),
          ),
          // Lightweight radial ambient glows (0ms GPU overhead)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.85, -0.75),
                radius: 0.9,
                colors: [
                  loginStyle
                      ? const Color(0x30FFFFFF)
                      : const Color(0x2838BDF8),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.9, -0.2),
                radius: 0.85,
                colors: [
                  loginStyle
                      ? const Color(0x22CBD5E1)
                      : const Color(0x24818CF8),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.3, 0.9),
                radius: 0.95,
                colors: [
                  loginStyle
                      ? const Color(0x26E2E8F0)
                      : const Color(0x28D97706),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Fast frosted glass container.
/// `useBlur` defaults to false so scrolling list items stay silky smooth 60-120Hz.
/// Set `useBlur: true` only for floating bars / login card / modal sheets.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final bool useBlur;
  final Color? fillColor;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.radius = AppTheme.radiusMd,
    this.padding,
    this.margin,
    this.blur = 14,
    this.useBlur = false,
    this.fillColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? AppTheme.glassBorder,
          width: 1,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (fillColor ?? Colors.white).withValues(alpha: useBlur ? 0.16 : 0.13),
            (fillColor ?? Colors.white).withValues(alpha: useBlur ? 0.06 : 0.05),
          ],
        ),
      ),
      child: child,
    );

    if (!useBlur) {
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: content,
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: content,
        ),
      ),
    );
  }
}

/// Frosted circular initial avatar.
class InitialAvatar extends StatelessWidget {
  final String label;
  final double size;

  const InitialAvatar({
    super.key,
    required this.label,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.28),
            Colors.white.withValues(alpha: 0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.34),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
