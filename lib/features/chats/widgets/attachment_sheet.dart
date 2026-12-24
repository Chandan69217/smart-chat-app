import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/smart_image.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../models/chat_message.dart';
import '../screens/media_preview_screen.dart';
import 'location_share_sheet.dart';
import 'poll_event_sheets.dart';

/// 8-option WhatsApp-style attachment sheet:
/// Gallery · Camera (Photo/Video) · Video · Document · Location (Current/Live) ·
/// Contact · Poll · Event
///
/// Always closes the bottom sheet BEFORE launching native OS pickers so
/// results are never dropped when Android resumes from external activities.
Future<void> showAttachmentSheet(
  BuildContext context,
  WidgetRef ref, {
  required String threadId,
  required ValueChanged<ChatMessage> onRichMessage,
  required ValueChanged<List<ChatMessage>> onRichMessages,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) {
      final palette = sheetCtx.palette;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Share Content',
                style: Theme.of(sheetCtx).textTheme.headlineMedium?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 18),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 8,
                childAspectRatio: 0.9,
                children: [
                  _AttachmentOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    color: palette.primary,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickGalleryPhoto(context, onRichMessages);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    color: const Color(0xFFE040A0),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _showCameraChooser(context, onRichMessage);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.videocam_rounded,
                    label: 'Video',
                    color: const Color(0xFF7C52AA),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickMultipleVideos(context, onRichMessages);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.description_rounded,
                    label: 'Document',
                    color: const Color(0xFF0096CC),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickDocument(context, onRichMessages);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.location_on_rounded,
                    label: 'Location',
                    color: const Color(0xFF22C55E),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      if (!context.mounted) return;
                      final locMsg = await showLocationShareSheet(
                        context,
                        ref,
                        threadId: threadId,
                      );
                      if (locMsg != null) onRichMessage(locMsg);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.person_rounded,
                    label: 'Contact',
                    color: const Color(0xFFF59E0B),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      if (!context.mounted) return;
                      final contactMsg =
                          await _showShareContactSheet(context, ref);
                      if (contactMsg != null) onRichMessage(contactMsg);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.poll_rounded,
                    label: 'Poll',
                    color: const Color(0xFF14B8A6),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      final pollMsg = await showCreatePollSheet(context);
                      if (pollMsg != null) onRichMessage(pollMsg);
                    },
                  ),
                  _AttachmentOption(
                    icon: Icons.event_rounded,
                    label: 'Event',
                    color: const Color(0xFFEF4444),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      final eventMsg = await showCreateEventSheet(context);
                      if (eventMsg != null) onRichMessage(eventMsg);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _pickGalleryPhoto(
  BuildContext context,
  ValueChanged<List<ChatMessage>> onRichMessages,
) async {
  try {
    final picked = await ImagePicker().pickMultiImage(
      imageQuality: 88,
    );
    if (picked.isEmpty || !context.mounted) return;
    final messages = await MediaPreviewScreen.openMultiple(
      context,
      mediaPaths: picked.map((x) => x.path).toList(),
    );
    if (messages == null || messages.isEmpty) return;
    onRichMessages(messages);
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Could not pick photos: $e',
        isError: true,
      );
    }
  }
}

Future<void> _pickMultipleVideos(
  BuildContext context,
  ValueChanged<List<ChatMessage>> onRichMessages,
) async {
  try {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: true,
      withData: false,
    );
    if (res == null || res.files.isEmpty || !context.mounted) return;
    final paths = <String>[];
    final labels = <String>[];
    for (final file in res.files) {
      if (file.path == null || file.path!.isEmpty) continue;
      paths.add(file.path!);
      var size = file.size;
      if (size <= 0 && !kIsWeb) {
        try {
          size = await File(file.path!).length();
        } catch (_) {}
      }
      labels.add(size > 0 ? formatFileSize(size) : 'VIDEO');
    }
    if (paths.isEmpty || !context.mounted) return;
    final messages = await MediaPreviewScreen.openMultipleVideos(
      context,
      videoPaths: paths,
      labels: labels,
    );
    if (messages == null || messages.isEmpty) return;
    onRichMessages(messages);
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Could not pick videos: $e',
        isError: true,
      );
    }
  }
}

Future<void> _showCameraChooser(
  BuildContext context,
  ValueChanged<ChatMessage> onRichMessage,
) {
  final palette = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CircleAvatar(
                backgroundColor: palette.primaryFixed,
                child: Icon(Icons.camera_alt_rounded, color: palette.primary),
              ),
              title: const Text(
                'Take Photo',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Capture a photo and add a caption'),
              onTap: () {
                Navigator.pop(ctx);
                _captureCameraPhoto(context, onRichMessage);
              },
            ),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: palette.secondaryContainer,
                child: Icon(Icons.videocam_rounded, color: palette.secondary),
              ),
              title: const Text(
                'Record Video',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Record a video clip and add a caption'),
              onTap: () {
                Navigator.pop(ctx);
                _pickVideo(context, ImageSource.camera, onRichMessage);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _captureCameraPhoto(
  BuildContext context,
  ValueChanged<ChatMessage> onRichMessage,
) async {
  try {
    final ok = await PermissionService.requestCamera(context);
    if (!ok || !context.mounted) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 88,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (picked == null || !context.mounted) return;
    final msg = await MediaPreviewScreen.open(
      context,
      type: MessageType.image,
      mediaPath: picked.path,
    );
    if (msg != null) onRichMessage(msg);
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Camera could not open: $e',
        isError: true,
      );
    }
  }
}

