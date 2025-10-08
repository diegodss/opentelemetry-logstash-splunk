require "logstash/filters/base"
require "logstash/filters/app_handler_registry"
require "time"

class LogStash::Filters::AppFilterRouter < LogStash::Filters::Base
  config_name "app_filter_router"
  config :app_field, :validate => :string, :default => "app_name"
  config :handler_env_var, :validate => :string, :default => "APP_HANDLERS"

  def register
    @handler_instances = {}
    
    handlers_to_load = get_handlers_list
    
    handlers_to_load.each do |handler_name|
      begin
        require "logstash/filters/#{handler_name}"        
      rescue LoadError => e
        @logger.warn("Could not load handler #{handler_name}: #{e.message}")
      rescue => e
        @logger.error("Error loading handler #{handler_name}: #{e.message}")
      end
    end
    
    # Create instances of all registered handlers (appview plugins)
    AppHandlerRegistry.all_handlers.each do |app_name, handler_class|
      begin        
        handler = handler_class.new({})
        handler.register if handler.respond_to?(:register)
        @handler_instances[app_name] = handler
      rescue => e
        @logger.error("Failed to create handler instance for #{app_name}: #{e.message}")
      end
    end
    
    File.open("/usr/share/logstash/logs/plugins.log", "a") do |f|
      f.puts "[#{Time.now}] ROUTER REGISTRATION COMPLETED"
      f.puts "[#{Time.now}] Handlers loaded: #{handlers_to_load.inspect}"
      f.puts "[#{Time.now}] Available handlers in registry: #{AppHandlerRegistry.all_handlers.keys.inspect}"
      f.puts "[#{Time.now}] Handler instances created: #{@handler_instances.keys.inspect}"
      f.puts "====================================================================================="
    end
    
    @logger.info("Router registered. Available handlers: #{AppHandlerRegistry.all_handlers.keys}")
  end

  def filter(event)
    app_name = event.get(@app_field)
    handler = @handler_instances[app_name]
    
    # File.open("/usr/share/logstash/logs/plugins.log", "a") do |f|
    #   f.puts("\n-------------------------------------------------------------------------------------")
    #   f.puts "[#{Time.now}] ROUTER: App name from event: #{app_name.inspect}"
    #   f.puts "[#{Time.now}] ROUTER: Available handler instances: #{@handler_instances.keys.inspect}"
    #   f.puts "[#{Time.now}] ROUTER: Handler instance found: #{!handler.nil?}"
    # end
    
    if handler
      begin
        handler.filter(event)
      rescue => e
        @logger.error("Error in handler.filter for #{app_name}: #{e.message}")
        @logger.error("Backtrace: #{e.backtrace.join("\n")}")
        event.tag("_handler_error")
      end
    else
      event.tag("_unknown_app")
    end
        
    event    
  end
  
  private
  def get_handlers_list
    # Check env var first, optional for development purposes
    if ENV[@handler_env_var]
      handlers = ENV[@handler_env_var].split(',').map(&:strip)
      @logger.info("Using handlers from #{@handler_env_var}: #{handlers.inspect}")
      return handlers
    end
    
    # Auto-discover installed plugins
    discovered = discover_handler_plugins
    @logger.info("Auto-discovered handlers: #{discovered.inspect}")
    discovered
  end
  
  def discover_handler_plugins
    handlers = []
    
    # Scan the plugins directory for gem files
    plugins_dir = File.join(LogStash::Environment::LOGSTASH_HOME, "plugins")
    
    if Dir.exist?(plugins_dir)
      Dir.glob(File.join(plugins_dir, "logstash-filter-appview_*.gem")).each do |gem_file|
        gem_name = File.basename(gem_file, ".gem")
        
        # Extract handler name (e.g., logstash-filter-appview_db-0.1.0 -> appview_db)
        if gem_name =~ /logstash-filter-(appview_\w+)/
          handler_name = $1
          
          # Skip registry and router
          next if handler_name.include?('registry') || handler_name.include?('router')
          
          handlers << handler_name
          
          # File.open("/usr/share/logstash/logs/plugins.log", "a") do |f|
          #   f.puts "[#{Time.now}] Found handler gem: #{gem_name} -> #{handler_name}"
          # end
        end
      end
    end
    
    handlers.uniq
  rescue => e
    @logger.error("Discovery failed: #{e.message}")
    []
  end
end