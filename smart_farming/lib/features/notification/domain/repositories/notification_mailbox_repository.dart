import '../entities/notification_entry.dart';

abstract class NotificationMailboxRepository {
  Future<List<NotificationEntry>> getNotifications();

  Stream<List<NotificationEntry>> watchNotifications();

  Future<void> addNotification(NotificationEntry notification);

  Future<void> markAsRead(String id);

  Future<void> markAllAsRead();
}
