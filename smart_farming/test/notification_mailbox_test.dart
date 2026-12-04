import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:smart_farming/features/notification/data/repositories/shared_preferences_notification_mailbox_repository.dart';
import 'package:smart_farming/features/notification/domain/entities/notification_entry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferencesNotificationMailboxRepository repository;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    repository = SharedPreferencesNotificationMailboxRepository(
      preferences: SharedPreferencesAsync(),
    );
  });

  test(
    'notification remains in mailbox after repository is recreated',
    () async {
      final notification = NotificationEntry(
        id: 'harvest-1',
        title: 'Waktunya panen',
        body: 'Selada siap dipanen.',
        createdAt: DateTime.utc(2026, 12, 4),
        route: '/riwayat',
      );

      await repository.addNotification(notification);
      final restartedRepository =
          SharedPreferencesNotificationMailboxRepository(
            preferences: SharedPreferencesAsync(),
          );

      final entries = await restartedRepository.getNotifications();
      expect(entries, hasLength(1));
      expect(entries.single.id, notification.id);
      expect(entries.single.title, notification.title);
      expect(entries.single.body, notification.body);
      expect(entries.single.createdAt, notification.createdAt);
      expect(entries.single.route, notification.route);
    },
  );

  test('duplicate entries are ignored and read state is persisted', () async {
    final notification = NotificationEntry(
      id: 'fcm-message-1',
      title: 'Pengingat',
      body: 'Periksa tanaman.',
      createdAt: DateTime.utc(2026, 12, 4),
      route: '/riwayat',
    );

    await repository.addNotification(notification);
    await repository.addNotification(notification);
    await repository.markAsRead(notification.id);

    final entries = await repository.getNotifications();
    expect(entries, hasLength(1));
    expect(entries.single.isRead, isTrue);
  });
}
