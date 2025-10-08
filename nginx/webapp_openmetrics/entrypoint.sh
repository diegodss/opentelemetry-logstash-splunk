#!/bin/bash
echo "Installing OpenTelemetry Collector agent..."

OTEL_VERSION="0.135.0"

curl -L "https://github.com/open-telemetry/opentelemetry-collector-releases/releases/download/v${OTEL_VERSION}/otelcol-contrib_${OTEL_VERSION}_linux_amd64.tar.gz" -o otelcol-contrib.tar.gz
tar -xzf otelcol-contrib.tar.gz
mv otelcol-contrib /usr/local/bin/otelcol
chmod +x /usr/local/bin/otelcol
rm otelcol-contrib.tar.gz

echo "OpenTelemetry Collector installed successfully!"
echo "Creating configuration file..."

cat <<EOF > /etc/otel-agent.yaml
receivers:
  hostmetrics:
    collection_interval: \${OTEL_RECEIVER_HOSTMETRICS_COLLECTION_INTERVAL}
    scrapers:
      cpu:
        metrics:
          system.cpu.time:
            enabled: true
          system.cpu.utilization:
            enabled: true
      memory:
        metrics:
          system.memory.usage:
            enabled: true
          system.memory.utilization:
            enabled: true
      disk:
        metrics:
          system.disk.io:
            enabled: true
          system.disk.operations:
            enabled: true
          system.disk.operation_time:
            enabled: true
          system.disk.pending_operations:
            enabled: true
      filesystem:
        metrics:
          system.filesystem.usage:
            enabled: true
          system.filesystem.utilization:
            enabled: true

  prometheus:
    config:
      scrape_configs:
        - job_name: 'nginx'
          static_configs:
            - targets: ['localhost:9113']
processors:
  batch:
  memory_limiter:
    check_interval: 5s
    limit_mib: 400
    spike_limit_mib: 100
  resource:
    attributes:
      - key: hostname
        action: insert
        value: \${HOSTNAME}
  transform/receiver_identification:
    error_mode: ignore
    metric_statements:
      - context: resource
        statements:
          - set(resource.attributes["otel.receiver.name"], "hostmetrics")
          - set(attributes["telemetry.source"], "infrastructure")
          - set(attributes["visualisation_app"], "inframetrichost")

exporters:
  splunk_hec:
    endpoint: "http://logstash:5044"
    tls:
      insecure: true
    headers:
      "Content-Type": "application/json"
    token: "your-logstash-token"

  otlphttp:
    endpoint: "http://otel-collector:4318"
    tls:
      insecure: true
    headers:
      "Content-Type": "application/x-protobuf"
    # encoding: json  # I did not try this, it's a good idea to do next

  debug:
    verbosity: detailed

service:
  pipelines:
    metrics:
      receivers: [hostmetrics, prometheus]
      processors: [resource, transform/receiver_identification, memory_limiter, batch]
      exporters: [otlphttp, debug]
EOF

echo "Starting NGINX..."
nginx

echo "Starting NGINX Prometheus Exporter..."
/usr/local/bin/nginx-prometheus-exporter \
  --nginx.scrape-uri=http://localhost/stub_status \
  --web.listen-address=:9113 &

echo "Starting OpenTelemetry Collector agent..."
/usr/local/bin/otelcol --config=/etc/otel-agent.yaml &

wait -n
