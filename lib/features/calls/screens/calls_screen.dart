import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../chats/providers/chats_provider.dart';
import '../models/call_record.dart';
import '../providers/calls_provider.dart';

enum _CallFilter { all, missed, incoming, outgoing }

/// Redesigned WhatsApp-style Call Log with search, filters, date sections,
/// swipe/menu delete, details sheet, pull-to-refresh, and audio/video redial.
class CallsScreen extends ConsumerStatefulWidget {
  const CallsScreen({super.key});

  @override
  ConsumerState<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends ConsumerState<CallsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _CallFilter _filter = _CallFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _dateBucket(DateTime? dt) {
    if (dt == null) return 'RECENT';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    return dt.year == now.year
        ? '${dt.day} ${m.toUpperCase()}'
        : '${dt.day} ${m.toUpperCase()} ${dt.year}';
  }

  Future<void> _createCallLink() async {
    String link =
        'https://call.candy.app/${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    if (ref.read(authTokenProvider) != null) {
      try {
        final res = await ref.read(apiClientProvider).post('/calls/link');
        final serverLink = res['link'] as String?;
        if (serverLink != null && serverLink.isNotEmpty) link = serverLink;
      } catch (_) {
        // Offline fallback link copied locally.
      }
    }
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) showAppSnackBar(context, 'Call link copied: $link');
  }

  Future<void> _confirmClearAll() async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear call log?'),
        content: const Text(
          'This removes all call history entries from your log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Clear all',
              style: TextStyle(
                color: palette.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      ref.read(callsProvider.notifier).clearHistory();
      showAppSnackBar(context, 'Call log cleared');
    }
  }

  void _showCallDetails(CallRecord call) {
    final palette = context.palette;
    final dirLabel = switch (call.direction) {
      CallDirection.incoming => 'Incoming',
      CallDirection.outgoing => 'Outgoing',
      CallDirection.missed => 'Missed',
    };
    final kindLabel = call.isVideo ? 'video call' : 'voice call';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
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
              Row(
                children: [
                  AppAvatar(
                    assetPath: call.avatarPath,
                    initials: call.contactName.isNotEmpty
                        ? call.contactName[0].toUpperCase()
                        : '?',
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          call.contactName,
                          style: context.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: palette.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dirLabel $kindLabel · ${call.timeLabel}',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: call.isMissed
                                ? palette.error
                                : palette.onSurfaceVariant,
                          ),
                        ),
                        if (call.durationLabel != null)
                          Text(
                            'Duration: ${call.durationLabel}',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: palette.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _SheetAction(
                    icon: Icons.call_rounded,
                    label: 'Audio',
                    color: palette.primary,
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/call/${call.contactId}?video=false');
                    },
                  ),
                  _SheetAction(
                    icon: Icons.videocam_rounded,
                    label: 'Video',
                    color: palette.secondary,
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/call/${call.contactId}?video=true');
                    },
                  ),
                  _SheetAction(
                    icon: Icons.chat_bubble_rounded,
                    label: 'Message',
                    color: palette.tertiary,
                    onTap: () {
                      Navigator.pop(ctx);
                      final t = ref
                          .read(chatsProvider.notifier)
                          .ensureThreadForContact(
                            id: call.contactId,
                            name: call.contactName,
                            avatarPath: call.avatarPath,
                          );
                      context.push('/chats/${t.id}');
                    },
                  ),
                  _SheetAction(
                    icon: Icons.person_outline_rounded,
                    label: 'Info',
                    color: palette.onSurfaceVariant,
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/contacts/${call.contactId}');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: palette.error),
                title: Text(
                  'Remove from call log',
                  style: TextStyle(
                    color: palette.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  ref.read(callsProvider.notifier).deleteCall(call.id);
                  Navigator.pop(ctx);
                  showAppSnackBar(context, 'Call removed');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final allCalls = ref.watch(callsProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    final filtered = allCalls.where((c) {
      final matchesQuery = _query.isEmpty ||
          c.contactName.toLowerCase().contains(_query);
      if (!matchesQuery) return false;
      return switch (_filter) {
        _CallFilter.all => true,
        _CallFilter.missed => c.direction == CallDirection.missed,
        _CallFilter.incoming => c.direction == CallDirection.incoming,
        _CallFilter.outgoing => c.direction == CallDirection.outgoing,
      };
    }).toList();

    final missedCount =
        allCalls.where((c) => c.direction == CallDirection.missed).length;

    return Scaffold(
      backgroundColor: palette.background,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: AppDimensions.bottomNavHeight +
              MediaQuery.paddingOf(context).bottom +
              10,
        ),
        child: FloatingActionButton(
          onPressed: () => context.push('/contacts'),
          tooltip: 'Start new call',
          child: const Icon(Icons.add_call, size: 24),
        ),
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            color: palette.primary,
            edgeOffset: topInset + AppDimensions.topBarHeight,
            onRefresh: () => ref.read(callsProvider.notifier).refresh(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: topInset + AppDimensions.topBarHeight + 10,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: AppSearchBar(
                      controller: _searchController,
                      hintText: 'Search call history...',
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                    ),
                  ),
                ),
                // Filter chips
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final item in [
                          (_CallFilter.all, 'All'),
                          (
                            _CallFilter.missed,
                            missedCount > 0 ? 'Missed ($missedCount)' : 'Missed',
                          ),
                          (_CallFilter.incoming, 'Incoming'),
                          (_CallFilter.outgoing, 'Outgoing'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(item.$2),
                              selected: _filter == item.$1,
                              selectedColor: palette.primaryFixed,
                              backgroundColor: palette.surfaceContainerLowest,
                              labelStyle: TextStyle(
                                color: _filter == item.$1
                                    ? palette.primary
                                    : palette.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                              side: BorderSide(
                                color: _filter == item.$1
                                    ? palette.primary
                                    : palette.outlineVariant
                                        .withValues(alpha: 0.4),
                              ),
                              shape: const StadiumBorder(),
                              onSelected: (_) =>
                                  setState(() => _filter = item.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // Create call link card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Material(
                      color: palette.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: _createCallLink,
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
                              Container(
                                width: 46,
                                height: 46,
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
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.call_outlined,
                            size: 52,
                            color: palette.onSurfaceVariant
                                .withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            allCalls.isEmpty
                                ? 'No recent calls'
                                : 'No calls match this filter',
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
                    padding: EdgeInsets.only(
                      bottom: AppDimensions.bottomNavHeight +
                          MediaQuery.paddingOf(context).bottom +
                          84,
                    ),
                    sliver: SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final call = filtered[index];
                        final bucket = _dateBucket(call.timestamp);
                        final showHeader = index == 0 ||
                            _dateBucket(filtered[index - 1].timestamp) !=
                                bucket;
                        final isMissed = call.isMissed;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showHeader)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(22, 12, 22, 6),
                                child: Text(
                                  bucket,
                                  style: context.textTheme.labelSmall?.copyWith(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              child: Dismissible(
                                key: ValueKey('call_${call.id}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 22),
                                  decoration: BoxDecoration(
                                    color: palette.errorContainer,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    color: palette.error,
                                  ),
                                ),
                                onDismissed: (_) => ref
                                    .read(callsProvider.notifier)
                                    .deleteCall(call.id),
                                child: Material(
                                  color: palette.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(22),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(22),
                                    onTap: () => _showCallDetails(call),
                                    child: Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        12,
                                        6,
                                        12,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(22),
                                        border: Border.all(
                                          color: palette.primaryFixed,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          AppAvatar(
                                            assetPath: call.avatarPath,
                                            initials: call.contactName.isNotEmpty
                                                ? call.contactName[0]
                                                    .toUpperCase()
                                                : '?',
                                            size: 48,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  call.contactName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: context
                                                      .textTheme.labelMedium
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
                                                        CallDirection
                                                              .incoming =>
                                                          Icons
                                                              .call_received_rounded,
                                                        CallDirection
                                                              .outgoing =>
                                                          Icons
                                                              .call_made_rounded,
                                                        CallDirection.missed =>
                                                          Icons
                                                              .call_missed_rounded,
                                                      },
                                                      size: 14,
                                                      color: isMissed
                                                          ? palette.error
                                                          : palette.online,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        call.durationLabel !=
                                                                null
                                                            ? '${call.timeLabel} · ${call.durationLabel}'
                                                            : call.timeLabel,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: context.textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          color: palette
                                                              .onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Audio call',
                                            constraints: const BoxConstraints(
                                              minWidth: 38,
                                              minHeight: 38,
                                            ),
                                            padding: EdgeInsets.zero,
                                            icon: Icon(
                                              Icons.call_outlined,
                                              color: palette.primary,
                                              size: 21,
                                            ),
                                            onPressed: () => context.push(
                                              '/call/${call.contactId}?video=false',
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Video call',
                                            constraints: const BoxConstraints(
                                              minWidth: 38,
                                              minHeight: 38,
                                            ),
                                            padding: EdgeInsets.zero,
                                            icon: Icon(
                                              Icons.videocam_outlined,
                                              color: palette.primary,
                                              size: 22,
                                            ),
                                            onPressed: () => context.push(
                                              '/call/${call.contactId}?video=true',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          // Frosted Glass TopAppBar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassSurface(
              opacity: 0.88,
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
                        if (allCalls.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear call log',
                            icon: Icon(
                              Icons.delete_sweep_outlined,
                              color: palette.primary,
                            ),
                            onPressed: _confirmClearAll,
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

class _SheetAction extends StatelessWidget {
  const _SheetAction({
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
