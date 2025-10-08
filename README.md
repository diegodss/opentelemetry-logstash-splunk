
## Pre Requisites

- Docker or Podman.  
- Splunk Instance with port 8088 opened for HTTP Event Collector
- Running on MacOS

## Project Structure
```
opentelemery-logstash-splunk/
├── docker-compose.yml
├── logstash: transform and enrich the data for tier3
├── nginx: service to send host metrics
├── otel-collector: collect data to be sent to logstash
├── splunk: Data visualisation (observability_app)

```

## Initial Documentation

The documentation with the initials scope defined for this PoC is in the link below

[Project Documentation](./docs/Project%20Documentation.md)


## Installation 

**Environment Variables**.  
The framework comes with an .env file to define all routes, ports, credentials and general configurations. At first no changes are needed.

**docker-compose.yml**.  
This is the starting point. All services and components for the solution to work are specified as docker containers. 

* otel-collector
* logstash
* splunk-otel
* webapp_hostmetrics (nginx)
* webapp_openmetrics (nginx)

To have the platform up and running execute the command below. 

```
podman-compose up --build
```

![containerlist](docs/images/containerlist.png)

> Since docker may require a business license, podman can be used as an alternative approach. If using Docker, just replace the command `podman` to `docker`

### Usage
To start using the framework and see data flowing into Splunk, go to Splunk microservice where the Visualisation Apps are installed. 

