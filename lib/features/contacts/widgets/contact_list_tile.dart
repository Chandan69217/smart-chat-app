import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../models/contact.dart';

/// 72px directory row matching Stitch Contacts screen.
class ContactListTile extends StatelessWidget {
  const ContactListTile({
    super.key,
    required this.contact,
    required this.onTap,
  });

  final Contact contact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: AppDimensions.chatRowHeight,
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppDimensions.marginMain,
            right: 28,
          ),
          child: Row(
            children: [
              AppAvatar(
                assetPath: contact.avatarPath,
                size: AppDimensions.avatarMd,
                status: contact.status,
              ),
              const SizedBox(width: AppDimensions.marginMain),
              Expanded(
                child: Container(
                  height: double.infinity,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: palette.outlineVariant.withValues(alpha: 0.3),
                        width: 0.6,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodyLarge?.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        contact.status.label,
                        style: context.textTheme.labelMedium?.copyWith(
                          color: palette.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
