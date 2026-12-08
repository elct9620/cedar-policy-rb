# frozen_string_literal: true

module CedarPolicy
  # :nodoc:
  class Entities
    include Enumerable
    include JSONSerializable

    attr_reader :schema

    def initialize(entities = [], schema: nil)
      @schema = schema
      @entities = Set.new(entities.map do |entity|
        next entity if entity.is_a?(Entity)

        entity = Hash(entity)
        Entity.new(entity[:uid], **entity.slice(:attrs, :parents, :tags))
      end)
    end

    def each(&)
      return enum_for(:each) unless block_given?

      @entities.each(&)
    end

    def to_ary = @entities.to_a
    def as_json(*) = to_ary
  end
end
