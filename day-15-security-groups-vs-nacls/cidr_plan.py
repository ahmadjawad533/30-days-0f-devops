#!/usr/bin/env python3
"""Standard-library CIDR planner for Day 15 (two /24 subnets)."""

import argparse
import ipaddress
import json
import sys

RFC1918_NETS = (
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.168.0.0/16"),
)


def plan_two_subnets(vpc_cidr: str, existing_cidrs: list[str]) -> dict:
    try:
        vpc = ipaddress.ip_network(vpc_cidr.strip(), strict=True)
    except ValueError as exc:
        raise ValueError(f"Invalid VPC CIDR '{vpc_cidr}': {exc}") from exc

    if not isinstance(vpc, ipaddress.IPv4Network) or not any(vpc.subnet_of(p) for p in RFC1918_NETS):
        raise ValueError(f"VPC CIDR {vpc} must be IPv4 RFC 1918")

    if vpc.prefixlen > 23:
        raise ValueError(f"VPC CIDR {vpc} must be /23 or larger for two /24 subnets")

    for raw in existing_cidrs:
        token = raw.strip()
        if not token:
            continue
        other = ipaddress.ip_network(token, strict=True)
        if vpc.overlaps(other):
            raise ValueError(f"VPC CIDR {vpc} overlaps {other}")

    subs = list(vpc.subnets(new_prefix=24))[:2]
    return {
        "vpc_cidr": str(vpc),
        "client_public": str(subs[0]),
        "server_private": str(subs[1]),
    }


def run_self_test() -> int:
    plan = plan_two_subnets("10.215.0.0/16", ["10.10.0.0/16"])
    assert plan["client_public"] == "10.215.0.0/24"
    assert plan["server_private"] == "10.215.1.0/24"

    for bad, ex in [("10.215.0.0/16", ["10.215.0.0/24"]), ("203.0.113.0/24", []), ("10.215.0.0/24", [])]:
        try:
            plan_two_subnets(bad, ex)
            return 1
        except ValueError:
            pass
    print("PASS cidr_plan.py self-test (two /24 subnets planned, invalid/overlapping rejected)")
    return 0


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--vpc-cidr")
    p.add_argument("--existing-cidrs-stdin", action="store_true")
    p.add_argument("--self-test", action="store_true")
    args = p.parse_args()
    if args.self_test:
        return run_self_test()
    if not args.vpc_cidr:
        p.error("--vpc-cidr required")
    existing = sys.stdin.read().split() if args.existing_cidrs_stdin else []
    try:
        print(json.dumps(plan_two_subnets(args.vpc_cidr, existing), indent=2))
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
