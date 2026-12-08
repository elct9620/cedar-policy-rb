# frozen_string_literal: true

require "json"

# Runs the shared Cedar conformance suite (cedar-policy/cedar-integration-tests)
# through this binding. JsonTest and JsonRequest follow the names of the
# upstream runners. The decision must match; the reason and the policies that
# raised errors are compared as sets. Upstream runners compare errors by count
# only, because their bindings do not expose the erroring policy.
module CedarIntegration
  SUITE = File.expand_path("../fixtures/cedar-integration-tests", __dir__)
  FAILURE_LIST = File.expand_path("../fixtures/cedar_integration_failure_list.yml", __dir__)

  module_function

  # The binding reads entity and context hashes by symbol keys.
  def symbolize(value)
    JSON.parse(JSON.generate(value), symbolize_names: true)
  end
end

require_relative "cedar_integration/directory"
require_relative "cedar_integration/corpus"
require_relative "cedar_integration/suite"
require_relative "cedar_integration/json_test"
require_relative "cedar_integration/json_request"
require_relative "cedar_integration/failure_list"
