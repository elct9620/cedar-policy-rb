# frozen_string_literal: true

module CedarPolicy
  # A Cedar duration, which Ruby has no class for, from the text Cedar's duration() reads, such
  # as "1h30m". Cedar reads the text when it is built, so two durations of the same length are
  # equal, as Cedar compares them, whatever their text.
  class Duration
    include JSONSerializable

    def initialize(value)
      @value = value.to_s
      @milliseconds = milliseconds_of(@value)

      freeze
    end

    def eql?(other)
      hash == other.hash
    end
    alias == eql?

    def hash
      [self.class, @milliseconds].hash
    end

    def to_s = @value
    def inspect = "duration(#{@value.inspect})"
    def as_json(*) = { "__extn" => { "fn" => "duration", "arg" => @value } }
  end
end
