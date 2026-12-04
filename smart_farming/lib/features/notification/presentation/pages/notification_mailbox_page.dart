import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/app_colors.dart';
import '../../presentation/providers/notification_providers.dart';

class NotificationMailboxPage extends ConsumerWidget {
  const NotificationMailboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationMailboxProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          TextButton(
            onPressed: () => _markAllAsRead(context, ref),
            child: const Text('Tandai dibaca'),
          ),
        ],
      ),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Notifikasi tidak dapat dimuat: $error'),
          ),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 52,
                    color: AppColors.muted,
                  ),
                  SizedBox(height: 12),
                  Text('Belum ada notifikasi'),
                  SizedBox(height: 4),
                  Text(
                    'Notifikasi yang masuk akan tersimpan di sini.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: entry.isRead
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : AppColors.accent.withValues(alpha: 0.15),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: entry.isRead ? AppColors.muted : AppColors.primary,
                    ),
                  ),
                  title: Text(
                    entry.title,
                    style: TextStyle(
                      fontWeight: entry.isRead
                          ? FontWeight.normal
                          : FontWeight.w700,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.body),
                        const SizedBox(height: 6),
                        Text(
                          _formatDate(entry.createdAt),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  onTap: () async {
                    try {
                      await ref
                          .read(notificationMailboxRepositoryProvider)
                          .markAsRead(entry.id);
                      if (context.mounted) context.go(entry.route);
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Notifikasi gagal diperbarui: $error',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} • $hour:$minute';
  }

  Future<void> _markAllAsRead(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(notificationMailboxRepositoryProvider).markAllAsRead();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Notifikasi gagal diperbarui: $error')),
        );
      }
    }
  }
}
