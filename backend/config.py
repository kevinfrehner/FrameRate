"""Load local settings on demand, giving process variables priority."""

import os
from pathlib import Path

from dotenv import dotenv_values

ENV_FILE = Path(__file__).with_name(".env")


def database_options():
    settings = {**dotenv_values(ENV_FILE, interpolate=False), **os.environ}
    required = ("DB_HOST", "DB_NAME", "DB_USER", "DB_PASSWORD")
    missing = [key for key in required if not (settings.get(key) or "").strip()]
    if missing:
        raise ValueError("Missing database settings: " + ", ".join(missing))
    try:
        port = int(settings.get("DB_PORT", "3306"))
        if not 1 <= port <= 65535:
            raise ValueError
    except (TypeError, ValueError):
        raise ValueError("DB_PORT must be an integer from 1 to 65535") from None

    return {
        "host": settings["DB_HOST"],
        "port": port,
        "database": settings["DB_NAME"],
        "user": settings["DB_USER"],
        "password": settings["DB_PASSWORD"],
        "connection_timeout": 5,
        "time_zone": "+00:00",
        "autocommit": False,
    }
