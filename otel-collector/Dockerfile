FROM otel/opentelemetry-collector-contrib:latest

COPY entrypoint.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["--config=/etc/otel-config.yaml"]