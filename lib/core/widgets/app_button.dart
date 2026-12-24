import 'package:flutter/material.dart';

import '../../app/theme/app_dimensions.dart';
import '../extensions/context_extensions.dart';

/// Pill-shaped primary action button with glossy gradient and tinted shadow
/// matching the Candy design system.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.trailingIcon,
    this.leadingIcon,
    this.isLoading = false,
    this.gradient,
    this.backgroundColor,
    this.foregroundColor,
    this.height = 56,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? trailingIcon;
  final IconData? leadingIcon;
  final bool isLoading;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double height;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fgColor = foregroundColor ?? palette.onPrimary;
    final effectiveGradient = gradient ??
        (backgroundColor == null ? palette.primaryGradient : null);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onPressed == null ? 0.5 : 1,
      child: Container(
        height: height,
        width: expanded ? double.infinity : null,
        padding: expanded
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 28),
        decoration: BoxDecoration(
          color: effectiveGradient == null
              ? (backgroundColor ?? palette.primary)
              : null,
          gradient: effectiveGradient,
          borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
          boxShadow: [
            BoxShadow(
              color: palette.primary.withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isLoading ? null : onPressed,
            borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(fgColor),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (leadingIcon != null) ...[
                          Icon(leadingIcon, color: fgColor, size: 20),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          label,
                          style: context.textTheme.titleMedium?.copyWith(
                            color: fgColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        if (trailingIcon != null) ...[
                          const SizedBox(width: 8),
                          Icon(trailingIcon, color: fgColor, size: 20),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
