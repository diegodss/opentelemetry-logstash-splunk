FROM ubuntu:22.04

RUN apt-get update && apt-get install -y \
    curl \
    nginx \
    stress

COPY nginx.conf /etc/nginx/nginx.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
