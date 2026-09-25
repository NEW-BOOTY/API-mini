<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
# Docker Assets

This directory documents Docker build conventions for RoyalUnifiedPlatform. Service and app Dockerfiles live with their build contexts so CI and Compose can build with least surprise.

Images use non-root or constrained runtime defaults where supported, avoid committed secrets, and receive all sensitive configuration through environment variables or platform secret managers.
<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
