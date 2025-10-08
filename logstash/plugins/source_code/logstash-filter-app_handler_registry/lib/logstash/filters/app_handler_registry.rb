require "time"

module AppHandlerRegistry
  @handlers = {}
  @mutex = Mutex.new
  
  def self.register_handler(app_name, handler_class)
    @mutex.synchronize do
      @handlers[app_name] = handler_class
      puts "[#{Time.now}] AppHandlerRegistry: Registered handler for #{app_name}"
    end
  end
  
  def self.get_handler(app_name)
    @mutex.synchronize do
      @handlers[app_name]
    end
  end
  
  def self.all_handlers
    @mutex.synchronize do
      @handlers.dup
    end
  end
end