#!/usr/bin/env python3
"""Standard-library CIDR planner for Day 17 (one /24 public subnet)."""

import argparse
import ipaddress
import json
import sys

RFC1918_NETS = (
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.168.0.0/16"),
)


def plan_one_subnet(vpc_cidr: str, existing_cidrs: list[str]) -> dict:
    vpc = ipaddress.ip_network(vpc_cidr.strip(), strict=True)
    if not isinstance(vpc, ipaddress.IPv4Network) or not any(vpc.subnet_of(p) for p in RFC1918_NETS):
        raise ValueError(f"VPC CIDR {vpc} must be IPv4 RFC 1918")
    if vpc.prefixlen > 24:
        raise ValueError(f"VPC CIDR {vpc} must be /24 or larger")
    for raw in existing_cidrs:
        t = raw.strip()
        if t and vpc.overlaps(ipaddress.ip_network(t, strict=True)):
            raise ValueError(f"VPC CIDR {vpc} overlaps {t}")
    subs = list(vpc.subnets(new_prefix=24))
    return {"vpc_cidr": str(vpc), "public_subnet": str(subs[0])}


def run_self_test() -> int:
    res = plan_one_subnet("10.217.0.0/16", ["10.10.0.0/16"])
    assert res["public_subnet"] == "10.217.0.0/24"
    for bad, ex in [("10.217.0.0/16", ["10.217.0.0/24"]), ("203.0.113.0/24", [])]:
        try:
            plan_one_subnet(bad, ex)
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
    print(json.dumps(plan_one_subnet(args.vpc_cidr, existing), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
