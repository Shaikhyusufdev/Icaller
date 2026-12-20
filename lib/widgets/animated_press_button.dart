import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Tactile glass button with crisp spring press scale & haptics.
class AnimatedPressButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final double height;
  final double? width;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final bool isLoading;
  final bool frosted;

  const AnimatedPressButton({
    super.key,
    required this.onTap,
    required this.child,
    this.height = 50,
    this.width,
    this.radius = AppTheme.radiusMd,
    this.color,
    this.borderColor,
    this.isLoading = false,
    this.frosted = false,
  });

  @override
  State<AnimatedPressButton> createState() => _AnimatedPressButtonState();
}

class _AnimatedPressButtonState extends State<AnimatedPressButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || widget.isLoading) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null || widget.isLoading;

    Widget inner = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: widget.color ?? Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: widget.borderColor ?? Colors.white.withValues(alpha: 0.28),
          width: 1.1,
        ),
      ),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: widget.isLoading
            ? const SizedBox(
                key: ValueKey('loader'),
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : KeyedSubtree(
                key: const ValueKey('content'),
                child: widget.child,
              ),
      ),
    );

    if (widget.frosted) {
      inner = ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: inner,
        ),
      );
    }

    return GestureDetector(
      onTapDown: (_) {
        if (!disabled) {
          HapticFeedback.lightImpact();
          _setPressed(true);
        }
      },
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: disabled ? null : widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: disabled ? 0.55 : 1.0,
          duration: const Duration(milliseconds: 160),
          child: inner,
        ),
      ),
    );
  }
}

/// Compact frosted circular/squircle quick-action icon button.
class QuickActionIconButton extends StatefulWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final Color? borderColor;
  final double size;
  final double radius;
  final VoidCallback onTap;

  const QuickActionIconButton({
    super.key,
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
    this.borderColor,
    this.size = 38,
    this.radius = 19,
  });

  @override
  State<QuickActionIconButton> createState() => _QuickActionIconButtonState();
}

class _QuickActionIconButtonState extends State<QuickActionIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(
              color: widget.borderColor ?? Colors.white.withValues(alpha: 0.24),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            widget.icon,
            color: widget.iconColor,
            size: widget.size * 0.5,
          ),
        ),
      ),
    );
  }
}
