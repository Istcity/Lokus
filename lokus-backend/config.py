"""Lokus Geo Backend yapılandırması."""

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = "postgresql+asyncpg://lokus:lokus@localhost:5432/lokus_geo"
    use_mock_data: bool = True
    rate_limit_per_minute: int = 30
    cors_origins: str = "*"
    enable_etl_scheduler: bool = False
    app_name: str = "Lokus Geo API"
    app_version: str = "1.0.0"
    tcmb_evds_api_key: str = ""
    admin_api_key: str = ""

    # Apple Push Notification service (APNs)
    push_database_url: str = ""  # Opsiyonel: sadece push token'ları için ayrı kalıcı Postgres URL
    apns_key_id: str = ""
    apns_team_id: str = ""
    apns_bundle_id: str = "com.sinannergiz.lokus"
    apns_private_key: str = ""  # .p8 içerik metni (satır sonları \n olabilir)
    push_token_store_path: str = "data/device_tokens.json"


settings = Settings()
