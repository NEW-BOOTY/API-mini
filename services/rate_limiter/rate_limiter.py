# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

#!/usr/bin/env python3
# Adaptive Rate Limiter with exponential backoff and jitter

import time
import random
from collections import deque
from typing import Dict, Callable

class AdaptiveRateLimiter:
    """Adaptive rate limiter for API clients with dynamic backoff."""
    
    def __init__(self, base_rate: float = 1.0, max_backoff: float = 60.0):
        self.base_rate = base_rate
        self.max_backoff = max_backoff
        self.failure_history: deque = deque(maxlen=20)
        self.current_backoff = 1.0
        self.last_call = 0.0
    
    def call(self, func: Callable, *args, **kwargs):
        """Execute function with rate limiting and backoff."""
        now = time.time()
        
        # Enforce rate
        if now - self.last_call < (1.0 / self.base_rate):
            time.sleep(1.0 / self.base_rate - (now - self.last_call))
        
        try:
            result = func(*args, **kwargs)
            self.failure_history.append(0)  # success
            self.current_backoff = max(1.0, self.current_backoff * 0.8)
            self.last_call = time.time()
            return result
        except Exception as e:
            self.failure_history.append(1)  # failure
            failure_rate = sum(self.failure_history) / len(self.failure_history)
            self.current_backoff = min(self.max_backoff, self.current_backoff * (1.5 + failure_rate))
            jitter = random.uniform(0, 0.1 * self.current_backoff)
            time.sleep(self.current_backoff + jitter)
            self.last_call = time.time()
            raise

def example_usage():
    limiter = AdaptiveRateLimiter(base_rate=5.0)
    def mock_api():
        if random.random() < 0.1:
            raise ConnectionError("API timeout")
        return "success"
    
    for i in range(10):
        try:
            print(f"Call {i+1}: {limiter.call(mock_api)}")
        except Exception as e:
            print(f"Call {i+1} failed: {e}")

if __name__ == "__main__":
    example_usage()
# End of file. © 2026 Devin B. Royal. All rights reserved.
