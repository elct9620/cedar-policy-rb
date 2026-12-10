# frozen_string_literal: true

module CedarPolicy
  # A name the schema declares that shadows another, in Schema#warnings: the schema is still
  # valid, so it is returned rather than raised.
  class SchemaWarning
    attr_reader :message
  end
end
