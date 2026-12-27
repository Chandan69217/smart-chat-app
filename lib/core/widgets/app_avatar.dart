import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../extensions/context_extensions.dart';
import '../network/upload_service.dart';
import '../utils/app_formatters.dart';

/// Circular avatar with optional presence dot, initials fallback,
/// and ring highlight styled for the Candy design system.
class AppAvatar extends ConsumerWidget {
  const AppAvatar({
    super.key,
    this.assetPath,
    this.initials,
    this.size = 48,
    this.status,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 0,
    this.showGlow = false,
    this.grayscale = false,
  });

  final String? assetPath;
  final String? initials;
  final double size;
  final PresenceStatus? status;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final bool showGlow;
  final bool grayscale;

  Color _statusColor(BuildContext context, PresenceStatus status) {
    final palette = context.palette;
    return switch (status) {
      PresenceStatus.online => palette.online,
      PresenceStatus.away => palette.away,
      PresenceStatus.busy => palette.busy,
      PresenceStatus.offline => palette.offline,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final dotSize = size >= 80
        ? 18.0
        : size >= 52
            ? 14.0
            : 12.0;

    Widget inner;
    if (assetPath != null && assetPath!.isNotEmpty) {
      final path = assetPath!;
      final uploader = ref.read(uploadServiceProvider);
      Widget image;
      if (uploader.isProtectedUploadUrl(path)) {
        image = FutureBuilder<File?>(
          future: uploader.downloadToCache(path),
          builder: (context, snap) {
            final cached = snap.data;
            if (cached == null) return _buildInitials(context);
            return Image.file(
              cached,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _buildInitials(context),
            );
          },
        );
      } else if (path.startsWith('http://') || path.startsWith('https://')) {
        image = Image.network(
          path,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildInitials(context),
        );
      } else if (path.startsWith('assets/')) {
        image = Image.asset(
          path,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildInitials(context),
        );
      } else if (!kIsWeb && File(path).existsSync()) {
        image = Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildInitials(context),
        );
      } else {
        image = _buildInitials(context);
      }
      if (grayscale) {
        image = ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: Opacity(opacity: 0.72, child: image),
        );
      }
      inner = ClipOval(child: image);
    } else {
      inner = _buildInitials(context);
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: borderWidth > 0
                  ? Border.all(
                      color: borderColor ?? palette.primary,
                      width: borderWidth,
                    )
                  : null,
              boxShadow: showGlow
                  ? [
                      BoxShadow(
                        color: palette.primaryShadow,
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.all(borderWidth > 0 ? 1.5 : 0),
              child: inner,
            ),
          ),
          if (status != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: _statusColor(context, status!),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.surfaceContainerLowest,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInitials(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? palette.secondary,
        gradient: backgroundColor == null ? palette.accentBlendGradient : null,
      ),
      alignment: Alignment.center,
      child: Text(
        initials ?? '?',
        style: context.textTheme.titleMedium?.copyWith(
          color: palette.onPrimary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}