Future<void> _pickVideo(
  BuildContext context,
  ImageSource source,
  ValueChanged<ChatMessage> onRichMessage,
) async {
  try {
    if (source == ImageSource.camera) {
      final ok = await PermissionService.requestCameraVideo(context);
      if (!ok || !context.mounted) return;
    }
    final picked = await ImagePicker().pickVideo(
      source: source,
      maxDuration: const Duration(minutes: 5),
    );
    if (picked == null || !context.mounted) return;
    var sizeText = 'VIDEO';
    if (!kIsWeb) {
      try {
        final len = await File(picked.path).length();
        if (len > 0) sizeText = formatFileSize(len);
      } catch (_) {}
    }
    if (!context.mounted) return;
    final msg = await MediaPreviewScreen.open(
      context,
      type: MessageType.video,
      mediaPath: picked.path,
      videoDurationLabel: sizeText,
    );
    if (msg != null) onRichMessage(msg);
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Video picker failed: $e',
        isError: true,
      );
    }
  }
}

Future<void> _pickDocument(
  BuildContext context,
  ValueChanged<List<ChatMessage>> onRichMessages,
) async {
  try {
    // Allow picking multiple files of any type across all Android file managers.
    final res = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: true,
      withData: false,
    );
    if (res == null || res.files.isEmpty || !context.mounted) return;
    final docs = <SharedDocumentInfo>[];
    for (final file in res.files) {
      final ext = (file.extension?.trim().isNotEmpty ?? false)
          ? file.extension!.toUpperCase()
          : (file.name.contains('.')
              ? file.name.split('.').last.toUpperCase()
              : 'FILE');
      var sizeBytes = file.size;
      if (sizeBytes <= 0 && !kIsWeb && file.path != null) {
        try {
          sizeBytes = await File(file.path!).length();
        } catch (_) {}
      }
      docs.add(
        SharedDocumentInfo(
          fileName: file.name,
          sizeLabel: formatFileSize(sizeBytes),
          extension: ext,
          filePath: file.path,
        ),
      );
    }
    if (docs.isEmpty || !context.mounted) return;
    final messages = await MediaPreviewScreen.openMultipleDocuments(
      context,
      documents: docs,
    );
    if (messages == null || messages.isEmpty) return;
    onRichMessages(messages);
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Could not open document picker: $e',
        isError: true,
      );
    }
  }
}

Future<ChatMessage?> _showShareContactSheet(
  BuildContext context,
  WidgetRef ref,
) {
  final contacts = ref.read(contactsProvider);
  final palette = context.palette;

  if (contacts.isEmpty) {
    showAppSnackBar(
      context,
      'No contacts available yet. Sync or add a contact first.',
      isError: true,
    );
    return Future.value(null);
  }

  var query = '';
  return showModalBottomSheet<ChatMessage>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final filtered = contacts.where((c) {
          final q = query.trim().toLowerCase();
          return q.isEmpty ||
              c.name.toLowerCase().contains(q) ||
              c.phone.toLowerCase().contains(q);
        }).toList();

        return DraggableScrollableSheet(
          initialChildSize: 0.62,
          maxChildSize: 0.88,
          minChildSize: 0.4,
          expand: false,
          builder: (_, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Share Contact',
                style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                      color: palette.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setSheetState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'Search contact name or number...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: palette.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: filtered.length,
                  itemBuilder: (_, index) {
                    final c = filtered[index];
                    return ListTile(
                      leading: AppAvatar(
                        assetPath: c.avatarPath,
                        initials: c.name.isNotEmpty ? c.name[0] : 'C',
                        size: 42,
                      ),
                      title: Text(
                        c.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(c.phone),
                      onTap: () => Navigator.pop(
                        ctx,
                        ChatMessage(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          text: '',
                          timeLabel: formatTimeOfDay(DateTime.now()),
                          isOutgoing: true,
                          type: MessageType.contactCard,
                          contactInfo: SharedContactInfo(
                            contactId: c.id,
                            name: c.name,
                            phone: c.phone,
                            avatarPath: c.avatarPath,
                          ),
                          deliveryStatus: MessageDeliveryStatus.sent,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _AttachmentOption extends StatelessWidget {
  const _AttachmentOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: palette.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
