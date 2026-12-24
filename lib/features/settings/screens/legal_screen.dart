import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';

enum LegalTab {
  terms('Terms & Conditions'),
  privacy('Privacy Policy');

  const LegalTab(this.label);
  final String label;
}

/// Candy-styled legal screen presenting **Terms & Conditions** and
/// **Privacy Policy** with smooth tab switching and light/dark support.
class LegalScreen extends StatefulWidget {
  const LegalScreen({
    super.key,
    this.initialTab = LegalTab.terms,
  });

  final LegalTab initialTab;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late LegalTab _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sections =
        _activeTab == LegalTab.terms ? _termsSections : _privacySections;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(_activeTab.label),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.marginMain,
              8,
              AppDimensions.marginMain,
              12,
            ),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                border: Border.all(
                  color: palette.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: LegalTab.values.map((tab) {
                  final selected = tab == _activeTab;
                  return Expanded(
                    child: Material(
                      color: selected ? palette.primary : Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusFull),
                      child: InkWell(
                        onTap: () => setState(() => _activeTab = tab),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusFull),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? palette.onPrimary
                                    : palette.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.marginMain,
                4,
                AppDimensions.marginMain,
                32,
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: palette.primaryGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: 0.2),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: palette.onPrimary.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _activeTab == LegalTab.terms
                              ? Icons.description_outlined
                              : Icons.privacy_tip_outlined,
                          color: palette.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _activeTab == LegalTab.terms
                                  ? 'Candy Messenger Terms'
                                  : 'Your Privacy Matters',
                              style: context.textTheme.titleMedium?.copyWith(
                                color: palette.onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Last updated: December 2026',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: palette.onPrimary.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < sections.length; i++) ...[
                  _LegalCard(
                    index: i + 1,
                    title: sections[i].title,
                    body: sections[i].body,
                    icon: sections[i].icon,
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: palette.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.mail_outline_rounded,
                        color: palette.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Questions about these policies? Contact us at support@candymessenger.app.',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: palette.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalCard extends StatelessWidget {
  const _LegalCard({
    required this.index,
    required this.title,
    required this.body,
    required this.icon,
  });

  final int index;
  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: palette.primaryFixed.withValues(alpha: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.primaryShadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.primaryFixed,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: palette.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$index. $title',
                  style: context.textTheme.titleSmall?.copyWith(
                    color: palette.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: context.textTheme.bodyMedium?.copyWith(
              color: palette.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalSection {
  const _LegalSection({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;
}

const _termsSections = <_LegalSection>[
  _LegalSection(
    title: 'Acceptance of Terms',
    icon: Icons.verified_outlined,
    body:
        'By creating an account or using Candy Messenger, you agree to comply with these Terms & Conditions and all applicable laws. If you do not agree, please discontinue use of the app.',
  ),
  _LegalSection(
    title: 'Account & Phone Verification',
    icon: Icons.phonelink_lock_rounded,
    body:
        'You must provide an accurate phone number for one-time password (OTP) verification. You are responsible for safeguarding your device, chat lock PIN, and account activity.',
  ),
  _LegalSection(
    title: 'Acceptable Use',
    icon: Icons.shield_outlined,
    body:
        'Do not send spam, harassment, malware, illegal content, or impersonate others. We reserve the right to restrict or suspend accounts that violate community safety standards.',
  ),
  _LegalSection(
    title: 'Messaging, Calls & Media',
    icon: Icons.chat_bubble_outline_rounded,
    body:
        'You retain ownership of the messages, photos, voice notes, documents, and status updates you share. You grant Candy Messenger a limited license solely to transmit and display your content to intended recipients.',
  ),
  _LegalSection(
    title: 'Disappearing Content & Linked Devices',
    icon: Icons.devices_rounded,
    body:
        'Messages configured with disappearing timers are removed according to your chat settings, though recipients may still capture or save content externally. Always review and revoke unused linked devices.',
  ),
  _LegalSection(
    title: 'Updates & Availability',
    icon: Icons.update_rounded,
    body:
        'We may update features or these Terms periodically to improve security, reliability, and functionality. Continued use of Candy Messenger after updates signifies acceptance of the revised Terms.',
  ),
];

const _privacySections = <_LegalSection>[
  _LegalSection(
    title: 'Information We Collect',
    icon: Icons.person_outline_rounded,
    body:
        'When you register, we collect your phone number, display name, bio, and optional profile photo. When you send messages or place calls, we process message content, timestamps, delivery statuses, and call logs.',
  ),
  _LegalSection(
    title: 'Device Permissions',
    icon: Icons.tune_rounded,
    body:
        'Candy Messenger requests permissions only when needed: Contacts (to show friends on Candy and save new contacts), Camera & Microphone (for calls, photos, and voice notes), Photos/Storage (to share media), Location (only when you share it), and Notifications (to alert you of messages and calls).',
  ),
  _LegalSection(
    title: 'Contacts & Invitations',
    icon: Icons.contacts_outlined,
    body:
        'Synced phonebook numbers are matched against registered Candy accounts to distinguish friends already on Candy from contacts you may invite. Adding a new contact in the app can optionally save it to your phone address book.',
  ),
  _LegalSection(
    title: 'Notifications & Previews',
    icon: Icons.notifications_outlined,
    body:
        'You control message, group, and call notification alerts, sound, vibration, and preview text in Settings > Notifications. When previews are disabled, alert bodies are masked for your privacy.',
  ),
  _LegalSection(
    title: 'Privacy Controls & Blocking',
    icon: Icons.block_rounded,
    body:
        'You can manage visibility of your last seen, profile photo, about text, and read receipts in Settings > Privacy. Blocked contacts cannot send you notifications or reach you through standard messaging flows.',
  ),
  _LegalSection(
    title: 'Data Retention & Control',
    icon: Icons.delete_outline_rounded,
    body:
        'Your profile and messages are stored securely on our backend database and cached locally for fast access. You may edit your profile, delete chats or notifications, unlink devices, or sign out at any time.',
  ),
];
