# frozen_string_literal: true

require "json"

require_relative "cedar_policy/version"
require_relative "cedar_policy/entity_uid"
require_relative "cedar_policy/entity"
require_relative "cedar_policy/entities"
require_relative "cedar_policy/context"

begin
  RUBY_VERSION =~ /(\d+\.\d+)/
  require "cedar_policy/#{Regexp.last_match(1)}/cedar_policy"
rescue LoadError
  require "cedar_policy/cedar_policy"
end

# :nodoc:
module CedarPolicy
  class Error < StandardError; end

  def self.deep_serialize(input)
    input.to_hash.to_h { |key, value| [key.to_sym, serialize_value(value)] }
  end

  # Without a schema, Cedar reads a value as an entity reference only in the `__entity` form.
  def self.serialize_value(value)
    case value
    when EntityUid then { __entity: value.to_hash }
    when ->(h) { h.respond_to?(:to_hash) } then deep_serialize(value)
    when Array then value.map { |item| serialize_value(item) }
    else value
    end
  end
  private_class_method :serialize_value
end
