import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/smart_image.dart';
import '../models/chat_message.dart';
import '../widgets/media_preview_cards.dart';

/// WhatsApp-style full-screen preview & caption editor supporting:
/// - **Single or Multiple Photos** (swipeable, zoomable, thumbnail strip,
///   per-photo captions, remove & add more)
/// - **Single or Multiple Videos** (swipeable preview cards, per-video caption)
/// - **Single or Multiple Documents** (swipeable file cards, per-file caption)
///
/// Uploads selected files via `POST /api/uploads` with progress, cancel, and
/// real error handling before returning messages to the chat screen.
class MediaPreviewScreen extends ConsumerStatefulWidget {
  const MediaPreviewScreen({
    super.key,
    required this.type,
    this.mediaPath,
    this.mediaPaths = const [],
    this.videoDurationLabel,
    this.videoLabels = const [],
    this.documentInfo,
    this.documents = const [],
    this.initialCaption = '',
  });

  final MessageType type;
  final String? mediaPath;
  final List<String> mediaPaths;
  final String? videoDurationLabel;
  final List<String> videoLabels;
  final SharedDocumentInfo? documentInfo;
  final List<SharedDocumentInfo> documents;
  final String initialCaption;

  static Future<ChatMessage?> open(
    BuildContext context, {
    required MessageType type,
    String? mediaPath,
    String? videoDurationLabel,
    SharedDocumentInfo? documentInfo,
    String initialCaption = '',
  }) {
    return Navigator.of(context).push<ChatMessage>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MediaPreviewScreen(
          type: type,
          mediaPath: mediaPath,
          videoDurationLabel: videoDurationLabel,
          documentInfo: documentInfo,
          initialCaption: initialCaption,
        ),
      ),
    );
  }

  /// Multi-photo editor returning all confirmed messages as a single batch.
  static Future<List<ChatMessage>?> openMultiple(
    BuildContext context, {
    required List<String> mediaPaths,
  }) {
    return Navigator.of(context).push<List<ChatMessage>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MediaPreviewScreen(
          type: MessageType.image,
          mediaPaths: mediaPaths,
        ),
      ),
    );
  }

  /// Multi-video editor returning all confirmed video messages as a single batch.
  static Future<List<ChatMessage>?> openMultipleVideos(
    BuildContext context, {
    required List<String> videoPaths,
    required List<String> labels,
  }) {
    return Navigator.of(context).push<List<ChatMessage>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MediaPreviewScreen(
          type: MessageType.video,
          mediaPaths: videoPaths,
          videoLabels: labels,
        ),
      ),
    );
  }

  /// Multi-document editor returning all confirmed file messages as a single batch.
  static Future<List<ChatMessage>?> openMultipleDocuments(
    BuildContext context, {
    required List<SharedDocumentInfo> documents,
  }) {
    return Navigator.of(context).push<List<ChatMessage>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MediaPreviewScreen(
          type: MessageType.document,
          documents: documents,
        ),
      ),
    );
  }

  @override
  ConsumerState<MediaPreviewScreen> createState() => _MediaPreviewScreenState();
}

class _MediaPreviewScreenState extends ConsumerState<MediaPreviewScreen> {
  late final PageController _pageController;
  late final TextEditingController _captionController;
  late List<String> _paths;
  late List<String> _videoLabels;
  late List<SharedDocumentInfo> _docs;
  late List<String> _captions;
  int _currentIndex = 0;
  bool _uploading = false;
  double _uploadProgress = 0;
  int _uploadingItem = 0;
  String? _uploadError;
  UploadCancelToken? _cancelToken;

  bool get _isMultiMode =>
      widget.mediaPaths.isNotEmpty || widget.documents.isNotEmpty;

  int get _itemCount =>
      widget.type == MessageType.document ? _docs.length : _paths.length;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _docs = widget.documents.isNotEmpty
        ? List<SharedDocumentInfo>.from(widget.documents)
        : (widget.documentInfo != null ? [widget.documentInfo!] : []);
    _paths = widget.mediaPaths.isNotEmpty
        ? List<String>.from(widget.mediaPaths)
        : (widget.mediaPath != null ? [widget.mediaPath!] : []);
    _videoLabels = widget.videoLabels.isNotEmpty
        ? List<String>.from(widget.videoLabels)
        : (widget.videoDurationLabel != null
            ? [widget.videoDurationLabel!]
            : []);

    final count = widget.type == MessageType.document
        ? _docs.length
        : _paths.length;
    _captions = List<String>.filled(count > 0 ? count : 1, widget.initialCaption);
    _captionController = TextEditingController(
      text: _captions.isNotEmpty ? _captions.first : '',
    );
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _pageController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  void _syncCurrentCaption() {
    if (_captions.isNotEmpty && _currentIndex < _captions.length) {
      _captions[_currentIndex] = _captionController.text;
    }
  }

