FROM node:22-alpine AS builder

WORKDIR /app
COPY package.json ./
COPY src ./src
COPY scripts ./scripts

RUN node scripts/build.js

FROM node:22-alpine AS runner

ENV NODE_ENV=production \
    PORT=3000 \
    APP_ENV=production

WORKDIR /app

RUN addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder /app/dist ./

USER appuser
EXPOSE 3000

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || 3000) + '/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"

CMD ["node", "src/server.js"]
