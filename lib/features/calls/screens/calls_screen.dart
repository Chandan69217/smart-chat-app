import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../models/call_record.dart';
import '../providers/calls_provider.dart';

/// Call History tab matching WhatsApp Calls with quick Audio/Video redial.
class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final calls = ref.watch(callsProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: palette.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/contacts'),
        tooltip: 'Start new call',
        child: const Icon(Icons.add_call, size: 24),
      ),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: topInset + AppDimensions.topBarHeight + 12,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Material(
                    color: palette.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        final code = DateTime.now()
                            .millisecondsSinceEpoch
                            .toRadixString(36);
                        final link = 'https://call.candy.app/$code';
                        Clipboard.setData(ClipboardData(text: link));
                        showAppSnackBar(
                          context,
                          'Call link copied: $link',
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: palette.primaryFixed,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: palette.primaryGradient,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.link_rounded,
                                color: palette.onPrimary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Create call link',
                                    style: context.textTheme.labelMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: palette.onSurface,
                                    ),
                                  ),
                                  Text(
                                    'Share a link for your Candy call',
                                    style: context.textTheme.labelSmall
                                        ?.copyWith(
                                      color: palette.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.copy_rounded, color: palette.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (calls.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.call_outlined,
                          size: 52,
                          color: palette.onSurfaceVariant.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No recent calls',
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 116),
                  sliver: SliverList.builder(
                    itemCount: calls.length,
                    itemBuilder: (context, index) {
                      final call = calls[index];
                      final isMissed = call.direction == CallDirection.missed;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 5,
                        ),
                        child: Material(
                          color: palette.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(22),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => context.push(
                              '/call/${call.contactId}?video=${call.isVideo}',
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: palette.primaryFixed,
                                  width: 1.4,
                                ),
                              ),
                              child: Row(
                                children: [
                                  AppAvatar(
                                    assetPath: call.avatarPath,
                                    initials: call.contactName[0],
                                    size: 50,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          call.contactName,
                                          style: context.textTheme.labelMedium
                                              ?.copyWith(
                                            color: isMissed
                                                ? palette.error
                                                : palette.onSurface,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Icon(
                                              switch (call.direction) {
                                                CallDirection.incoming =>
                                                  Icons.call_received_rounded,
                                                CallDirection.outgoing =>
                                                  Icons.call_made_rounded,
                                                CallDirection.missed =>
                                                  Icons.call_missed_rounded,
                                              },
                                              size: 14,
                                              color: isMissed
                                                  ? palette.error
                                                  : palette.online,
                                            ),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                call.durationLabel != null
                                                    ? '${call.timeLabel} · ${call.durationLabel}'
                                                    : call.timeLabel,
                                                overflow: TextOverflow.ellipsis,
                                                style: context
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  color:
                                                      palette.onSurfaceVariant,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      call.isVideo
                                          ? Icons.videocam_rounded
                                          : Icons.call_rounded,
                                      color: palette.primary,
                                    ),
                                    onPressed: () => context.push(
                                      '/call/${call.contactId}?video=${call.isVideo}',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.85,
              color: palette.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(
                  color: palette.primary.withValues(alpha: 0.12),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: topInset),
                child: SizedBox(
                  height: AppDimensions.topBarHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          'Calls',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (calls.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear call log',
                            icon: Icon(
                              Icons.delete_sweep_outlined,
                              color: palette.primary,
                            ),
                            onPressed: () {
                              ref.read(callsProvider.notifier).clearHistory();
                              showAppSnackBar(context, 'Call history cleared');
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
