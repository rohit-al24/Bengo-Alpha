FROM node:22-bookworm-slim
WORKDIR /opt/bengo/backend
COPY backend/package*.json ./
RUN npm ci --omit=dev && mkdir -p /var/lib/bengo && chown node:node /var/lib/bengo
COPY backend/ ./
COPY app/fonts/ /opt/bengo/app/fonts/
COPY app/build/web/ /opt/bengo/app/build/web/
ENV HOST=0.0.0.0 PORT=8080 DATA_DIR=/var/lib/bengo
VOLUME ["/var/lib/bengo"]
EXPOSE 8080
USER node
CMD ["node","--experimental-sqlite","server.js"]
