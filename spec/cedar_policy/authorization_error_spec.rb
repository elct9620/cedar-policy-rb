# frozen_string_literal: true

RSpec.describe CedarPolicy::AuthorizationError do
  subject { CedarPolicy::AuthorizationError.new("something went wrong") }

  it { is_expected.to have_attributes(message: "something went wrong", policy_id: nil) }
end
