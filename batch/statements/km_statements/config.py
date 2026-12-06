import configparser
import os
import re
from dataclasses import dataclass
from pathlib import Path

_ENV = re.compile(r"\$\{([A-Z0-9_]+)\}")


def _expand(value: str) -> str:
    return _ENV.sub(lambda m: os.environ.get(m.group(1), ""), value)


@dataclass(frozen=True)
class Settings:
    landing_dir: Path
    landing_pattern: str
    archive_dir: Path
    gcs_project: str
    gcs_bucket: str
    gcs_prefix: str
    db_dsn: str
    template: str
    merchant_categories: Path


def load_settings(path: str) -> Settings:
    cp = configparser.ConfigParser(interpolation=None)
    if not cp.read(path):
        raise FileNotFoundError(path)
    db = cp["database"]
    dsn = "host={} dbname={} user={} password={}".format(
        _expand(db["host"]), db["name"], db["user"], _expand(db["password"]))
    return Settings(
        landing_dir=Path(cp["landing"]["directory"]),
        landing_pattern=cp["landing"]["pattern"],
        archive_dir=Path(cp["landing"]["archive_directory"]),
        gcs_project=cp["gcs"]["project"],
        gcs_bucket=cp["gcs"]["bucket"],
        gcs_prefix=cp["gcs"]["prefix"],
        db_dsn=dsn,
        template=cp["render"]["template"],
        merchant_categories=Path(cp["render"]["merchant_categories"]),
    )
