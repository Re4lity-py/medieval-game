# Relais du jeu en ligne (server/relay.js) : ce Dockerfile à la racine permet à Fly.io (fly launch) de le construire
# depuis le dépôt. Pour construire depuis le dossier server/ : docker build server
FROM node:22-alpine
WORKDIR /app
COPY server/package.json server/package-lock.json ./
RUN npm ci --omit=dev
COPY server/relay.js ./
ENV PORT=8080
EXPOSE 8080
USER node
CMD ["node", "relay.js"]
