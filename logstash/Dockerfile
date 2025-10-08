
# logstash/Dockerfile
FROM docker.elastic.co/logstash/logstash:8.10.2

# Add H2 JDBC driver (pin a current stable version)
# If you prefer a different version, change the URL accordingly.
RUN mkdir -p /usr/share/logstash/vendor/jar/h2 \
 && curl -L -o /usr/share/logstash/vendor/jar/h2/h2.jar \
    https://repo1.maven.org/maven2/com/h2database/h2/2.2.224/h2-2.2.224.jar


COPY plugins/logstash-filter-app_handler_registry-0.1.0.gem /tmp/
RUN bin/logstash-plugin install /tmp/logstash-filter-app_handler_registry-0.1.0.gem

COPY plugins/logstash-filter-app_filter_router-0.1.0.gem /tmp/
RUN bin/logstash-plugin install /tmp/logstash-filter-app_filter_router-0.1.0.gem

COPY plugins/logstash-filter-appview_infrahost-0.1.0.gem /tmp/
RUN bin/logstash-plugin install /tmp/logstash-filter-appview_infrahost-0.1.0.gem

COPY plugins/logstash-filter-appview_db-0.1.0.gem /tmp/
RUN bin/logstash-plugin install /tmp/logstash-filter-appview_db-0.1.0.gem

# We tried these extensions for protobuf and splunk. But exporter splunk_hec worked better.     
# RUN bin/logstash-plugin install logstash-codec-protobuf
# RUN bin/logstash-plugin install logstash-output-splunkhec

# This was replaced by logs in logstash/logs from the host folder. But can be enabled again
# RUN mkdir -p /var/log/otel && \
#     chown logstash:logstash /var/log/otel && \
#     chmod 755 /var/log/otel

# If we need an entrypoint script, uncomment this section
# COPY entrypoint.sh /usr/local/bin/entrypoint.sh
# RUN chmod +x /usr/local/bin/entrypoint.sh

# ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
# CMD ["logstash"]