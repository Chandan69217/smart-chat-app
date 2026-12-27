import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../extensions/context_extensions.dart';
import '../network/upload_service.dart';

/// Displays an image from any source: authenticated `/api/uploads/:id` URLs
/// (cached locally), public network URLs, bundled assets, or local file paths.
class SmartImage extends ConsumerWidget {
  const SmartImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.image_outlined,
  });

  final String? path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final fallback = Container(
      width: width,
      height: height,
      color: palette.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        size: 32,
        color: palette.onSurfaceVariant,
      ),
    );

    final src = path?.trim() ?? '';
    if (src.isEmpty) return fallback;

    final uploader = ref.read(uploadServiceProvider);
    if (uploader.isProtectedUploadUrl(src)) {
      return FutureBuilder<File?>(
        future: uploader.downloadToCache(src),
        builder: (context, snap) {
          final cached = snap.data;
          if (cached == null) return fallback;
          return Image.file(
            cached,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, _, _) => fallback,
          );
        },
      );
    }

    if (src.startsWith('http://') || src.startsWith('https://')) {
      return Image.network(
        src,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (src.startsWith('assets/')) {
      return Image.asset(
        src,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (!kIsWeb && File(src).existsSync()) {
      return Image.file(
        File(src),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return fallback;
  }
}

/// Formats bytes into a readable label (`240 KB`, `2.4 MB`).
String formatFileSize(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Opens a full-screen zoomable lightbox viewer for any shared photo.
void showFullScreenImageViewer(
  BuildContext context, {
  required String path,
  String? caption,
  String? subtitle,
}) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.94),
    builder: (ctx) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: subtitle != null
            ? Text(
                subtitle,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              )
            : null,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(ctx),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: Center(
                child: SmartImage(
                  path: path,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          if (caption != null && caption.trim().isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
