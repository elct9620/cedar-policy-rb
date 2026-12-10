# frozen_string_literal: true

module CedarPolicy
  # A policy the validator rejects, in ValidationResult#errors: the validation still completes
  # and fails, so it is returned rather than raised.
  class ValidationError
    attr_reader :policy_id, :message
  end
end
