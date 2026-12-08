# frozen_string_literal: true

module CedarPolicy
  # Value objects give their Cedar JSON by #as_json, which #to_json follows as json and Rails do.
  # The binding writes the JSON it passes to Cedar with CODER: strict, so a value without a JSON
  # form raises instead of turning into a string.
  module JSONSerializable
    CODER = JSON::Coder.new { |value, *| value.is_a?(JSONSerializable) ? value.as_json : value }
    private_constant :CODER

    def to_json(*) = as_json.to_json(*)
  end
end
