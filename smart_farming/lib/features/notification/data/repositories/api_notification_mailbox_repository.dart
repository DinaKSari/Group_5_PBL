import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/api_client.dart';
import '../../../../core/session.dart';
import '../../domain/entities/notification_entry.dart';
import '../../domain/repositories/notification_mailbox_repository.dart';

/// Server-backed mailbox. The local repository is an account-scoped cache and
/// keeps received messages visible when the backend is temporarily offline.
class ApiNotificationMailboxRepository
    implements NotificationMailboxRepository {
  ApiNotificationMailboxRepository({
  required this._localRepository,
  ApiClient? apiClient,
  String? Function()? currentUserId,
}) : _injectedApi = apiClient,
     _currentUserId = currentUserId ?? (() => Session.uid);

  final NotificationMailboxRepository _localRepository;
  final ApiClient? _injectedApi;
  final String? Function() _currentUserId;

  @override
  Future<List<NotificationEntry>> getNotifications() => _syncFromServer();

  @override
  Stream<List<NotificationEntry>> watchNotifications() {
    return Stream<List<NotificationEntry>>.multi((controller) {
      final uid = _currentUserId();
      if (uid == null) {
        controller.add(const []);
        return;
      }
      final subscription = _localRepository.watchNotifications().listen((
        entries,
      ) {
        if (_currentUserId() == uid) controller.add(entries);
      }, onError: controller.addError);
      unawaited(
        _syncFromServer().then((entries) {
          if (_currentUserId() == uid) controller.add(entries);
        }),
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> addNotification(NotificationEntry notification) async {
    final uid = _currentUserId();
    if (uid == null) return;
    await _localRepository.addNotification(notification);
    if (_currentUserId() != uid) return;
    try {
      final response = await _apiFor(uid)
          .postJson('/notifications', notification.toJson());
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '[NotificationMailbox] Backend gagal menyimpan notifikasi '
          '(${response.statusCode}); salinan lokal dipertahankan.',
        );
      }
    } catch (error) {
      debugPrint(
        '[NotificationMailbox] Backend tidak tersedia; '
        'salinan lokal dipertahankan: $error',
      );
    }
  }

  @override
  Future<void> markAsRead(String id) async {
    final uid = _currentUserId();
    if (uid == null) return;
    await _localRepository.markAsRead(id);
    if (_currentUserId() != uid) return;
    try {
      await _apiFor(uid)
          .patchJson('/notifications/${Uri.encodeComponent(id)}/read', {});
    } catch (error) {
      debugPrint('[NotificationMailbox] Gagal sinkron status dibaca: $error');
    }
  }

  @override
  Future<void> markAllAsRead() async {
    final uid = _currentUserId();
    if (uid == null) return;
    await _localRepository.markAllAsRead();
    if (_currentUserId() != uid) return;
    try {
      await _apiFor(uid).patchJson('/notifications/read-all', {});
    } catch (error) {
      debugPrint(
        '[NotificationMailbox] Gagal sinkron status seluruh notifikasi: $error',
      );
    }
  }

  Future<List<NotificationEntry>> _syncFromServer() async {
    final uid = _currentUserId();
    if (uid == null) return const [];
    final localEntries = await _localRepository.getNotifications();
    if (_currentUserId() != uid) return const [];
    final api = _apiFor(uid);
    try {
      var response = await api.get('/notifications');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return _currentUserId() == uid ? localEntries : const [];
      }

      var remoteEntries = _decodeEntries(response);
      final remoteById = {for (final entry in remoteEntries) entry.id: entry};
      var changedOnServer = false;

      // Upload local notifications received while offline; server derives the
      // owner from the verified Firebase token, never from this payload.
      for (final entry in localEntries) {
        if (_currentUserId() != uid) return const [];
        if (!remoteById.containsKey(entry.id)) {
          final created = await api.postJson('/notifications', entry.toJson());
          if (created.statusCode >= 200 && created.statusCode < 300) {
            changedOnServer = true;
          }
        } else if (entry.isRead && !remoteById[entry.id]!.isRead) {
          await api.patchJson(
            '/notifications/${Uri.encodeComponent(entry.id)}/read',
            {},
          );
          changedOnServer = true;
        }
      }

      if (changedOnServer) {
        if (_currentUserId() != uid) return const [];
        response = await api.get('/notifications');
        if (response.statusCode >= 200 && response.statusCode < 300) {
          remoteEntries = _decodeEntries(response);
        }
      }

      final mergedById = {for (final entry in localEntries) entry.id: entry};
      for (final remoteEntry in remoteEntries) {
        final localEntry = mergedById[remoteEntry.id];
        mergedById[remoteEntry.id] = remoteEntry.copyWith(
          isRead: remoteEntry.isRead || (localEntry?.isRead ?? false),
        );
      }

      final merged = mergedById.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (_currentUserId() != uid) return const [];
      for (final entry in merged) {
        await _localRepository.addNotification(entry);
        if (entry.isRead) {
          await _localRepository.markAsRead(entry.id);
        }
      }
      return List.unmodifiable(merged);
    } catch (error) {
      debugPrint('[NotificationMailbox] Gagal menyinkronkan mailbox: $error');
      return _currentUserId() == uid ? localEntries : const [];
    }
  }

  ApiClient _apiFor(String uid) {
    final injectedApi = _injectedApi;
    if (injectedApi != null) return injectedApi;

    Future<String?> tokenForCurrentAccount({bool forceRefresh = false}) async {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != uid || _currentUserId() != uid) {
        return null;
      }
      return user.getIdToken(forceRefresh);
    }

    return ApiClient(
      idToken: tokenForCurrentAccount,
      forceRefreshIdToken: () => tokenForCurrentAccount(forceRefresh: true),
    );
  }

  List<NotificationEntry> _decodeEntries(dynamic response) {
    final data = ApiClient.jsonBody(response)?['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map(
          (item) => NotificationEntry.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }
}
