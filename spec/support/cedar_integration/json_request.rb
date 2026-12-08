# frozen_string_literal: true

module CedarIntegration
  # One authorization request of a test file, with its expected result.
  JsonRequest = Data.define(:test, :json) do
    def description = json["description"]
    def key = [test.file, description]
    def id = key.join(" ")

    def expected
      { decision: json["decision"], reason: json["reason"].sort, errors: json["errors"].sort }
    end

    def actual
      response = CedarPolicy::Authorizer.new.authorize(build_request, *test.policies_and_entities)
      decision = response.decision == CedarPolicy::Decision::ALLOW ? "allow" : "deny"
      diagnostics = response.diagnostics
      { decision: decision, reason: diagnostics.reason.sort, errors: diagnostics.errors.map(&:policy_id).sort }
    end

    def pass?
      actual == expected
    rescue StandardError
      false
    end

    private

    def build_request
      uids = json.values_at("principal", "action", "resource").map { |uid| CedarPolicy::EntityUid.new(uid["type"], uid["id"]) }
      context = CedarPolicy::Context.new(CedarIntegration.symbolize(json["context"]))
      CedarPolicy::Request.new(*uids, context, schema: test.schema)
    end
  end
end
