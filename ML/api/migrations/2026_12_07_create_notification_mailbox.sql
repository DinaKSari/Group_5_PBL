-- MySQL migration: persistent notification mailbox entries scoped to Firebase UID.
-- SQLAlchemy Base.metadata.create_all also creates this table for fresh installs.
CREATE TABLE IF NOT EXISTS notification_mailbox_entries (
    id INT NOT NULL AUTO_INCREMENT,
    user_uid VARCHAR(128) NOT NULL,
    notification_id VARCHAR(255) NOT NULL,
    title VARCHAR(255) NOT NULL,
    body TEXT NOT NULL,
    created_at DATETIME NOT NULL,
    route VARCHAR(255) NOT NULL DEFAULT '/riwayat',
    is_read TINYINT(1) NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY uq_notification_mailbox_user_id (user_uid, notification_id),
    KEY idx_notification_mailbox_user_created (user_uid, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
