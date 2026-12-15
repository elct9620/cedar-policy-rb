# frozen_string_literal: true

module CedarPolicy
  # The base of every error Cedar raises, so one `rescue CedarPolicy::Error` catches them all.
  # Each subclass names the object that cannot be built or changed.
  class Error < StandardError; end

  # A policy, template, policy set, entity ID, entity type or duration that does not parse.
  class ParseError < Error; end

  # A schema that does not parse, is not valid, or cannot be written as Cedar text.
  class SchemaError < Error; end

  # Entities that Cedar cannot read, or that do not conform to the schema.
  class EntitiesError < Error; end

  # A context that Cedar cannot read for the request.
  class ContextError < Error; end

  # A request that does not conform to the schema.
  class RequestValidationError < Error; end

  # A policy set Cedar cannot change or write, such as for a duplicate ID or a bad link.
  class PolicySetError < Error; end
end
