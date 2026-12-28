#!/usr/bin/env python3
"""Standard-library CIDR planner for Day 18 (2 public + 2 private /24 subnets)."""

import argparse
import ipaddress
import json
import sys

RFC1918_NETS = (
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.168.0.0/16"),
)


def plan_subnets(vpc_cidr: str, existing_cidrs: list[str]) -> dict:
    vpc = ipaddress.ip_network(vpc_cidr.strip(), strict=True)
    if not isinstance(vpc, ipaddress.IPv4Network) or not any(vpc.subnet_of(p) for p in RFC1918_NETS):
        raise ValueError(f"VPC CIDR {vpc} must be IPv4 RFC 1918")
    if vpc.prefixlen > 22:
        raise ValueError(f"VPC CIDR {vpc} must be /22 or larger")
    for raw in existing_cidrs:
        t = raw.strip()
        if t and vpc.overlaps(ipaddress.ip_network(t, strict=True)):
            raise ValueError(f"VPC CIDR {vpc} overlaps {t}")
    subs = list(vpc.subnets(new_prefix=24))[:4]
    return {
        "vpc_cidr": str(vpc),
        "public_a": str(subs[0]),
        "public_b": str(subs[1]),
        "private_a": str(subs[2]),
        "private_b": str(subs[3]),
    }


def run_self_test() -> int:
    res = plan_subnets("10.218.0.0/16", ["10.10.0.0/16"])
    assert res["public_a"] == "10.218.0.0/24"
    assert res["private_b"] == "10.218.3.0/24"
    try:
        plan_subnets("203.0.113.0/24", [])
        return 1
    except ValueError:
        pass
    print("PASS cidr_plan.py self-test")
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
    print(json.dumps(plan_subnets(args.vpc_cidr, existing), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
