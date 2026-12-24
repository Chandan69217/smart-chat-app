import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../models/chat_message.dart';

/// Bottom sheet to create a live interactive WhatsApp-style Poll.
Future<ChatMessage?> showCreatePollSheet(BuildContext context) {
  return showModalBottomSheet<ChatMessage>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _CreatePollBody(),
  );
}

class _CreatePollBody extends StatefulWidget {
  const _CreatePollBody();

  @override
  State<_CreatePollBody> createState() => _CreatePollBodyState();
}

class _CreatePollBodyState extends State<_CreatePollBody> {
  final _questionCtrl = TextEditingController();
  final List<TextEditingController> _optionCtrls = [
    TextEditingController(),
    TextEditingController(),
  ];
  bool _allowMultiple = true;

  @override
  void dispose() {
    _questionCtrl.dispose();
    for (final c in _optionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final question = _questionCtrl.text.trim();
    final options = _optionCtrls
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (question.isEmpty || options.length < 2) return;

    final msg = ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: '',
      timeLabel: formatTimeOfDay(DateTime.now()),
      isOutgoing: true,
      type: MessageType.poll,
      deliveryStatus: MessageDeliveryStatus.delivered,
      pollInfo: PollInfo(
        question: question,
        allowMultiple: _allowMultiple,
        options: List.generate(
          options.length,
          (i) => PollOption(id: 'opt-$i', label: options[i]),
        ),
      ),
    );
    Navigator.pop(context, msg);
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
      child: SingleChildScrollView(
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
            const SizedBox(height: 14),
            Text(
              'Create Poll',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _questionCtrl,
              label: 'Question',
              hintText: 'Ask a question...',
              fillColor: palette.surfaceContainerLow,
            ),
            const SizedBox(height: 12),
            ...List.generate(_optionCtrls.length, (i) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppTextField(
                  controller: _optionCtrls[i],
                  hintText: 'Option ${i + 1}',
                  fillColor: palette.surfaceContainerLow,
                ),
              );
            }),
            if (_optionCtrls.length < 5)
              TextButton.icon(
                onPressed: () => setState(
                  () => _optionCtrls.add(TextEditingController()),
                ),
                icon: Icon(Icons.add_rounded, color: palette.primary),
                label: Text(
                  'Add option',
                  style: TextStyle(
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow multiple answers'),
              value: _allowMultiple,
              activeTrackColor: palette.primary,
              onChanged: (v) => setState(() => _allowMultiple = v),
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'Send Poll',
              trailingIcon: Icons.poll_rounded,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet to create an Event message with RSVP options.
Future<ChatMessage?> showCreateEventSheet(BuildContext context) {
  return showModalBottomSheet<ChatMessage>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _CreateEventBody(),
  );
}

class _CreateEventBody extends StatefulWidget {
  const _CreateEventBody();

  @override
  State<_CreateEventBody> createState() => _CreateEventBodyState();
}

class _CreateEventBodyState extends State<_CreateEventBody> {
  final _titleCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(text: 'Tomorrow · 6:00 PM');
  final _locationCtrl = TextEditingController(text: 'Blue Bottle Coffee');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dateCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final msg = ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: '',
      timeLabel: formatTimeOfDay(DateTime.now()),
      isOutgoing: true,
      type: MessageType.event,
      deliveryStatus: MessageDeliveryStatus.delivered,
      eventInfo: EventInfo(
        title: title,
        dateLabel: _dateCtrl.text.trim().isEmpty
            ? 'TBD'
            : _dateCtrl.text.trim(),
        location: _locationCtrl.text.trim().isEmpty
            ? 'Location TBD'
            : _locationCtrl.text.trim(),
        myRsvp: EventRsvp.going,
        goingCount: 1,
      ),
    );
    Navigator.pop(context, msg);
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
          const SizedBox(height: 14),
          Text(
            'Create Event',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _titleCtrl,
            label: 'Event Name',
            hintText: 'e.g., Design Sprint Kickoff',
            fillColor: palette.surfaceContainerLow,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _dateCtrl,
            label: 'Date & Time',
            hintText: 'Tomorrow · 6:00 PM',
            fillColor: palette.surfaceContainerLow,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _locationCtrl,
            label: 'Location',
            hintText: 'Place or meeting link',
            fillColor: palette.surfaceContainerLow,
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Share Event',
            trailingIcon: Icons.event_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
