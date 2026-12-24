import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_formatters.dart';

/// Extracts `latitude, longitude` from a location coordinate string
/// (handles `"LIVE · 28.61390, 77.20900"` and `"28.61390, 77.20900"`).
({double lat, double lng})? parseCoordinates(String raw) {
  final cleaned = raw.replaceFirst('LIVE · ', '').trim();
  final match = RegExp(r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)')
      .firstMatch(cleaned);
  if (match == null) return null;
  final lat = double.tryParse(match.group(1)!);
  final lng = double.tryParse(match.group(2)!);
  if (lat == null || lng == null) return null;
  return (lat: lat, lng: lng);
}

/// Opens a shared pin or live location coordinate directly in Google Maps.
Future<void> openInGoogleMaps(
  BuildContext context, {
  required String coordinates,
  String? label,
  bool isLive = false,
}) async {
  final parsed = parseCoordinates(coordinates);
  if (parsed == null) {
    showAppSnackBar(context, 'No valid GPS coordinates to open', isError: true);
    return;
  }

  final lat = parsed.lat.toStringAsFixed(6);
  final lng = parsed.lng.toStringAsFixed(6);
  final mapsWeb = Uri.parse(
    isLive
        ? 'https://www.google.com/maps/search/?api=1&query=$lat,$lng'
        : 'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
  );
  final queryLabel = Uri.encodeComponent(label ?? (isLive ? 'Live Location' : 'Location'));
  final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng($queryLabel)');

  try {
    final launchedWeb = await launchUrl(
      mapsWeb,
      mode: LaunchMode.externalApplication,
    );
    if (launchedWeb) return;

    final launchedGeo = await launchUrl(
      geoUri,
      mode: LaunchMode.externalApplication,
    );
    if (launchedGeo) return;
  } catch (_) {}

  await Clipboard.setData(ClipboardData(text: mapsWeb.toString()));
  if (context.mounted) {
    showAppSnackBar(
      context,
      'Could not open Maps app. Google Maps link copied!',
    );
  }
}
