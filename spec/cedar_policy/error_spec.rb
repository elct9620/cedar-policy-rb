# frozen_string_literal: true

RSpec.describe CedarPolicy::Error do
  it { expect(described_class.superclass).to eq(StandardError) }

  %w[ParseError SchemaError EntitiesError ContextError RequestValidationError PolicySetError].each do |name|
    it("is the base of #{name}") { expect(CedarPolicy.const_get(name)).to be < described_class }
  end
end
