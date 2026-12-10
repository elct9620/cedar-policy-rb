# frozen_string_literal: true

module CedarPolicy
  # The resource scope of a template. Its fields read as in TemplatePrincipalConstraint,
  # with `entity` nil where the scope holds the `?resource` slot.
  TemplateResourceConstraint = Data.define(:operator, :entity_type, :entity) do
    def slot?
      %i[eq in is_in].include?(operator) && entity.nil?
    end
  end
end
