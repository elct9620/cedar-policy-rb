# frozen_string_literal: true

module CedarPolicy
  # Objects give their Cedar JSON by #as_json, which #to_json follows as json and Rails do.
  # The binding writes the JSON it passes to Cedar with CODER: strict, so a value without a JSON
  # form raises instead of turning into a string.
  #
  # Ruby values with a Cedar extension counterpart take its form here, by refinement, so their
  # global #as_json, such as Rails', is left as it is.
  module JSONSerializable
    refine Time do
      # Cedar's datetime, which reads milliseconds and an offset of Z or +hhmm, so the instant is
      # written in UTC and a finer fraction is dropped
      def as_json(*) = { __extn: { fn: "datetime", arg: getutc.strftime("%Y-%m-%dT%H:%M:%S.%LZ") } }
    end

    refine Date do
      # Cedar reads a date alone as its midnight in UTC, as its toDate() gives it
      def as_json(*) = { __extn: { fn: "datetime", arg: strftime("%Y-%m-%d") } }
    end

    refine DateTime do
      def as_json(*) = to_time.as_json
    end

    refine IPAddr do
      def as_json(*) = { __extn: { fn: "ip", arg: "#{self}/#{prefix}" } }
    end

    refine BigDecimal do
      # Cedar's decimal needs the decimal point, which "F" always writes; more than its four
      # fraction digits, Cedar rejects
      def as_json(*) = { __extn: { fn: "decimal", arg: to_s("F") } }
    end
    using self

    # The Cedar form of types from a library this gem does not depend on, by their class, which an
    # optional file such as cedar_policy/active_support registers
    CONVERTERS = {} # rubocop:disable Style/MutableConstant
    private_constant :CONVERTERS

    # A Time is what answers is_a?(Time), as Rails' TimeWithZone does too; #getutc gives the plain
    # Time the refinement reads.
    CODER = JSON::Coder.new do |value, *|
      next value.getutc.as_json if value.is_a?(Time)
      next CONVERTERS[value.class].call(value) if CONVERTERS.key?(value.class)

      case value
      when JSONSerializable, Date, IPAddr, BigDecimal then value.as_json
      else value
      end
    end
    private_constant :CODER

    def to_json(*) = as_json.to_json(*)
  end
end
