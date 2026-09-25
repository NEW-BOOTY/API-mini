# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""GPU detection via presence of a driver CLI tool. Absence is honestly reported."""
import shutil


def gpu_available():
    return shutil.which("nvidia-smi") is not None or shutil.which("rocm-smi") is not None
