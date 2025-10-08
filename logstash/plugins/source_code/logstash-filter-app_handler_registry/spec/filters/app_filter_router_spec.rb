# encoding: utf-8
require_relative '../spec_helper'
require "logstash/filters/app_handler_registry"

describe LogStash::Filters::AppFilterRouter do
  describe "Set to Hello World" do
    let(:config) do <<-CONFIG
      filter {
        app_handler_registry {
          message => "Hello World"
        }
      }
    CONFIG
    end

    sample("message" => "some text") do
      expect(subject).to include("message")
      expect(subject.get('message')).to eq('Hello World')
    end
  end
end
