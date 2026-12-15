# Tokyo Neon relay - tiny Node.js WebSocket server (no game logic, just rooms + message forwarding)
FROM node:20-alpine
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY relay.js ./
ENV PORT=8080
EXPOSE 8080
USER node
CMD ["node","relay.js"]
