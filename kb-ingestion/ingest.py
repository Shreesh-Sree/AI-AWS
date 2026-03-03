import argparse
import json
from pathlib import Path
from typing import Dict


def build_metadata(path: Path) -> Dict[str, str]:
    name = path.stem.lower()
    state = "ALL"
    if "tamil" in name:
        state = "TamilNadu"
    if "kisan" in name:
        category = "welfare.pm_kisan.payment_delay"
    elif "epfo" in name:
        category = "employment.epfo.claim_status"
    else:
        category = "general.grievance"
    return {"state": state, "category": category, "sourceType": "government_document"}


def main() -> None:
    parser = argparse.ArgumentParser(description="Prepare metadata files for Bedrock KB ingestion.")
    parser.add_argument("--docs-dir", required=True, help="Directory with source docs.")
    parser.add_argument("--out-dir", required=True, help="Directory to write metadata json.")
    args = parser.parse_args()

    docs_dir = Path(args.docs_dir)
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    for doc in docs_dir.glob("*"):
        if not doc.is_file():
            continue
        metadata = build_metadata(doc)
        metadata_path = out_dir / f"{doc.name}.metadata.json"
        metadata_path.write_text(json.dumps(metadata, indent=2), encoding="utf-8")
        print(f"Prepared metadata: {metadata_path}")


if __name__ == "__main__":
    main()
