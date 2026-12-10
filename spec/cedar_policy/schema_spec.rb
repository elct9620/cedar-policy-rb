# frozen_string_literal: true

RSpec.describe CedarPolicy::Schema do
  it("returns warnings as plain objects") { expect(CedarPolicy::SchemaWarning).not_to be < Exception }

  describe ".new" do
    subject(:schema) { CedarPolicy::Schema.new(text) }

    let(:text) { "entity User; action view appliesTo { principal: [User], resource: [User] };" }

    it { is_expected.to be_a(CedarPolicy::Schema) }
    it { is_expected.not_to eq(CedarPolicy::Schema.new(text)) }
    it { is_expected.to have_attributes(warnings: []) }

    context "when a name shadows a builtin" do
      let(:text) { "entity decimal;" }

      it "returns the warning" do
        expect(schema.warnings).to contain_exactly(
          an_instance_of(CedarPolicy::SchemaWarning).and(have_attributes(message: /`decimal` shadows a builtin/))
        )
      end
    end

    context "when the schema is invalid" do
      let(:text) { "entity" }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError, /error parsing schema/) }
    end

    context "when the schema refers to an undeclared type" do
      let(:text) { "entity User { owner: Admin };" }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError, /failed to resolve type: Admin/) }
    end

    context "when the schema is not a String" do
      let(:text) { 1 }

      it { expect { schema }.to raise_error(TypeError, /into String/) }
    end

    context "when a deeply nested schema is parsed inside a Fiber" do
      let(:text) { "entity User { a: #{"{ a: " * 200}Long#{" }" * 200} };" }

      it { expect(Fiber.new { schema }.resume).to be_a(CedarPolicy::Schema) }
    end
  end

  describe ".from_json" do
    subject(:schema) { CedarPolicy::Schema.from_json(json) }

    let(:json) { JSON.generate({ "" => { entityTypes: { User: {} }, actions: {} } }) }

    it { is_expected.to be_a(CedarPolicy::Schema) }
    it { is_expected.to have_attributes(warnings: []) }

    context "when the JSON is invalid" do
      let(:json) { "{" }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError) }
    end
  end
end
