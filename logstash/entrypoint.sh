#!/bin/bash
# currently not being used, but could be useful for debugging
mkdir -p /var/log/otel
chown -R logstash:logstash /var/log/otel
chmod -R 755 /var/log/otel
