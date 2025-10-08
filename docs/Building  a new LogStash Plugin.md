## Custom Logstash Plugins

This section contains custom Logstash plugins built for Custom Applicatons or Splunk dashboards. These plugins are designed to help transform, enrich, and route OpenTelemetry data for various applications and services, including infrastructure, databases, and network.

-----

### Plugin Naming Convention

All plugins in this project follow a strict naming convention to ensure consistency and maintainability:

`appview_<name>`

  * **`<name>`:** A descriptive name for the plugin.

**Examples:**

  * `appview_http`
  * `appview_infrahost`

**`<type>`:** The plugin type, e.g., `input`, `filter`, `output`. This is already specified in the plugin creation so we don't need to provide again to avoid redundancy. The final plugin name would be logstash-filter-appview_infrahost

-----

### Getting Started: Creating a New Plugin

Follow these steps to create a new custom Logstash plugin.

#### **1. Prerequisites**

Ensure you have the following installed on your development machine:

  * **Java Development Kit (JDK) 8 or later**
  * **JRuby** (the version compatible with your Logstash instance)
  * **Logstash**

#### **2. Generate the Plugin Skeleton**

Use the Logstash plugin generator to create the basic directory structure and files for your new plugin. This command handles the standard file layout, making it easy to start.

```bash
# For a new filter plugin (e.g., for inframetrichost data)
/usr/share/logstash/logstash-plugin generate --type filter --name appview_filter_inframetrichost

```

This will create a new directory `logstash-plugins/logstash-appview_<name>`.

#### **3. Write Your Plugin Code**

Navigate to the newly created directory. The core logic of your plugin will be in the file:
`lib/logstash/plugins/<type>/<plugin_name>.rb`

Below is the basic plugin template that can be used to get started:

```
# lib/logstash/filters/appview_filter_<name>.rb

require "logstash/filters/base"
require "logstash/namespace"
require "time"

# This filter provides a base for all observability plugins.
# It transforms OpenTelemetry metrics into a custom CSV format.

class LogStash::Filters::Filter<Name> < LogStash::Filters::Base
  config_name "appview_filter_<name>"

  # You can define custom configuration options for this plugin here.
  # For example: config :my_option, :validate => :string, :default => "default_value"

  public
  def register
    # Any setup or initialization logic can go here.
  end

  def filter(event)
    # Return nothing unless the event is a LogStash::Event
    return unless event.is_a?(LogStash::Event

    rescue => e
      # In case of any errors, add a tag and log the error.
      event.tag("_appview_filter_error")
      @logger.error("Error in filter processing", :exception => e)
    end
    
    # Filter must return the event.
    event
  end
end
```



-----

### Deploying and Installing the Plugin

#### **1. Build the Plugin**

Once your code is complete, build the plugin into a `.gem` file, which is the standard distribution format for Logstash plugins.

```bash
# From within the plugin's directory
gem build logstash-appview-<name>.gemspec
```

This command generates a file named `logstash-<type>-appview-<name>-1.0.gem`.

#### **2. Install and test the Plugin**

Copy the generated `.gem` file to your Logstash server. Then, use the `logstash-plugin` tool to install it.

```bash
# On the Logstash server
bin/logstash-plugin install --local /path/to/logstash-<type>-appview-<name>-1.0.gem
```

This command unpacks the gem and makes your new plugin available for use in your pipeline configurations.


#### **3. Continuous Integration (CI): Building and Publishing**

After a new plugin is developed and its code is ready, the build process can be automated

- **Build the Gem:** A CI job runs `gem build` to create the `.gem` file.
    
