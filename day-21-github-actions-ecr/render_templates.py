#!/usr/bin/env python3
"""Standard-library template renderer for Day 21 policies into tmp/."""

import argparse
import json
import sys
from pathlib import Path


def render_file(src: Path, dst: Path, replacements: dict[str, str]) -> None:
    text = src.read_text(encoding="utf-8")
    for k, v in replacements.items():
        text = text.replace(k, v)
    if "@" in text:
        raise ValueError(f"Unresolved @ placeholder in {src.name}")
    json.loads(text)
    dst.write_text(text, encoding="utf-8")


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--oidc-arn", required=True)
    p.add_argument("--ecr-arn", required=True)
    p.add_argument("--owner", required=True)
    p.add_argument("--repo", required=True)
    p.add_argument("--keep-count", required=True)
    p.add_argument("--out-dir", required=True)
    args = p.parse_args()

    day_dir = Path(__file__).resolve().parent
    pol_dir = day_dir / "policies"
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    repl = {
        "@OIDC_PROVIDER_ARN@": args.oidc_arn,
        "@ECR_REPO_ARN@": args.ecr_arn,
        "@GH_OWNER@": args.owner,
        "@GH_REPO@": args.repo,
        "@KEEP_COUNT@": str(int(args.keep_count)),
    }
    render_file(pol_dir / "oidc-trust-policy.json.template", out_dir / "oidc-trust.json", repl)
    render_file(pol_dir / "ecr-push-policy.json.template", out_dir / "ecr-push.json", repl)
    render_file(pol_dir / "lifecycle-policy.json.template", out_dir / "lifecycle.json", repl)
    return 0


if __name__ == "__main__":
    sys.exit(main())
