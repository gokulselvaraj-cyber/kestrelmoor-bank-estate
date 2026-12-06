import csv
from pathlib import Path


def load_categories(path: Path) -> dict[str, str]:
    # Map a 4-digit merchant category code to the label printed on the statement.
    categories: dict[str, str] = {}
    with path.open(newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            categories[row["mcc"].strip()] = row["label"].strip()
    return categories


def label_for(categories: dict[str, str], mcc: str) -> str:
    return categories.get(mcc, "Other")
