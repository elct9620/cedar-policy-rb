# frozen_string_literal: true

module CedarPolicy
  # The resource scope of a policy. Its fields read as in PrincipalConstraint.
  ResourceConstraint = Data.define(:operator, :entity_type, :entity)
end
