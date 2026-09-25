# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Enumerates real backend availability."""
from .local import cpu_count
from .gpu import gpu_available
from .cluster import cluster_available


def available_backends():
    backends = [{"name": "local_cpu", "available": True, "detail": {"cpu_count": cpu_count()}}]
    has_gpu = gpu_available()
    backends.append({"name": "gpu", "available": has_gpu, "detail": {"detected_via": "driver_cli_present" if has_gpu else "not_detected"}})
    has_cluster, hosts = cluster_available()
    backends.append({"name": "cluster", "available": has_cluster, "detail": {"hosts": hosts}})
    return backends
