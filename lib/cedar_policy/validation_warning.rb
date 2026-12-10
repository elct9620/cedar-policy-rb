# frozen_string_literal: true

module CedarPolicy
  # A policy the validator flags without failing the validation, in ValidationResult#warnings.
  class ValidationWarning
    attr_reader :policy_id, :message
  end
end
