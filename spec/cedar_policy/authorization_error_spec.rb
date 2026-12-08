# frozen_string_literal: true

RSpec.describe CedarPolicy::AuthorizationError do
  it("is returned rather than raised") { expect(described_class).not_to be < Exception }
  it { expect(described_class.new).to have_attributes(policy_id: nil, message: nil) }
end
