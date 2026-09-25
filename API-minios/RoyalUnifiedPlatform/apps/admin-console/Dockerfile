# Copyright © 2026 Devin B. Royal. All Rights Reserved.
FROM node:22-alpine
WORKDIR /app
COPY package.json index.html /app/
COPY src /app/src
RUN npm install && npm run build
EXPOSE 5174
CMD ["npm", "run", "preview"]
# Copyright © 2026 Devin B. Royal. All Rights Reserved.
