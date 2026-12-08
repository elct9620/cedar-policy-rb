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

    # Upstream reads "schemaFormat" as Cedar schema text unless it says "json".
    def schema
      @schema ||= if @json["schemaFormat"] == "json"
                    CedarPolicy::Schema.from_json(read("schema"))
                  else
                    CedarPolicy::Schema.new(read("schema"))
                  end
    end

    # Upstream reads "policyFormat" as Cedar text unless it says "json".
    def policy_set
      @policy_set ||= if @json["policyFormat"] == "json"
                        CedarPolicy::PolicySet.from_json(read("policies"))
                      else
                        CedarPolicy::PolicySet.new(read("policies"))
                      end
    end

    def should_validate? = @json["shouldValidate"]

    def validation_passed?
      CedarPolicy::Validator.new(schema).validate(policy_set).passed?
    end

    def policies_and_entities
      @policies_and_entities ||= [
        policy_set,
        CedarPolicy::Entities.new(CedarIntegration.symbolize(JSON.parse(read("entities"))), schema: schema)
      ]
    end

    private

    def read(key) = @source.read(@json[key])
  end
end
