FROM ubuntu:22.04

RUN apt-get update && apt-get install -y \
    curl \
    nginx \
    stress

# Install NGINX Prometheus Exporter (native binary, not sidecar)
ENV NGINX_EXPORTER_VERSION=1.1.0
RUN curl -L "https://github.com/nginxinc/nginx-prometheus-exporter/releases/download/v${NGINX_EXPORTER_VERSION}/nginx-prometheus-exporter_${NGINX_EXPORTER_VERSION}_linux_amd64.tar.gz" \
    -o nginx-prometheus-exporter.tar.gz && \
    tar -xzf nginx-prometheus-exporter.tar.gz && \
    mv nginx-prometheus-exporter /usr/local/bin/nginx-prometheus-exporter && \
    chmod +x /usr/local/bin/nginx-prometheus-exporter && \
    rm nginx-prometheus-exporter.tar.gz
COPY nginx.conf /etc/nginx/nginx.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
