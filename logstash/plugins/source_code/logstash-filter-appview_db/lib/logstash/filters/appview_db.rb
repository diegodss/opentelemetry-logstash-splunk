# Plugin: appview_db
# This plugin will define the following tier3 fields
# =>  @metric_label
# =>  @metric_value
# =>  @metric_unit
# =>  @instance
# =>  @source_host
# =>  @add_info

require "logstash/filters/base"
require "logstash/filters/app_handler_registry"  # ← Add this
require "time"
require "yaml"

class LogStash::Filters::AppviewDb < LogStash::Filters::Base
  config_name "appview_db"
    
  def self.app_name
    "dbmetric"  # This should match the app_name coming from the event
  end

  # Register this handler when the class is loaded
  AppHandlerRegistry.register_handler(app_name, self)

  public
  def register
    @dictionary = {}            
    path = File.expand_path("metric_mappings.yml", __dir__)
    begin
      if File.exist?(path)
        @dictionary = YAML.load_file(path) || {}
      end
    rescue => e
      # File.open("/usr/share/logstash/logs/plugins.log", "a") do |f|
      #   f.puts("[#{Time.now}] dbmetric: Failed to load from #{path}: #{e.message}")
      # end
    end
  end

  public
  def filter(event)
    
    fields = event.get("fields") || {}
    json_event = event.get("json_event") || {}

    # Extract from the following format: "metric_name:system.cpu.time"=>10.15
    metric_name = "unknown_metric"
    metric_value = "0"
    
    # Extract metric name and value from fields
    fields.each do |key, value|
      if key.start_with?("metric_name:")
        metric_name = key.split(":", 2)[1] || "unknown_metric"
        metric_value = value.to_s
        break
      end
    end

    json_event["metric_label"] = metric_name
    json_event["metric_value"] = metric_value
    json_event["metric_unit"] = ""

    File.open("/usr/share/logstash/logs/fields.log", "a") do |f|
      f.puts "[#{Time.now}] #{fields.to_hash.inspect}" 
    end
    
    # Handle GCP-specific fields
    if fields["gcp.resource_type"] #cloudsql_database
      # For GCP resources, use database_id as hostname if available
      hostname = fields["database_id"] #|| fields["hostname"] || "unknown_host"
      
      # Build additional info string
      add_info_parts = []
      add_info_parts << "project_id: #{fields['project_id']}" if fields["project_id"]
      add_info_parts << "region: #{fields['region']}" if fields["region"]
      
      json_event["source_host"] = hostname
      json_event["hostname"] = hostname
      
      json_event["add_info"] = add_info_parts.join(", ")
      
      # Set instance to hostname for GCP resources, not really correct
      json_event["instance"] = hostname
    end

    # Dictionary lookup remains the same
    if @dictionary.key?(metric_name)
      mapping = @dictionary[metric_name]
      json_event["metric_label"] = mapping['name']
      json_event["metric_unit"] = mapping['unit']
    else
      # Fallback - keep metric_name, no unit
      json_event["metric_label"] = metric_name
      json_event["metric_unit"] = ""
    end
    
    event.set("[json_event]", json_event)
  end
end