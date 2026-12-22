-- ReadNext Backend Flyway Migration V2 (PostgreSQL + H2 compatible)
-- Adds synced PDF file storage, document notes, reading goals, and daily reading sessions.

CREATE TABLE IF NOT EXISTS document_files (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36) NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL DEFAULT 0,
    checksum VARCHAR(128),
    content_bytes BYTEA NOT NULL,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    CONSTRAINT uq_doc_file_user_doc UNIQUE (user_id, document_id)
);

CREATE TABLE IF NOT EXISTS document_notes (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36) NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    page_number INTEGER NOT NULL DEFAULT 1,
    title VARCHAR(255) NOT NULL,
    content TEXT NOT NULL,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS reading_goals (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    daily_pages_target INTEGER NOT NULL DEFAULT 20,
    daily_minutes_target INTEGER NOT NULL DEFAULT 30,
    weekly_docs_target INTEGER NOT NULL DEFAULT 3,
    reminder_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    reminder_hour INTEGER NOT NULL DEFAULT 20,
    reminder_minute INTEGER NOT NULL DEFAULT 0,
    updated_at BIGINT NOT NULL,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS reading_sessions (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36),
    activity_date VARCHAR(16) NOT NULL,
    pages_read INTEGER NOT NULL DEFAULT 0,
    seconds_spent INTEGER NOT NULL DEFAULT 0,
    updated_at BIGINT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_doc_files_user_doc ON document_files(user_id, document_id);
CREATE INDEX IF NOT EXISTS idx_doc_notes_doc ON document_notes(document_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_reading_sessions_user_date ON reading_sessions(user_id, activity_date);
