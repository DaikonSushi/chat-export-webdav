FROM docker.io/library/alpine:3.20

RUN sed -i 's/dl-cdn.alpinelinux.org/mirrors.ustc.edu.cn/g' /etc/apk/repositories

RUN apk add --no-cache \
    nginx \
    apache2-utils \
    git \
    bash \
    coreutils \
    grep \
    dcron \
    nginx-mod-http-dav-ext

# Create directories
RUN mkdir -p /data/chat-inbox /data/chat-archive /data/chat-repo /opt/chat-export \
    && chown nginx:nginx /data/chat-inbox /data/chat-archive

# Copy nginx config
COPY server/nginx-webdav.conf /etc/nginx/conf.d/default.conf

# Copy scripts
COPY server/dedup-archive.sh /opt/chat-export/dedup-archive.sh
COPY server/sync-to-github.sh /opt/chat-export/sync-to-github.sh
COPY server/entrypoint.sh /entrypoint.sh
RUN chmod +x /opt/chat-export/*.sh /entrypoint.sh

# Crontab
COPY server/crontab /var/spool/cron/crontabs/root
RUN chmod 600 /var/spool/cron/crontabs/root

EXPOSE 80

VOLUME ["/data"]

ENTRYPOINT ["/entrypoint.sh"]