[http://localhost:8000](http://localhost:8000)
Credentials: admin:changeme

> Pro Tip: When accessing Splunk from within the docker environment, the service name should be used instead: http://splunk:8000

Data flowing can also be confirmed through the Splunk Search app by searching the respective application indexes:

```
index=observability_tenant01_index
| sort -_time
| table alert_level, instance, metric_label, metric_unit, metric_value, source_host, minimum_threshold_warning, minimum_threshold_critical, maximum_threshold_warning, maximum_threshold_critical, region, add_info, _time
```
You should see the results as below: 

![Screenshot](docs/images/splunk_results.png)

## How it works

### Basic Architecture Diagram
![architecturediagram](docs/images/architecture-diagram.jpg)

### otel-collector/otel-config.yaml
Defines the configuration for the OpenTelemetry Collector, specifying how telemetry data (logs, metrics, traces) is received, processed, and exported.
This is mapped as a volume to /etc/ folder of otel-collector where all configuration files are stored. 

![otel-config](docs/images/otel-config.png)

A centralised OpenTelemetry Collector architecture where agents send telemetry data to a central collector, which then processes, enriches, and exports application and infrastructure data to the logstash backend is an industry best practice for large-scale, production environments. This approach provides scalability, unified management, and operational flexibility, and is recommended by OpenTelemetry.


#### Receivers

The `hostmetrics` receiver is in charge of sending the infrastructure metrics for this host

```
hostmetrics:
collection_interval: 30s
    scrapers:
        cpu:
        memory:
        disk:
```

This will export metrics like below: 
```
system.cpu.time_user_cpu0
system.disk.io_vda1_read
system.disk.io_vda2_read
system.disk.io_vda3_read
system.disk.io_vda4_read
system.disk.io_vda_read
```

The `otlp` receiver will collect application metrics through the endpoint configured on on `endpoint: "0.0.0.0:4318"`

The `googlecloudmonitoring` receiver is an example of PaaS integration for Google Cloud Plaform. The same can be achieved with receivers from other Cloud Providers such as `awscloudwatch` and `azuremonitor`. The image otel/opentelemetry-collector-contrib:latest is a pre-built, all-inclusive distribution of the OpenTelemetry Collector so all receivers are already installed and ready to be used. 

PaaS environments typically abstract away infrastructure control, which limits direct agent installation. This makes traditional OpenTelemetry agent deployment infeasible. Instead, the receiver approach above can be used. 

OpenMetrics is demonstrated through `prometheus` exporter. 

```
  prometheus:
    config:
      scrape_configs:
        - job_name: 'nginx'
          static_configs:
            - targets: ['localhost:9113']
```

The OpenMetrics prometheus receiver will collect metrics through the endpoint configured on on `endpoint: "0.0.0.0:9113"`.  
OpenMetrics isn't a library you import but rather a specification for how metrics are formatted, a standardized format for exposing and exchanging metrics data. Its purpose is to provide a common, vendor-neutral language for monitoring systems to communicate. It as a common language for monitoring, where different tools can read and understand the same data, no matter which system produced it.

This will export metrics like below: 
```
go_gc_duration_seconds_sum
go_goroutines
go_info
go_memstats_alloc_bytes
go_memstats_frees_total
go_memstats_heap_alloc_bytes
go_memstats_heap_idle_bytes
go_memstats_heap_objects
go_memstats_last_gc_time_seconds
go_memstats_lookups_total
go_memstats_mallocs_total
go_threads
nginx_connections_active
process_open_fds
process_resident_memory_bytes
process_virtual_memory_bytes
process_virtual_memory_max_bytes

```

#### Exporters

splunk_hec is behaving as a http exporter with more formatting options related to Splunk. It was identified that by using http exporter the system would receive default payloads but when changed to splunk_hec the data was transformed to a more familiar format. (e.g. from protobuf to json). this is sending the data to logstash `endpoint: "http://logstash:5044"`

### OpenMetrics and OpenTelemetry formats. 
OpenMetrics serves as a metrics data format, while OpenTelemetry provides the framework for collecting and exporting telemetry data—including metrics, logs, and traces. These tools define how telemetry data is structured and transmitted, but they don't influence the core application logic. Data is typically encoded in formats like Protobuf or JSON, and each integration may use different field names and structures depending on its implementation.

OpenTelemetry can export metrics using OpenMetrics format. So OpenMetrics is used as the output format for metrics collected via OpenTelemetry. OpenTelemetry is the toolset that gathers data, and OpenMetrics is the format that makes metrics readable and shareable across systems.  

What matters most for our purposes is the `fields` property within each event. This is where the actual payload lives, and it's the part that varies across different integrations. Everything else—headers, metadata, and structural elements—is standardized by the format itself. So while OpenMetrics helps ensure consistency in how metrics are represented, our focus should be on interpreting and handling the dynamic content inside `fields`.  

Below is an example of a fields structure to illustrate this point:  

```
 "fields"=> {
  "gcp.resource_type"=>"cloudsql_database", 
  "region"=>"us-central", 
  "database_id"=>"gen-lang-client:database", 
  "project_id"=>"gen-lang-client", 
  "metric_name:cloudsql.googleapis.com/database/cpu/usage_time"=>5.884025430991528
}
 ```

### OpenTelemetry Agents

OpenTelemetry Agents are installed in the hosts to send metrics to the OpenTelemetry Collector. This is done through an `entrypoint.sh` file that can be appended or executed in any client host or cloud virtual machine. 

### Logstash 

**/logstash/pipeline/* .conf**: Used to configure a Logstash pipeline tailored for OpenTelemetry data. It defines the **. input**. , **. filter**. , and **. output**.  stages used to ingest telemetry logs, transform them (e.g., using grok or date filters), and forward them to Splunk.
This is mapped as a volume to /usr/share/logstash/pipeline where all pipeline configuration files are stored. 

Input: Currently listening on port 5044 for all http data. 
Filter: Custom plugins to be built based on each Visualisation Application
Output: Sending data to Splunk using the token and endpoint defined in the environment configuration file. 

More information about how to develop a logstash plugin in the section [Building a new LogStash Plugin](./docs/Building  a new LogStash Plugin.md). 

### Logstash pipelines

The pipeline is segregated as follows. 

```
- pipeline.id: intake
path.config: "pipeline/intake.conf"

- pipeline.id: transformation
path.config: "pipeline/transformation.conf"

- pipeline.id: enrichment
path.config: "pipeline/enrichment.conf"

- pipeline.id: dispatch
path.config: "pipeline/dispatch.conf"
```

Every event collected from otel-collector will go through these 4 steps making the solution easier to maintain. 

Intake: Receive the event and log it. 
Transformation: Define Splunk index, normalise metrics, and define values for metric_label, metric_value, metric_unit and instance
Enrichment: Based on a lookup file and hostname will define the region, minimum_threshold_warning, minimum_threshold_critical, maximum_threshold_warning, maximum_threshold_critical. 
Dispatch: Make sure the payload is in a format that Splunk will accept, and submit the request. 

### Transformation through Plugins

Transformation happens based on the custom plugins available in Logstash. Based on the app_name parameter sent by each host metadata, the event is router to the right transformer filter. More details in the plugin section.

### Enrichment through Lookups

For this PoC a quick lookup was designed to demonstrate how enrichment can be achieved. 

```
source_host,region,minimum_threshold_warning,minimum_threshold_critical,maximum_threshold_warning,maximum_threshold_critical
otel-collector,North America,-2,-1,1,2
webapp_hostmetrics,Europe,-1,0,0,2
```

Enrichment happens in the logstash/pipeline/enrichment.conf. The data from the lookup is loaded in a H2 database for better performance. Based on source_host we can retrieve all other necessary data for enrichment. 
### Server Onboarding
Let's say we want to start monitoring a database server running postgres. For this workflow we will consider this docker environment, however the same concept can be applied to any cloud or on-premise production environment 

1. Add the service to the docker-compose.yaml file
2. Create a folder for the service, add a Dockerfile and entrypoint.sh file. 
3. Use the following entrypoint.sh as a starting point. This can be used in Cloud Init or any other way where cloud providers allow us to run a script at the initialisation of the virtual machine.
4. Restart the platform with the docker-compose.yml file. 
5. The data start to flow to Splunk with the new server data. 

> In summary, for a production environment we only need to attach the `entrypoint.sh` file mentioned above.

### Server onboarding - Platform as a service PAAS
Since agents cannot be installed as explained here, the requirement for the integration is to have Cloud Monitoring tools with API and service account configured to consume metrics data. Next it's quite straightforward, only needing to install the receiver in the main otel-collector component so that it will start consuming the APIs and forwarding the data to Logstash out of the box. Please see above the `googlecloudmonitoring` receiver for reference.

##### Setting up a Cloud Service (database)
1. Enable Cloud Monitoring for the Cloud SQL PostgreSQL instance in GCP.  
2. Create and configure a service account with appropriate monitoring and SQL viewer roles.  
3. Configure the Collector to pull metrics from Cloud Monitoring.  
4. Export metrics from the Collector to Logstash.  
5. Enrich and transform metrics in Logstash.  
6. Forward enriched metrics from Logstash to Splunk.

## Plugin Architecture

Plugins can be used to make the solution scalable and easy to maintain. Every Visualisation App will require a specific plugin. 

This platform comes with 4 plugins: 

**logstash-filter-app_handler_registry-0.1.0.gem**  
This plugin is a shared handler registry so that the router can see all the app plugins

**logstash-filter-app_filter_router-0.1.0.gem**. 
This filter is in charge of routing the request to different Visualisation Apps. Based on the app_name it will identify which plugin should be used for the data transformation. 

**logstash-filter-appview_infrahost-0.1.0.gem**. 
This is the plugin that will apply the filters for the specific metrics of inframetrichost (cpu, disk, memory)

**logstash-filter-appview_db-0.1.0.gem** 
This filter was added to show how a second app would be added to the platform. The only difference is the implementation of the filter method, which handles a different structure of metrics. 

By using this architecture we shouldn't touch the logstash code base. This is the implementation of the plugin

![Screenshot](docs/images/app_filter_router.png)

In the /etc/otel-agent.yaml for each server that we are onboarding, we need to define the value of the visualisation_app variable

```
transform/receiver_identification:
metric_statements:
- context: resource
statements:
- set(attributes["visualisation_app"], "inframetrichost")
```

>In the next version we need to consider an approach that will conditionally change this value based on the receiver (db, infra, app) as one host might ingest data to different Visualisation Apps.

In summary for every new app, we would have to perform the steps below
1. Create the plugin code base based off the logstash archetype. 
2. Customise the event data extraction based on the specific metrics
3. Build the plugin with gem build command
4. Add the plugin to the logstash entrypoint.sh. This can be done through CI/CD (/nginx/entrypoint.sh)
5. Restart logstash
6. Make sure the hosts are sending visualisation_app with the metrics payload
7. No need to change logstash code base

More information: [Building a new LogStash Plugin](./docs/Building  a new LogStash Plugin.md)

## Multitenancy
The system is considering multitenancy. The implementation is similar to how app_name is being used, but instead we should send the value of the tenant variable. This information can come from the host metadata or from the logstash lookup. The tenant field is currently hardcoded in the transformation.conf layer but it could be easily moved to the enrichment.conf layer where it can be retrieved based on the source_host configuration

## Development 

### Logs 
For development purposes it's best to have the loogstash log leves defined as detailed. However, this throw too much information in the output. To make it easier to understand the data workflow, we can enable logs to be visible in the host machine. 

Make sure the logstash/logs folder has the right writing permissions: 
Add code snippet as below where you want to see any given output. 
```
payload = event.get("json_event") || {}
File.open("/usr/share/logstash/logs/event.log", "a") do |f|
  f.puts "[#{Time.now}] #{payload.to_hash.inspect}"
end
```

### Useful commands
When changes are made to many services and files it's best to restart the complete platform
```
podman-compose down && podman-compose up -d --build
```

When theres'a disk allocation error it's best to restart the podman machine. 
```
podman machine stop && podman machine start 
```

When changes are made to logstash, or new plugins are deployed, it's best to build the container again
```
podman stop logstash && podman rm logstash && podman-compose build logstash && podman-compose up -d logstash
```

When changes are made to otel-config.yaml
```
podman cp ./otel-collector/otel-config.yaml otel-collector:/etc/otel-config.yaml && podman restart otel-collector
```

Changes made to any pipeline file /logstash/pipeline/*.conf (it will not require logstash restart or transfer of files. Since the volume is mapped to the host, all changes are applied as soon as the code is saved. 

### Plugin Changes
Plugin changes should be done in logstash/plugins/source_code/logstash-filter-appview_infrahost.

After a change is made, run the commands: 
```
cd logstash/plugins/source_code/logstash-filter-appview_infrahost
gem build logstash-filter-appview_infrahost.gemspec
mv logstash-filter-appview_infrahost-0.1.0.gem ../../

# For fixed plugins
gem build logstash-filter-app_filter_router.gemspec
mv logstash-filter-app_filter_router-0.1.0.gem ../../

gem build logstash-filter-app_handler_registry.gemspec
mv logstash-filter-app_handler_registry-0.1.0.gem ../../
```

You will need to build logstash again for the new plugin to be installed. See the command above in the section "When changes are made to logstash"

### Other Useful Commands

Check if data is flowing to the Custom app index
```
index=observability_tenant01_index 
| table alert_level, instance, metric_label, metric_unit, metric_value, source_host, minimum_threshold_warning, minimum_threshold_critical, maximum_threshold_warning, maximum_threshold_critical, region, add_info
| sort - _time
```

Check which metrics we are getting ingested
```
index="observability_tenant01_index " | stats count by metric_label
```

### Debugging 

When using prometheus exporter we can visualize what's available for Logstash
http://localhost:9100/metrics

Logs for every event
event.log and plugins.log is currently being populated with the events received. This is only to demonstrate how this can be used to help development as the logstash logs can be quite overwhealming. Find in the project the code snippets writting to this file and comment it out. 

## Known Issues

* Every time we restart new metrics are collected from hostmetrics receiver. Sometimes we have all metrics, sometimes just CPU and so on.
* Enable SSL certificate for Splunk. This needs to be done every time Splunk is restarted. 
* app_index_mappings.yml: The app is intentionally adding to the same index regarless of the app just to illustrate data ingesting.
* It can be changed in mappings/app_index_mappings.yml. This needs to be decoupled from the logstash app. It should follow the same standard as the data enrichment layer. 
* TODO: The code is marked with a few todo tags which can be searched and actioned.