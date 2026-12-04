import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/notification_entry.dart';
import '../../domain/repositories/notification_mailbox_repository.dart';

class SharedPreferencesNotificationMailboxRepository
    implements NotificationMailboxRepository {
  SharedPreferencesNotificationMailboxRepository({
    SharedPreferencesAsync? preferences,
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  static const _storageKey = 'notification_mailbox_entries';

  final SharedPreferencesAsync _preferences;
  final StreamController<List<NotificationEntry>> _changes =
      StreamController<List<NotificationEntry>>.broadcast();

  @override
  Future<List<NotificationEntry>> getNotifications() async {
    final stored = await _preferences.getString(_storageKey);
    if (stored == null || stored.isEmpty) return const [];

    final decoded = jsonDecode(stored) as List<dynamic>;
    final entries = decoded
        .map(
          (item) => NotificationEntry.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(entries);
  }

  @override
  Stream<List<NotificationEntry>> watchNotifications() {
    return Stream<List<NotificationEntry>>.multi((controller) {
      final subscription = _changes.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      getNotifications().then(controller.add, onError: controller.addError);
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> addNotification(NotificationEntry notification) async {
    final entries = await getNotifications();
    if (entries.any((entry) => entry.id == notification.id)) return;
    final updated = [notification, ...entries];
    await _save(updated);
  }

  @override
  Future<void> markAsRead(String id) async {
    final entries = await getNotifications();
    final updated = entries
        .map((entry) => entry.id == id ? entry.copyWith(isRead: true) : entry)
        .toList();
    await _save(updated);
  }

  @override
  Future<void> markAllAsRead() async {
    final entries = await getNotifications();
    await _save(entries.map((entry) => entry.copyWith(isRead: true)).toList());
  }

  Future<void> _save(List<NotificationEntry> entries) async {
    final json = jsonEncode(entries.map((entry) => entry.toJson()).toList());
    await _preferences.setString(_storageKey, json);
    final sorted = List<NotificationEntry>.of(entries)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _changes.add(List.unmodifiable(sorted));
  }
}
