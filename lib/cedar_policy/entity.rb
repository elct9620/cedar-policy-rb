# frozen_string_literal: true

module CedarPolicy
  # :nodoc:
  class Entity
    include JSONSerializable

    attr_reader :uid, :attrs, :parents, :tags

    def initialize(uid, attrs: {}, parents: [], tags: {})
      raise ArgumentError unless uid.is_a?(EntityUid) || uid.is_a?(Hash)

      @uid = if uid.is_a?(EntityUid)
               uid
             else
               EntityUid.new(*uid.values_at(:type, :id))
             end
      @attrs = attrs
      @parents = Set.new(parents)
      @tags = tags
    end

    def eql?(other)
      hash == other.hash
    end

    def hash
      [self.class, @uid].hash
    end

    def to_hash
      {
        uid: @uid,
        attrs: @attrs,
        parents: @parents.to_a,
        tags: @tags
      }
    end

    def as_json(*) = to_hash
  end
end
