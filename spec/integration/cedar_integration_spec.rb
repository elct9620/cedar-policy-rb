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

  # The suite expects these checks, but the binding has no schema to run them with.
  it "validates policies against the schema (shouldValidate)" do
    skip "Schema and validator are not supported (#7)"
  end

  it "validates requests against the schema (validateRequest)" do
    skip "Schema is not supported (#7)"
  end
end
