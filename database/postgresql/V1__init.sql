-- ReadNext Remote PostgreSQL Schema (V1)
-- UUID identifiers, foreign keys, indexes, timestamps, soft delete tombstones, and version tracking

CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(36) PRIMARY KEY,
    username VARCHAR(80) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    display_name VARCHAR(120) NOT NULL,
    role VARCHAR(32) NOT NULL DEFAULT 'USER',
    plan VARCHAR(16) NOT NULL DEFAULT 'FREE',
    is_demo BOOLEAN NOT NULL DEFAULT FALSE,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS folders (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    parent_id VARCHAR(36),
    name VARCHAR(160) NOT NULL,
    color BIGINT NOT NULL DEFAULT 4280391411,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS documents (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    folder_id VARCHAR(36),
    title VARCHAR(255) NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    storage_key VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL DEFAULT 0,
    page_count INTEGER NOT NULL DEFAULT 1,
    checksum VARCHAR(128),
    is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    last_page INTEGER NOT NULL DEFAULT 1,
    reading_progress DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    last_opened_at BIGINT,
    is_encrypted BOOLEAN NOT NULL DEFAULT FALSE,
    has_password BOOLEAN NOT NULL DEFAULT FALSE,
    password_hint VARCHAR(255),
    permissions_json TEXT,
    cloud_backed_up BOOLEAN NOT NULL DEFAULT FALSE,
    cloud_object_key VARCHAR(255),
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS tags (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(80) NOT NULL,
    category VARCHAR(80) NOT NULL DEFAULT 'General',
    color BIGINT NOT NULL DEFAULT 4280391411,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS document_tags (
    document_id VARCHAR(36) NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    tag_id VARCHAR(36) NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    created_at BIGINT NOT NULL,
    PRIMARY KEY (document_id, tag_id)
);

CREATE TABLE IF NOT EXISTS bookmarks (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36) NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    page_number INTEGER NOT NULL,
    title VARCHAR(255) NOT NULL,
    note TEXT,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS annotations (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36) NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    page_number INTEGER NOT NULL,
    type VARCHAR(32) NOT NULL,
    color BIGINT NOT NULL DEFAULT 4294961979,
    stroke_width DOUBLE PRECISION NOT NULL DEFAULT 2.5,
    bounds_json TEXT,
    points_json TEXT,
    content TEXT,
    author VARCHAR(120),
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS operation_history (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36),
    operation_type VARCHAR(64) NOT NULL,
    input_summary VARCHAR(500) NOT NULL,
    output_path VARCHAR(500),
    output_size BIGINT NOT NULL DEFAULT 0,
    status VARCHAR(32) NOT NULL,
    duration_ms BIGINT NOT NULL DEFAULT 0,
    details_json TEXT,
    created_at BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS subscriptions (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    plan VARCHAR(16) NOT NULL DEFAULT 'FREE',
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    started_at BIGINT NOT NULL,
    expires_at BIGINT,
    payment_ref VARCHAR(128),
    amount_cents BIGINT NOT NULL DEFAULT 0,
    updated_at BIGINT NOT NULL,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS subscription_history (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    from_plan VARCHAR(16) NOT NULL,
    to_plan VARCHAR(16) NOT NULL,
    status VARCHAR(24) NOT NULL,
    payment_ref VARCHAR(128),
    amount_cents BIGINT NOT NULL DEFAULT 0,
    note VARCHAR(255),
    created_at BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS workspaces (
    id VARCHAR(36) PRIMARY KEY,
    owner_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(160) NOT NULL,
    description VARCHAR(500),
    storage_limit_mb INTEGER NOT NULL DEFAULT 1024,
    storage_used_bytes BIGINT NOT NULL DEFAULT 0,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS collaborations (
    id VARCHAR(36) PRIMARY KEY,
    workspace_id VARCHAR(36),
    document_id VARCHAR(36),
    owner_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    shared_with_username VARCHAR(80) NOT NULL,
    permission VARCHAR(24) NOT NULL DEFAULT 'VIEW',
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL,
    deleted_at BIGINT,
    version BIGINT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS cloud_backups (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    document_id VARCHAR(36) NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL,
    checksum VARCHAR(128),
    content_bytes BYTEA NOT NULL,
    created_at BIGINT NOT NULL,
    updated_at BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS audit_logs (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    actor_username VARCHAR(80) NOT NULL,
    action VARCHAR(80) NOT NULL,
    target_type VARCHAR(64) NOT NULL,
    target_id VARCHAR(64),
    details TEXT,
    created_at BIGINT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_pg_folders_user ON folders(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_pg_docs_user ON documents(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_pg_docs_folder ON documents(folder_id);
CREATE INDEX IF NOT EXISTS idx_pg_tags_user ON tags(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_pg_bookmarks_doc ON bookmarks(document_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_pg_annotations_doc ON annotations(document_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_pg_ops_user ON operation_history(user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_pg_collab_target ON collaborations(shared_with_username);
CREATE INDEX IF NOT EXISTS idx_pg_audit_user ON audit_logs(user_id, created_at);
