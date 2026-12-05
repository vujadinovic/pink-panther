"""Settings: server/.env (python-dotenv) and the environment; the environment wins."""

import os
from collections.abc import Mapping
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import dotenv_values

SERVER_DIR = Path(__file__).resolve().parent.parent
ENV_FILE = SERVER_DIR / ".env"

MODE_FAKE = "fake"
MODE_PAYTEN = "payten"


class ConfigError(Exception):
    """The settings cannot be used. The message names settings, never their values."""


@dataclass(frozen=True)
class Settings:
    pay_mode: str = MODE_FAKE
    public_base_url: str = "http://127.0.0.1:8765"
    db_path: Path = SERVER_DIR / "data" / "payments.db"
    order_ttl_minutes: int = 60
    payten_api_url: str = ""
    payten_hpp_url: str = ""
    payten_merchant: str = field(default="", repr=False)
    payten_merchant_user: str = field(default="", repr=False)
    payten_merchant_password: str = field(default="", repr=False)
    payten_secret_key: str = field(default="", repr=False)

    def validate(self) -> None:
        if self.pay_mode not in (MODE_FAKE, MODE_PAYTEN):
            raise ConfigError("PAY_MODE must be 'fake' or 'payten'.")
        if self.pay_mode != MODE_PAYTEN:
            return
        required = {
            "PAYTEN_API_URL": self.payten_api_url,
            "PAYTEN_HPP_URL": self.payten_hpp_url,
            "PAYTEN_MERCHANT": self.payten_merchant,
            "PAYTEN_MERCHANT_USER": self.payten_merchant_user,
            "PAYTEN_MERCHANT_PASSWORD": self.payten_merchant_password,
        }
        missing = [name for name, value in required.items() if not value]
        if missing:
            raise ConfigError(
                "PAY_MODE=payten needs these settings (server/.env or environment): " + ", ".join(missing)
            )


def load_settings(env: Mapping[str, str] | None = None) -> Settings:
    """Build Settings from `env`, or (when None) from server/.env plus the process environment."""
    if env is None:
        merged = {k: v for k, v in dotenv_values(ENV_FILE, interpolate=False).items() if v is not None}
        merged.update(os.environ)
        env = merged

    def get(name: str, default: str = "") -> str:
        return env.get(name, "").strip() or default

    defaults = Settings()
    db_path = Path(get("DB_PATH", "data/payments.db"))
    if not db_path.is_absolute():
        db_path = SERVER_DIR / db_path
    try:
        ttl = int(get("ORDER_TTL_MINUTES", str(defaults.order_ttl_minutes)))
    except ValueError:
        raise ConfigError("ORDER_TTL_MINUTES must be a whole number.") from None

    return Settings(
        pay_mode=get("PAY_MODE", defaults.pay_mode).lower(),
        public_base_url=get("PUBLIC_BASE_URL", defaults.public_base_url).rstrip("/"),
        db_path=db_path,
        order_ttl_minutes=ttl,
        payten_api_url=get("PAYTEN_API_URL"),
        payten_hpp_url=get("PAYTEN_HPP_URL"),
        payten_merchant=get("PAYTEN_MERCHANT"),
        payten_merchant_user=get("PAYTEN_MERCHANT_USER"),
        payten_merchant_password=get("PAYTEN_MERCHANT_PASSWORD"),
        payten_secret_key=get("PAYTEN_SECRET_KEY"),
    )
