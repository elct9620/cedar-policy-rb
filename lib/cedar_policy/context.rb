# frozen_string_literal: true

module CedarPolicy
  # :nodoc:
  class Context
    include JSONSerializable

    def initialize(context = {})
      @context = context
    end

    def to_hash = Hash(@context)
  end
end
