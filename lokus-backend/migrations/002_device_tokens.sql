-- APNs cihaz tokenları tablosu
CREATE TABLE IF NOT EXISTS device_tokens (
    token VARCHAR(200) PRIMARY KEY,
    environment VARCHAR(20) NOT NULL DEFAULT 'production',
    app_version VARCHAR(32),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_device_tokens_env ON device_tokens (environment);
