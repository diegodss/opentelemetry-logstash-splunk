# encoding: utf-8
require_relative '../spec_helper'
require "logstash/filters/appview_db"

describe LogStash::Filters::AppviewDb do
  describe "Set to Hello World" do
    let(:config) do <<-CONFIG
      filter {
        appview_db {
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