- **Publish to our Gem Repository:** The job then pushes the built gem to our **private Gem repository** (self-hosted solution  [Gem in a Box](https://github.com/geminabox/geminabox)). 
    ```
    gem push logstash-<type>-appview-<name>-1.0.gem --host https://gem-repo.genwizard.com
    ```
    
    This step makes the plugin accessible via a simple HTTP request, ready to be installed by your Logstash instances.

---

### Automated Deployment and Installation

The script below can be used to install plugins in the Logstash server. 

chmod +x install-custom-plugin.sh
./install-custom-plugin.sh --plugin-names=appview_filter_inframetrichost,appview_filter_dbmetric

 `install-appview-plugin.sh`

```
#!/bin/bash

# --- Automated Plugin Installer for Appview Observability ---

# Exit immediately if a command exits with a non-zero status.
set -e

# Configuration
# URL of your private gem repository
REPO_URL="https://your.gem-repo.com/gems" 
LOGSTASH_BIN="/usr/share/logstash/bin/logstash-plugin"
TEMP_DIR="/tmp"

# Check if a plugin name was provided
if [ -z "$1" ]; then
  echo "Usage: $0 --plugin-names=<name1,name2,...>"
  exit 1
fi

# Parse the plugin names argument
PLUGIN_NAMES_STRING=$(echo "$1" | sed 's/--plugin-names=//')
IFS=',' read -r -a PLUGIN_NAMES <<< "$PLUGIN_NAMES_STRING"

echo "Starting installation for plugins: ${PLUGIN_NAMES_STRING}"
echo "---------------------------------------------------"

# Loop through each plugin name and install it
for PLUGIN_NAME in "${PLUGIN_NAMES[@]}"; do
  # Construct the full gem file name
  GEM_FILENAME="${PLUGIN_NAME}-1.0.gem"
  GEM_URL="${REPO_URL}/${GEM_FILENAME}"
  GEM_PATH="${TEMP_DIR}/${GEM_FILENAME}"

  echo "Installing plugin: ${PLUGIN_NAME}"
  
  # Download the gem file using curl
  echo "   Downloading gem from ${GEM_URL}..."
  curl -s -o "${GEM_PATH}" "${GEM_URL}"
  if [ ! -f "${GEM_PATH}" ]; then
    echo " Error: Failed to download the gem file. Skipping."
    continue
  fi

  # Install the plugin locally
  echo "   Installing plugin from local file: ${GEM_PATH}..."
  ${LOGSTASH_BIN} install --local "${GEM_PATH}"

  # Clean up the downloaded file
  echo "   Cleaning up temporary file..."
  rm "${GEM_PATH}"

  echo "Plugin '${PLUGIN_NAME}' installed successfully!"
done

echo "---------------------------------------------------"
echo "All requested plugins processed."
```

### How to Use the Script

**Make the script executable:**

Bash

```
chmod +x install-appview-plugin.sh
```

To install multiple plugins at once, simply provide a comma-separated list after the `--plugin-names` flag.

Bash

```
./install-appview-plugin.sh --plugin-names=appview_filter_inframetrichost,appview_filter_dbmetric
```

This single command will now loop through the list, download each gem, and install them one by one. The script also includes improved error handling for individual plugins.

-----

### Architecture for Scalability and Maintenance

To effectively manage an increasing number of application-specific plugins and maintain a scalable, well-structured Logstash pipeline, the following best practices needs to be considered:

- **Modular Configuration:** Utilize the `config.d` directory within the Logstash installation to separate configuration into multiple files. Each application can be assigned a dedicated file that incorporates the relevant filter plugin.
- **Pipeline per Application:** Define a distinct entry in `pipeline.yml` for each application or data source. This approach enables isolated pipelines, enhancing overall stability and simplifying troubleshooting.


Deploying in Cloud Providers

AWS
aws ssm send-command \
    --document-name "AWS-RunShellScript" \
    --instance-ids "i-0a1b2c3d4e5f67890" \
    --parameters 'commands=["/bin/bash /path/to/install-appview-plugin.sh --plugin-names=appview_filter_inframetrichost,appview_filter_dbmetric"]'

GCP

gcloud compute ssh "my-logstash-vm" \
    --zone "us-central1-a" \
    --command "./install-appview-plugin.sh --plugin-names=appview_filter_inframetrichost,appview_filter_dbmetric"

Azure

az vm run-command invoke \
    --resource-group "MyResourceGroup" \
    --name "MyLogstashVM" \
    --command-id "RunShellScript" \
    --scripts "./install-appview-plugin.sh --plugin-names=appview_filter_inframetrichost,appview_filter_dbmetric"

> The CI/CD approach is a concept only and was not implemented yet.