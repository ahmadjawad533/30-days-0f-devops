#!/usr/bin/env python3
"""Standard-library CIDR planner for Day 14 VPC lab."""

import argparse
import ipaddress
import json
import sys


RFC1918_NETS = (
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.168.0.0/16"),
)


def is_rfc1918(net: ipaddress.IPv4Network) -> bool:
    return any(net.subnet_of(priv) for priv in RFC1918_NETS)


def plan_subnets(vpc_cidr: str, existing_cidrs: list[str]) -> dict:
    try:
        vpc = ipaddress.ip_network(vpc_cidr.strip(), strict=True)
    except ValueError as exc:
        raise ValueError(f"Invalid VPC CIDR '{vpc_cidr}': {exc}") from exc

    if not isinstance(vpc, ipaddress.IPv4Network):
        raise ValueError("VPC CIDR must be IPv4")

    if not is_rfc1918(vpc):
        raise ValueError(f"VPC CIDR {vpc} must be within RFC 1918 private ranges")

    if vpc.prefixlen > 22:
        raise ValueError(f"VPC CIDR {vpc} must be /22 or larger to hold four /24 subnets")

    for raw in existing_cidrs:
        token = raw.strip()
        if not token:
            continue
        other = ipaddress.ip_network(token, strict=True)
        if vpc.overlaps(other):
            raise ValueError(f"VPC CIDR {vpc} overlaps existing CIDR {other}")

    subnets = list(vpc.subnets(new_prefix=24))[:4]
    return {
        "vpc_cidr": str(vpc),
        "public_a": str(subnets[0]),
        "public_b": str(subnets[1]),
        "private_a": str(subnets[2]),
        "private_b": str(subnets[3]),
    }


def run_self_test() -> int:
    # Uses RFC 1918 & RFC 5737 documentation ranges only
    plan = plan_subnets("10.200.0.0/16", ["10.10.0.0/16"])
    assert plan["public_a"] == "10.200.0.0/24"
    assert plan["private_b"] == "10.200.3.0/24"

    for bad_cidr, existing in [
        ("10.200.0.0/16", ["10.200.1.0/24"]),
        ("203.0.113.0/24", []),
        ("10.200.0.0/24", []),
    ]:
        try:
            plan_subnets(bad_cidr, existing)
            print(f"FAIL self-test: {bad_cidr} should have been rejected", file=sys.stderr)
            return 1
        except ValueError:
            pass

    print("PASS cidr_plan.py self-test (valid RFC 1918 planned, overlap/public/small rejected)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Plan 4 /24 subnets inside an RFC 1918 VPC CIDR.")
    parser.add_argument("--vpc-cidr", help="VPC IPv4 CIDR (e.g. 10.200.0.0/16)")
    parser.add_argument("--existing-cidrs-stdin", action="store_true", help="Read existing CIDRs from stdin")
    parser.add_argument("--self-test", action="store_true", help="Run built-in self-test")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()

    if not args.vpc_cidr:
        parser.error("--vpc-cidr is required unless --self-test is used")

    existing = sys.stdin.read().split() if args.existing_cidrs_stdin else []
    try:
        result = plan_subnets(args.vpc_cidr, existing)
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
