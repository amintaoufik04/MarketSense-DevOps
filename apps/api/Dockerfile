FROM node:22-alpine AS build
WORKDIR /workspace
COPY package.json package-lock.json ./
COPY apps/api/package.json ./apps/api/package.json
COPY apps/web/package.json ./apps/web/package.json
RUN npm ci --workspace @marketsense/api
COPY apps/api ./apps/api
RUN npm run build --workspace @marketsense/api
RUN npm prune --workspace @marketsense/api --omit=dev

FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
COPY --from=build --chown=node:node /workspace/node_modules ./node_modules
COPY --from=build --chown=node:node /workspace/apps/api/dist ./dist
USER 1000:1000
EXPOSE 3000
CMD ["node", "dist/main.js"]
