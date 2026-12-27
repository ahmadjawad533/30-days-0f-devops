#!/usr/bin/env python3
"""Standard-library S3 version/delete-marker batcher for ONE bucket (max 1000 per DeleteObjects call)."""

import argparse
import json
import sys


MAX_BATCH = 1000


def build_batches(data: dict, batch_size: int = MAX_BATCH) -> list[dict]:
    if batch_size < 1 or batch_size > MAX_BATCH:
        raise ValueError(f"batch_size must be between 1 and {MAX_BATCH}")

    items = []
    for entry in data.get("Versions", []) + data.get("DeleteMarkers", []):
        obj = {"Key": entry["Key"]}
        if "VersionId" in entry and entry["VersionId"]:
            obj["VersionId"] = entry["VersionId"]
        items.append(obj)

    batches = []
    for i in range(0, len(items), batch_size):
        batches.append({"Objects": items[i : i + batch_size], "Quiet": True})
    return batches


def run_self_test() -> int:
    synthetic = {
        "Versions": [{"Key": f"k/{i}", "VersionId": f"v{i}"} for i in range(1002)],
        "DeleteMarkers": [{"Key": "k/del", "VersionId": "dm1"}],
    }
    batches = build_batches(synthetic)
    assert len(batches) == 2, f"Expected 2 batches, got {len(batches)}"
    assert len(batches[0]["Objects"]) == 1000
    assert len(batches[1]["Objects"]) == 3
    assert batches[1]["Quiet"] is True
    print("PASS delete_versions.py self-test (1003 items -> 2 batches of 1000 and 3)")
    return 0


def main() -> int:
    p = argparse.ArgumentParser(description="Emit JSON DeleteObjects batches (one per line) for ONE bucket.")
    p.add_argument("--bucket", help="Target bucket name (must start with lab16-)")
    p.add_argument("--self-test", action="store_true")
    args = p.parse_args()

    if args.self_test:
        return run_self_test()

    if not args.bucket or not args.bucket.startswith("lab16-"):
        print("Error: --bucket is required and must start with lab16-", file=sys.stderr)
        return 1

    data = json.load(sys.stdin)
    for batch in build_batches(data):
        print(json.dumps(batch))
    return 0


if __name__ == "__main__":
    sys.exit(main())
