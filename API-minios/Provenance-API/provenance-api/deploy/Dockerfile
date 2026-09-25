# Provenance API Dockerfile
# Copyright (c) 2025 Devin B. Royal
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 8080
CMD ["npm", "start"]
