import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/session.dart';
import '../../domain/entities/notification_entry.dart';
import '../../domain/repositories/notification_mailbox_repository.dart';

class SharedPreferencesNotificationMailboxRepository
    implements NotificationMailboxRepository {
  SharedPreferencesNotificationMailboxRepository({
    SharedPreferencesAsync? preferences,
    String? Function()? currentUserId,
  }) : _preferences = preferences ?? SharedPreferencesAsync(),
       _currentUserId = currentUserId ?? (() => Session.uid);

  static const _storageKeyPrefix = 'notification_mailbox_entries_';

  final SharedPreferencesAsync _preferences;
  final String? Function() _currentUserId;
  final StreamController<({String userId, List<NotificationEntry> entries})>
  _changes =
      StreamController<
        ({String userId, List<NotificationEntry> entries})
      >.broadcast();

  String? _keyFor(String? userId) =>
      userId == null || userId.isEmpty ? null : '$_storageKeyPrefix$userId';

  @override
  Future<List<NotificationEntry>> getNotifications() async {
    final key = _keyFor(_currentUserId());
    if (key == null) return const [];
    return _getForKey(key);
  }

  Future<List<NotificationEntry>> _getForKey(String key) async {
    final stored = await _preferences.getString(key);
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
      final userId = _currentUserId();
      if (userId == null || userId.isEmpty) {
        controller.add(const []);
        return;
      }
      final subscription = _changes.stream.listen((change) {
        if (change.userId == userId && _currentUserId() == userId) {
          controller.add(change.entries);
        }
      }, onError: controller.addError);
      _getForKey(_keyFor(userId)!).then((entries) {
        if (_currentUserId() == userId) controller.add(entries);
      }, onError: controller.addError);
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> addNotification(NotificationEntry notification) async {
    final userId = _currentUserId();
    final key = _keyFor(userId);
    if (key == null) return;
    final entries = await _getForKey(key);
    if (_currentUserId() != userId) return;
    if (entries.any((entry) => entry.id == notification.id)) return;
    final updated = [notification, ...entries];
    await _save(userId!, key, updated);
  }

  @override
  Future<void> markAsRead(String id) async {
    final userId = _currentUserId();
    final key = _keyFor(userId);
    if (key == null) return;
    final entries = await _getForKey(key);
    if (_currentUserId() != userId) return;
    final updated = entries
        .map((entry) => entry.id == id ? entry.copyWith(isRead: true) : entry)
        .toList();
    await _save(userId!, key, updated);
  }

  @override
  Future<void> markAllAsRead() async {
    final userId = _currentUserId();
    final key = _keyFor(userId);
    if (key == null) return;
    final entries = await _getForKey(key);
    if (_currentUserId() != userId) return;
    await _save(
      userId!,
      key,
      entries.map((entry) => entry.copyWith(isRead: true)).toList(),
    );
  }

  Future<void> _save(
    String userId,
    String key,
    List<NotificationEntry> entries,
  ) async {
    final json = jsonEncode(entries.map((entry) => entry.toJson()).toList());
    await _preferences.setString(key, json);
    final sorted = List<NotificationEntry>.of(entries)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _changes.add((userId: userId, entries: List.unmodifiable(sorted)));
  }
}
