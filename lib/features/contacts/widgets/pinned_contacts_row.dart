import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../models/contact.dart';

/// Top bento-style Pinned contacts row matching Stitch Contacts screen.
class PinnedContactsRow extends StatelessWidget {
  const PinnedContactsRow({
    super.key,
    required this.contacts,
    required this.onContactTap,
    required this.onAddTap,
  });

  final List<Contact> contacts;
  final ValueChanged<Contact> onContactTap;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.marginMain),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PINNED',
            style: context.textTheme.labelSmall?.copyWith(
              color: palette.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ...contacts.take(3).map((contact) {
                final isFirst = contact == contacts.first;
                return Expanded(
                  child: InkWell(
                    onTap: () => onContactTap(contact),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          AppAvatar(
                            assetPath: contact.avatarPath,
                            size: 56,
                            status: contact.status,
                            borderColor: palette.primary,
                            borderWidth: isFirst ? 2 : 0,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            contact.firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelMedium?.copyWith(
                              color: palette.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              Expanded(
                child: InkWell(
                  onTap: onAddTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: palette.primaryFixed,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            color: palette.onPrimaryFixed,
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add',
                          style: context.textTheme.labelMedium?.copyWith(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
