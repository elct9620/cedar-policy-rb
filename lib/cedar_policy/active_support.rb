# frozen_string_literal: true

require "active_support"
require "active_support/duration"

module CedarPolicy
  # Writes ActiveSupport::Duration as a Cedar duration. cedar_policy loads this file when
  # ActiveSupport is loaded first, as in a Rails application; otherwise require it after cedar_policy.
  module JSONSerializable
    # The units of a fixed length; a month or a year has none, so Cedar's duration cannot hold it
    ACTIVE_SUPPORT_DURATION_MILLISECONDS = {
      weeks: 604_800_000, days: 86_400_000, hours: 3_600_000, minutes: 60_000, seconds: 1_000
    }.freeze
    private_constant :ACTIVE_SUPPORT_DURATION_MILLISECONDS

    CONVERTERS[ActiveSupport::Duration] = lambda do |duration|
      milliseconds = duration.parts.sum do |unit, amount|
        ACTIVE_SUPPORT_DURATION_MILLISECONDS.fetch(unit) do
          raise ArgumentError, "Cedar has no duration in #{unit}, whose length varies"
        end * amount.to_r
      end
      Duration.new("#{milliseconds.truncate}ms").as_json
    end
  end
end
