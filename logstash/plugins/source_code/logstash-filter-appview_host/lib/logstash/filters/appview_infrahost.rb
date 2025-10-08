# Plugin: appview_infrahost
# This plugin will define the following tier3 fields
# =>  @metric_label
# =>  @metric_value
# =>  @metric_unit
# =>  @instance

require "logstash/filters/base"
require "logstash/filters/app_handler_registry"  # ← Add this
require "time"
require "yaml"

# Shared registry for Visualisation App handlers.
# It allows to dynamically register and retrieve handlers for different Visualisation Apps.
# module AppHandlerRegistry
#   @handlers = {}
#   @mutex = Mutex.new
  
#   def self.register_handler(app_name, handler_class)
#     @mutex.synchronize do
#       @handlers[app_name] = handler_class
#       puts "[#{Time.now}] AppHandlerRegistry: Registered handler for #{app_name}"
#     end
#   end
  
#   def self.get_handler(app_name)
#     @mutex.synchronize do
#       @handlers[app_name]
#     end
#   end
  
#   def self.all_handlers
#     @mutex.synchronize do
#       @handlers.dup
#     end
#   end
# end

class LogStash::Filters::AppviewInfrahost < LogStash::Filters::Base
  config_name "appview_infrahost"
    
  def self.app_name
    "inframetrichost"  # This should match the app_name coming from the event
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
      #   f.puts("[#{Time.now}] inframetrichost: Failed to load from #{path}: #{e.message}")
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
      end
    end

    json_event["metric_label"] = metric_name
    json_event["metric_value"] = metric_value
    json_event["metric_unit"] = ""

    # Extracting values available for hostmetrics. For different Visualisation Apps that is where customisation will happen.
    device = fields["device"]
    direction = fields["direction"]
    state = fields["state"]
    cpu = fields["cpu"]
            
    instance = device || direction || state || cpu || "_Total"
    instance = instance.to_s
    
    json_event["instance"] = instance

    original = metric_name

    if @dictionary.key?(metric_name)
      mapping = @dictionary[metric_name]
      json_event["metric_label"] = mapping['name']
      json_event["metric_unit"] = mapping['unit']
    else
      # Fallback - keep metric_name, no unit
      json_event["metric_label"] = metric_name # system.cpu.time
      json_event["metric_unit"] = ""
    end
    
    event.set("[json_event]", json_event)
  end
end