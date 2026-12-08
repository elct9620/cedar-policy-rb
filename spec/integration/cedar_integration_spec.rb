# frozen_string_literal: true

require_relative "../support/cedar_integration"

RSpec.describe "cedar-integration-tests" do
  failure_list = CedarIntegration::FailureList.load

  CedarIntegration::Suite.new.flat_map(&:requests).each do |json_request|
    it json_request.id do
      reason = failure_list.reason_for(json_request)
      pending(reason) if reason
      expect(json_request.actual).to eq(json_request.expected)
    end
  end

  # The suite expects this check, but the binding has no validator yet.
  it "validates policies against the schema (shouldValidate)" do
    skip "Validator is not supported"
  end
end
