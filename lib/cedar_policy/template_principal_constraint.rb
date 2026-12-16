# frozen_string_literal: true

module CedarPolicy
  # The principal scope of a template. Its fields read as in PrincipalConstraint, except that
  # `entity` is nil for `:eq`, `:in` and `:is_in` when the scope holds the `?principal` slot.
  class TemplatePrincipalConstraint < Data.define(:operator, :entity_type, :entity)
    def slot?
      %i[eq in is_in].include?(operator) && entity.nil?
    end
  end
end
