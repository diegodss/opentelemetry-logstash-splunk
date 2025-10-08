#!/bin/bash
echo "Installing OpenTelemetry Collector agent..."

# OTEL_VERSION="0.112.0"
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
    collection_interval: ${OTEL_RECEIVER_HOSTMETRICS_COLLECTION_INTERVAL}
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
        value: ${HOSTNAME}
  # Single transform processor that handles ALL receiver identification
  transform/receiver_identification:
    error_mode: ignore
    metric_statements:
      - context: resource
        statements:
          # Identify receiver based on metric name patterns
          - set(resource.attributes["otel.receiver.name"], "hostmetrics")
          # Set telemetry source based on receiver - not being used, but could be useful or repurposed
          - set(attributes["telemetry.source"], "infrastructure")          
          # Set your existing visualisation_app field. Since we are getting different metrics we need to know where to send them. 
          - set(attributes["visualisation_app"], "inframetrichost")
exporters:
  otlphttp/logstash: 
    endpoint: "http://logstash:5044"    
    tls:
      insecure: true
    headers:
      "Content-Type": "application/json"

  splunk_hec: 
    endpoint: "http://logstash:5044"
    tls:
      insecure: true
    headers:
      "Content-Type": "application/json"
    token: "your-logstash-token" # This can be a dummy token, as Logstash doesn't validate it.

  
  debug:
    verbosity: detailed

  otlphttp:
    endpoint: "http://otel-collector:4318"
    tls:
      insecure: true
    headers:
      "Content-Type": "application/x-protobuf"
    # encoding: json  # I did not try this, it's a good idea to do next

extensions:
  health_check:

service:
  extensions: [health_check]
  pipelines:
    metrics:
      receivers: [hostmetrics]
      processors: [resource, transform/receiver_identification, memory_limiter, batch]
      exporters: [otlphttp, debug]
EOF

echo "Starting OpenTelemetry Collector agent..."
/usr/local/bin/otelcol --config=/etc/otel-agent.yaml &

echo "Starting NGINX..."
nginx -g 'daemon off;'