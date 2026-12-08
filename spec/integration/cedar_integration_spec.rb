# frozen_string_literal: true

require_relative "../support/cedar_integration"

RSpec.describe "cedar-integration-tests" do
  failure_list = CedarIntegration::FailureList.load
  tests = CedarIntegration::Suite.new.to_a

  tests.flat_map(&:requests).each do |json_request|
    it json_request.id do
      reason = failure_list.reason_for(json_request)
      pending(reason) if reason
      expect(json_request.actual).to eq(json_request.expected)
    end
  end

  # Upstream validates the policies of each test file against its schema in strict mode.
  tests.each do |test|
    it "#{test.file} validates as shouldValidate says" do
      expect(test.validation_passed?).to eq(test.should_validate?)
    end
  end
end
