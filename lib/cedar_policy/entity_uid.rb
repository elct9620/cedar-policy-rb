# frozen_string_literal: true

module CedarPolicy
  # :nodoc:
  class EntityUid
    include JSONSerializable

    attr_reader :type_name, :id

    def initialize(type_name, id)
      @type_name = type_name.to_s
      @id = id.to_s

      freeze
    end

    def eql?(other)
      hash == other.hash
    end
    alias == eql?

    def hash
      [self.class, @type_name, @id].hash
    end

    def to_str
      "#{@type_name}::#{@id.inspect}"
    end
    alias to_s to_str
    alias inspect to_str

    def to_hash
      { type: @type_name, id: @id }
    end

    # Without a schema, Cedar reads a value as an entity reference only in the `__entity` form.
    def as_json(*) = { "__entity" => { "type" => @type_name, "id" => @id } }
  end
end
