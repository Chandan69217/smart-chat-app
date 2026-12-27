import 'package:flutter/material.dart';

import '../../app/theme/app_dimensions.dart';
import '../extensions/context_extensions.dart';

/// Rounded input field matching Stitch auth & profile forms.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.label,
    this.hintText,
    this.maxLines = 1,
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.pill = true,
    this.fillColor,
    this.onChanged,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String? label;
  final String? hintText;
  final int maxLines;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool pill;
  final Color? fillColor;
  final ValueChanged<String>? onChanged;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = pill && maxLines == 1
        ? AppDimensions.radiusFull
        : AppDimensions.radiusLg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              label!,
              style: context.textTheme.labelMedium?.copyWith(
                color: palette.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: fillColor ?? palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            onChanged: onChanged,
            readOnly: readOnly,
            style: context.textTheme.bodyMedium?.copyWith(
              color: palette.onSurface,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.transparent,
              hintText: hintText,
              hintStyle: context.textTheme.bodyMedium?.copyWith(
                color: palette.onSurfaceVariant.withValues(alpha: 0.5),
              ),
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 20,
                vertical: maxLines > 1 ? 16 : 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(radius),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(radius),
                borderSide: BorderSide(
                  color: palette.primary.withValues(alpha: 0.45),
                  width: 1.8,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