  void _selectIndex(int index) {
    if (index < 0 || index >= _itemCount) return;
    _syncCurrentCaption();
    setState(() {
      _currentIndex = index;
      _captionController.text = _captions[index];
      _captionController.selection = TextSelection.fromPosition(
        TextPosition(offset: _captionController.text.length),
      );
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _removeAt(int index) {
    if (_itemCount <= 1) {
      Navigator.of(context).pop();
      return;
    }
    _syncCurrentCaption();
    setState(() {
      if (widget.type == MessageType.document) {
        _docs.removeAt(index);
      } else {
        _paths.removeAt(index);
        if (index < _videoLabels.length) _videoLabels.removeAt(index);
      }
      _captions.removeAt(index);
      if (_currentIndex >= _itemCount) {
        _currentIndex = _itemCount - 1;
      }
      _captionController.text = _captions[_currentIndex];
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(_currentIndex);
    }
  }

  Future<void> _addMorePhotos() async {
    _syncCurrentCaption();
    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 88);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (final x in picked) {
          if (!_paths.contains(x.path)) {
            _paths.add(x.path);
            _captions.add('');
          }
        }
      });
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not add more photos', isError: true);
      }
    }
  }

  bool _isLocalFile(String? path) =>
      path != null &&
      path.isNotEmpty &&
      !path.startsWith('http://') &&
      !path.startsWith('https://') &&
      !path.startsWith('assets/');

  Future<void> _send() async {
    if (_uploading) return;
    _syncCurrentCaption();

    final hasAuth = ref.read(authTokenProvider) != null;
    final uploader = ref.read(uploadServiceProvider);
    final uploadedUrls = <int, String>{};

    if (hasAuth && _itemCount > 0) {
      final token = UploadCancelToken();
      setState(() {
        _uploading = true;
        _uploadProgress = 0;
        _uploadingItem = 0;
        _uploadError = null;
        _cancelToken = token;
      });
      try {
        final purpose = widget.type == MessageType.document
            ? UploadPurpose.document
            : UploadPurpose.chatMedia;
        for (var i = 0; i < _itemCount; i++) {
          final localPath = widget.type == MessageType.document
              ? _docs[i].filePath
              : _paths[i];
          if (!_isLocalFile(localPath)) continue;
          if (mounted) {
            setState(() => _uploadingItem = i + 1);
          }
          final asset = await uploader.uploadFile(
            filePath: localPath!,
            purpose: purpose,
            cancelToken: token,
            onProgress: (p) {
              if (!mounted) return;
              setState(() => _uploadProgress = (i + p) / _itemCount);
            },
          );
          uploadedUrls[i] = asset.url;
        }
      } on UploadCancelledException {
        if (mounted) {
          setState(() {
            _uploading = false;
            _cancelToken = null;
            _uploadError = 'Upload cancelled';
          });
        }
        return;
      } on ApiException catch (e) {
        if (mounted) {
          setState(() {
            _uploading = false;
            _cancelToken = null;
            _uploadError = e.message;
          });
          showAppSnackBar(context, e.message, isError: true);
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() {
            _uploading = false;
            _cancelToken = null;
            _uploadError = 'Upload failed. Check your connection and retry.';
          });
          showAppSnackBar(context, _uploadError!, isError: true);
        }
        return;
      }
    }

    if (!mounted) return;
    final now = formatTimeOfDay(DateTime.now());
    final base = DateTime.now().microsecondsSinceEpoch;

    if (_isMultiMode) {
      final messages = List.generate(_itemCount, (i) {
        if (widget.type == MessageType.document) {
          final doc = _docs[i];
          final remoteUrl = uploadedUrls[i] ?? doc.filePath;
          return ChatMessage(
            id: '${base}_$i',
            text: _captions[i].trim(),
            timeLabel: now,
            isOutgoing: true,
            type: MessageType.document,
            imageAsset: remoteUrl,
            documentInfo: SharedDocumentInfo(
              fileName: doc.fileName,
              sizeLabel: doc.sizeLabel,
              extension: doc.extension,
              filePath: remoteUrl,
            ),
            deliveryStatus: MessageDeliveryStatus.sending,
          );
        }
        return ChatMessage(
          id: '${base}_$i',
          text: _captions[i].trim(),
          timeLabel: now,
          isOutgoing: true,
          type: widget.type,
          imageAsset: uploadedUrls[i] ?? _paths[i],
          videoDurationLabel: i < _videoLabels.length ? _videoLabels[i] : null,
          deliveryStatus: MessageDeliveryStatus.sending,
        );
      });
      Navigator.of(context).pop(messages);
      return;
    }

    final singleDoc = _docs.isNotEmpty ? _docs.first : widget.documentInfo;
    final singleRemoteUrl = uploadedUrls[0] ??
        (widget.type == MessageType.document
            ? singleDoc?.filePath
            : (_paths.isNotEmpty ? _paths.first : widget.mediaPath));

    final msg = ChatMessage(
      id: base.toString(),
      text: _captionController.text.trim(),
      timeLabel: now,
      isOutgoing: true,
      type: widget.type,
      imageAsset: singleRemoteUrl,
      videoDurationLabel: _videoLabels.isNotEmpty
          ? _videoLabels.first
          : widget.videoDurationLabel,
      documentInfo: singleDoc == null
          ? null
          : SharedDocumentInfo(
              fileName: singleDoc.fileName,
              sizeLabel: singleDoc.sizeLabel,
              extension: singleDoc.extension,
              filePath: singleRemoteUrl,
            ),
      deliveryStatus: MessageDeliveryStatus.sending,
    );
    Navigator.of(context).pop(msg);
  }

  String get _title {
    if (_itemCount > 1) {
      final unit = switch (widget.type) {
        MessageType.image => 'Photos',
        MessageType.video => 'Videos',
        MessageType.document => 'Files',
        _ => 'Items',
      };
      return '${_currentIndex + 1} / $_itemCount $unit';
    }
    return switch (widget.type) {
      MessageType.image => 'Send Photo',
      MessageType.video => 'Send Video',
      MessageType.document => 'Send Document',
      _ => 'Send Media',
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (_itemCount > 1)
            IconButton(
              tooltip: 'Remove item',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.white70,
              ),
              onPressed: () => _removeAt(_currentIndex),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _itemCount,
              onPageChanged: (idx) {
                _syncCurrentCaption();
                setState(() {
                  _currentIndex = idx;
                  _captionController.text = _captions[idx];
                  _captionController.selection = TextSelection.fromPosition(
                    TextPosition(offset: _captionController.text.length),
                  );
                });
              },
              itemBuilder: (_, idx) => switch (widget.type) {
                MessageType.image => Center(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4,
                      child: SmartImage(
                        path: _paths[idx],
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                MessageType.video => MediaPreviewVideoCard(
                    path: _paths[idx],
                    label: idx < _videoLabels.length
                        ? _videoLabels[idx]
                        : 'VIDEO',
                  ),
                MessageType.document => MediaPreviewDocCard(doc: _docs[idx]),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
          // Thumbnail / item selector strip
          if (_isMultiMode)
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _itemCount +
                    (widget.type == MessageType.image ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  if (idx == _itemCount) {
                    return GestureDetector(
                      onTap: _addMorePhotos,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Icon(
                          Icons.add_photo_alternate_outlined,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    );
                  }
                  final selected = idx == _currentIndex;
                  return GestureDetector(
                    onTap: () => _selectIndex(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? palette.primary
                              : Colors.white24,
                          width: selected ? 2.5 : 1,
                        ),
                        color: const Color(0xFF1F1F29),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: switch (widget.type) {
                          MessageType.image => SmartImage(
                              path: _paths[idx],
                              fit: BoxFit.cover,
                            ),
                          MessageType.video => const Icon(
                              Icons.videocam_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          MessageType.document => Center(
                              child: Text(
                                _docs[idx].extension,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          _ => const SizedBox.shrink(),
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          if (_uploading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Uploading $_uploadingItem / $_itemCount (${(_uploadProgress * 100).round()}%)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _cancelToken?.cancel(),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                  LinearProgressIndicator(
                    value: _uploadProgress > 0 ? _uploadProgress : null,
                    backgroundColor: Colors.white24,
                    color: palette.primary,
                  ),
                ],
              ),
            )
          else if (_uploadError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _uploadError!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          // Caption bar + Send button with count badge
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1F29),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: TextField(
                        controller: _captionController,
                        style: const TextStyle(color: Colors.white),
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => _syncCurrentCaption(),
                        decoration: InputDecoration(
                          hintText: _itemCount > 1
                              ? 'Add a caption for item ${_currentIndex + 1}...'
                              : 'Add a caption...',
                          hintStyle: const TextStyle(color: Colors.white54),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _uploading ? null : _send,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: palette.primaryGradient,
                            boxShadow: [
                              BoxShadow(
                                color: palette.primary.withValues(alpha: 0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: _uploading
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  Icons.send_rounded,
                                  color: palette.onPrimary,
                                  size: 22,
                                ),
                        ),
                        if (_itemCount > 1)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.onPrimary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '$_itemCount',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
