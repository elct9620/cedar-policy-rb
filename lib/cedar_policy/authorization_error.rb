# frozen_string_literal: true

module CedarPolicy
  # A policy that failed to evaluate, in Diagnostics#errors: Cedar skips the policy and the
  # authorization still completes, so it is returned rather than raised.
  class AuthorizationError
    attr_reader :policy_id, :message
  end
end
