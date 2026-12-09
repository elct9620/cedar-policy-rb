# frozen_string_literal: true

module CedarPolicy
  # The principal scope of a policy. `operator` is one of `:any`, `:eq`, `:in`, `:is`
  # and `:is_in`; `entity_type` is set for `:is` and `:is_in`, `entity` for `:eq`, `:in` and `:is_in`.
  PrincipalConstraint = Data.define(:operator, :entity_type, :entity)
end
