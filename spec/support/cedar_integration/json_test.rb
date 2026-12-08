# frozen_string_literal: true

module CedarIntegration
  # One test file: the policies and entities its requests share, parsed once.
  class JsonTest
    attr_reader :file

    def initialize(source, file, json)
      @source = source
      @file = file
      @json = json
    end

    def requests
      @json["requests"].map { |request| JsonRequest.new(self, request) }
    end

    def policies_and_entities
      @policies_and_entities ||= [
        CedarPolicy::PolicySet.new(read("policies")),
        CedarPolicy::Entities.new(CedarIntegration.symbolize(JSON.parse(read("entities"))))
      ]
    end

    private

    def read(key) = @source.read(@json[key])
  end
end
