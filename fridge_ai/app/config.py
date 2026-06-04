from functools import lru_cache
from pathlib import Path
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    openai_api_key: str = Field(default="", alias="OPENAI_API_KEY")
    openai_model: str = Field(default="gpt-5.5", alias="OPENAI_MODEL")
    db_path: Path = Field(default=Path("./data/fridge.db"), alias="FRIDGE_DB_PATH")
    image_dir: Path = Field(default=Path("./data/images"), alias="FRIDGE_IMAGE_DIR")
    document_dir: Path = Field(default=Path("./data/documents"), alias="FRIDGE_DOCUMENT_DIR")
    camera_index: int = Field(default=0, alias="FRIDGE_CAMERA_INDEX")
    auto_scan_interval_minutes: int = Field(default=60, alias="AUTO_SCAN_INTERVAL_MINUTES")
    host: str = Field(default="0.0.0.0", alias="FRIDGE_HOST")
    port: int = Field(default=8000, alias="FRIDGE_PORT")

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8")


@lru_cache
def get_settings() -> Settings:
    settings = Settings()
    settings.db_path.parent.mkdir(parents=True, exist_ok=True)
    settings.image_dir.mkdir(parents=True, exist_ok=True)
    settings.document_dir.mkdir(parents=True, exist_ok=True)
    return settings
