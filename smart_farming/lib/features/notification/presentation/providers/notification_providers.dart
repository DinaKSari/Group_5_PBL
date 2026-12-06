import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/api_notification_mailbox_repository.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../data/repositories/shared_preferences_notification_mailbox_repository.dart';
import '../../domain/entities/notification_entry.dart';
import '../../domain/repositories/notification_mailbox_repository.dart';
import '../../domain/repositories/notification_repository.dart';

/// Satu-satunya tempat wiring implementasi → abstraksi (Dependency Injection).
final notificationMailboxRepositoryProvider =
    Provider<NotificationMailboxRepository>((ref) {
      return ApiNotificationMailboxRepository(
        localRepository: SharedPreferencesNotificationMailboxRepository(),
      );
    });

final notificationMailboxProvider = StreamProvider<List<NotificationEntry>>(
  (ref) =>
      ref.watch(notificationMailboxRepositoryProvider).watchNotifications(),
);

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(
    mailboxRepository: ref.watch(notificationMailboxRepositoryProvider),
  );
});
