#!/bin/sh
# currently not being used, but could be useful for debugging
mkdir -p /var/log/otel
touch /var/log/otel/collector_output.json
exec /otelcontribcol "$@"