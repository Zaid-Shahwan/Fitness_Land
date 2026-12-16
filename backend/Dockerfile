FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=production
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY server.js ./
COPY middleware/ middleware/
COPY routes/ routes/
COPY services/ services/
COPY scripts/membership-lifecycle.js scripts/membership-lifecycle.js
USER node
ENV PORT=8080
EXPOSE 8080
CMD ["node", "server.js"]
