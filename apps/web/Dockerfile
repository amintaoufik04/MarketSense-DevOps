FROM node:22-bookworm-slim AS build
WORKDIR /workspace
COPY package.json package-lock.json ./
COPY apps/web/package.json ./apps/web/package.json
COPY apps/api/package.json ./apps/api/package.json
RUN npm ci --workspace @marketsense/web
COPY apps/web ./apps/web
RUN npm run build --workspace @marketsense/web

FROM nginxinc/nginx-unprivileged:1.31-alpine3.24
USER root
RUN apk upgrade --no-cache brotli-libs
USER nginx
COPY --chown=nginx:nginx apps/web/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build --chown=nginx:nginx /workspace/apps/web/dist /usr/share/nginx/html
EXPOSE 8080
