# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Cluster detection: only "available" if the operator explicitly configured
UCP_CLUSTER_HOSTS. We never assume a cluster exists.
"""
import os


def cluster_available():
    hosts = os.environ.get("UCP_CLUSTER_HOSTS", "").strip()
    return bool(hosts), [h for h in hosts.split(",") if h]
