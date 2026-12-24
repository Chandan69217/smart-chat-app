import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/chat_message.dart';
import '../services/live_location_service.dart';

/// WhatsApp-style Location sharing sheet with REAL GPS fetch:
/// - **Share live location** (15 min / 1 hour / 8 hours) with live GPS updates
/// - **Send your current location** (actual latitude/longitude)
/// - Optional comment/caption field
Future<ChatMessage?> showLocationShareSheet(
  BuildContext context,
  WidgetRef ref, {
  required String threadId,
}) {
  return showModalBottomSheet<ChatMessage>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _LocationShareContent(threadId: threadId),
  );
}

class _LocationShareContent extends ConsumerStatefulWidget {
  const _LocationShareContent({required this.threadId});

  final String threadId;

  @override
  ConsumerState<_LocationShareContent> createState() =>
      _LocationShareContentState();
}

class _LocationShareContentState extends ConsumerState<_LocationShareContent> {
  final TextEditingController _captionController = TextEditingController();
  Position? _position;
  String? _error;
  bool _loading = true;
  bool _choosingLive = false;
  Duration _liveDuration = const Duration(minutes: 15);

  @override
  void initState() {
    super.initState();
    _fetchLocation();
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _fetchLocation() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final granted = await PermissionService.requestLocation(context);
      if (!granted) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Location permission denied.';
          });
        }
        return;
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Please turn on GPS / Location Services on your device.';
          });
        }
        return;
      }

      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        final last = await Geolocator.getLastKnownPosition();
        if (last == null) rethrow;
        pos = last;
      }

      if (!mounted) return;
      setState(() {
        _position = pos;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not get GPS fix. Try moving near a window or retry.';
      });
    }
  }

  void _sendCurrent() {
    final pos = _position;
    if (pos == null) return;
    final caption = _captionController.text.trim();
    final coords =
        '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
    Navigator.pop(
      context,
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: caption,
        timeLabel: formatTimeOfDay(DateTime.now()),
        isOutgoing: true,
        type: MessageType.location,
        locationInfo: SharedLocationInfo(
          placeName: 'Current Location',
          address: 'Accuracy ±${pos.accuracy.toStringAsFixed(0)} m',
          coordinates: coords,
        ),
        deliveryStatus: MessageDeliveryStatus.sent,
      ),
    );
  }

  void _sendLive() {
    final pos = _position;
    if (pos == null) return;
    final caption = _captionController.text.trim();
    final msgId = DateTime.now().microsecondsSinceEpoch.toString();
    final expiresLabel =
        formatTimeOfDay(DateTime.now().add(_liveDuration));
    final coords =
        'LIVE · ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';

    ref.read(liveLocationServiceProvider).start(
          threadId: widget.threadId,
          messageId: msgId,
          duration: _liveDuration,
          label: 'Live Location',
        );

    Navigator.pop(
      context,
      ChatMessage(
        id: msgId,
        text: caption,
        timeLabel: formatTimeOfDay(DateTime.now()),
        isOutgoing: true,
        type: MessageType.location,
        locationInfo: SharedLocationInfo(
          placeName: 'Live Location',
          address: 'Live until $expiresLabel',
          coordinates: coords,
        ),
        deliveryStatus: MessageDeliveryStatus.sent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.location_on_rounded, color: palette.online),
              const SizedBox(width: 8),
              Text(
                _choosingLive ? 'Share Live Location' : 'Share Location',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Status / GPS preview card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: palette.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: _loading
                ? Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('Getting your GPS location...'),
                    ],
                  )
                : _error != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _error!,
                            style: TextStyle(
                              color: palette.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: _fetchLocation,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Retry'),
                              ),
                              TextButton.icon(
                                onPressed: Geolocator.openLocationSettings,
                                icon: const Icon(Icons.settings_rounded, size: 18),
                                label: const Text('Location Settings'),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: palette.online.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.my_location_rounded,
                              color: palette.online,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)}',
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Accurate to ±${_position!.accuracy.toStringAsFixed(0)} m',
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: palette.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Refresh GPS',
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: _fetchLocation,
                          ),
                        ],
                      ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _captionController,
            decoration: InputDecoration(
              hintText: 'Add a comment / caption (optional)...',
              prefixIcon: const Icon(Icons.edit_note_rounded),
              filled: true,
              fillColor: palette.surfaceContainerLow,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!_choosingLive) ...[
            ListTile(
              enabled: _position != null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: CircleAvatar(
                backgroundColor: palette.online.withValues(alpha: 0.18),
                child: Icon(Icons.share_location_rounded, color: palette.online),
              ),
              title: const Text(
                'Share live location',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text('Update your position in real time'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _position == null
                  ? null
                  : () => setState(() => _choosingLive = true),
            ),
            const SizedBox(height: 4),
            ListTile(
              enabled: _position != null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: CircleAvatar(
                backgroundColor: palette.primaryFixed,
                child: Icon(Icons.my_location_rounded, color: palette.primary),
              ),
              title: const Text(
                'Send your current location',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                _position == null
                    ? 'Waiting for GPS...'
                    : 'Accurate to ±${_position!.accuracy.toStringAsFixed(0)} m',
              ),
              onTap: _position == null ? null : _sendCurrent,
            ),
          ] else ...[
            Text(
              'Duration',
              style: context.textTheme.labelMedium?.copyWith(
                color: palette.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in const [
                  (Duration(minutes: 15), '15 minutes'),
                  (Duration(hours: 1), '1 hour'),
                  (Duration(hours: 8), '8 hours'),
                ])
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _liveDuration == item.$1,
                    selectedColor: palette.primaryFixed,
                    onSelected: (_) =>
                        setState(() => _liveDuration = item.$1),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _choosingLive = false),
                    child: const Text('Back'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _position == null ? null : _sendLive,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Share Live'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
