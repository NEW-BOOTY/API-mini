# Copyright © 2026 Devin B. Royal. All Rights Reserved.
FROM nginx:1.27-alpine
ARG APP_DIR=apps/web-dashboard
COPY ${APP_DIR}/ /usr/share/nginx/html/
EXPOSE 80
# Copyright © 2026 Devin B. Royal. All Rights Reserved.
