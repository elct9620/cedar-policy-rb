# frozen_string_literal: true

RSpec.describe CedarPolicy::SchemaFragment do
  describe ".new" do
    subject(:fragment) { CedarPolicy::SchemaFragment.new(text) }

    let(:text) { "entity Role; entity User in [Role];" }

    it { is_expected.to be_a(CedarPolicy::SchemaFragment) }
    it { is_expected.not_to eq(CedarPolicy::SchemaFragment.new(text)) }
    it { is_expected.to have_attributes(warnings: []) }

    context "when a name shadows a builtin" do
      let(:text) { "entity decimal;" }

      it "returns the warning" do
        expect(fragment.warnings).to contain_exactly(
          an_instance_of(CedarPolicy::SchemaWarning).and(have_attributes(message: /`decimal` shadows a builtin/))
        )
      end
    end

    context "when the fragment is invalid" do
      let(:text) { "entity" }

      it { expect { fragment }.to raise_error(CedarPolicy::SchemaError, /error parsing schema/) }
    end

    context "when the fragment refers to an undeclared type" do
      subject { CedarPolicy::Schema.from_fragments([fragment, CedarPolicy::SchemaFragment.new("entity User;")]) }

      let(:text) { "entity Image { owner: User };" }

      it { is_expected.to have_attributes(entity_types: contain_exactly("Image", "User")) }
    end

    context "when the fragment is not a String" do
      let(:text) { 1 }

      it { expect { fragment }.to raise_error(TypeError, /into String/) }
    end

    context "when a deeply nested fragment is parsed inside a Fiber" do
      let(:text) { "entity User { a: #{"{ a: " * 200}Long#{" }" * 200} };" }

      it { expect(Fiber.new { fragment }.resume).to be_a(CedarPolicy::SchemaFragment) }
    end
  end

  describe ".from_json" do
    subject(:fragment) { CedarPolicy::SchemaFragment.from_json(json) }

    let(:json) { JSON.generate({ "" => { entityTypes: { User: {} }, actions: {} } }) }

    it { is_expected.to be_a(CedarPolicy::SchemaFragment) }
    it { is_expected.to have_attributes(warnings: []) }

    context "when the JSON is invalid" do
      let(:json) { "{" }

      it { expect { fragment }.to raise_error(CedarPolicy::SchemaError) }
    end

    context "when the fragment refers to an undeclared type" do
      subject { CedarPolicy::Schema.from_fragments([fragment, CedarPolicy::SchemaFragment.new("entity User;")]) }

      let(:json) do
        JSON.generate(
          "" => {
            entityTypes: {
              Image: { shape: { type: "Record", attributes: { owner: { type: "Entity", name: "User" } } } }
            },
            actions: {}
          }
        )
      end

      it { is_expected.to have_attributes(entity_types: contain_exactly("Image", "User")) }
    end
  end
end
