# frozen_string_literal: true

RSpec.describe CedarPolicy::Error do
  it { expect(described_class.superclass).to eq(StandardError) }

  %w[ParseError EntitiesError ContextError RequestValidationError AuthorizationError].each do |name|
    it("is the base of #{name}") { expect(CedarPolicy.const_get(name)).to be < described_class }
  end
end
