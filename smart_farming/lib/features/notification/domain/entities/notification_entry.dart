class NotificationEntry {
  const NotificationEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.route,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String route;
  final bool isRead;

  NotificationEntry copyWith({bool? isRead}) {
    return NotificationEntry(
      id: id,
      title: title,
      body: body,
      createdAt: createdAt,
      route: route,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
    'route': route,
    'isRead': isRead,
  };

  factory NotificationEntry.fromJson(Map<String, dynamic> json) {
    return NotificationEntry(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      route: json['route'] as String,
      isRead: json['isRead'] as bool? ?? false,
    );
  }
}
