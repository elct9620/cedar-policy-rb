# frozen_string_literal: true

module CedarPolicy
  # :nodoc:
  class Entity
    include JSONSerializable

    attr_reader :uid, :attrs, :parents, :tags

    def initialize(uid, attrs: {}, parents: [], tags: {})
      @uid = to_uid(uid)
      @attrs = attrs
      @parents = Set.new(parents) { |parent| to_uid(parent) }
      @tags = tags
    end

    def eql?(other)
      hash == other.hash
    end

    def hash
      [self.class, @uid, @attrs, @parents, @tags].hash
    end

    def to_hash
      {
        uid: @uid,
        attrs: @attrs,
        parents: @parents.to_a,
        tags: @tags
      }
    end

    private

    # Like the uids of a Request: an EntityUid, or an object convertible to a Hash with :type and :id
    def to_uid(value)
      return value if value.is_a?(EntityUid)
      raise ArgumentError, "no implicit conversion of #{value.class} into EntityUid" unless value.respond_to?(:to_hash)

      type_name, id = value.to_hash.values_at(:type, :id)
      EntityUid.new(type_name, id)
    end
  end
end
