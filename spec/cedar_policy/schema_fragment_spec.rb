# frozen_string_literal: true

RSpec.describe CedarPolicy::SchemaFragment do
  let(:text) do
    <<~SCHEMA
      entity Role;
      @doc("A person who signs in")
      entity User in [Role];
      entity Image { owner: User };
      @doc("See an image")
      action view appliesTo { principal: [User], resource: [Image] };
      action delete appliesTo { principal: [User], resource: [Image] };
    SCHEMA
  end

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
      it { expect(fragment.as_json[""]).to include("entityTypes" => include("User")) }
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

  describe "#as_json" do
    subject(:fragment) { CedarPolicy::SchemaFragment.new(text) }

    it { expect(fragment.as_json[""]).to include("actions" => include("delete", "view")) }
    it { expect(CedarPolicy::SchemaFragment.from_json(fragment.to_json).as_json).to eq(fragment.as_json) }
    it { expect(JSON.parse(JSON.generate([fragment]))).to eq([fragment.as_json]) }

    context "when the fragment is read from JSON" do
      subject(:fragment) { CedarPolicy::SchemaFragment.from_json(json) }

      let(:json) do
        JSON.generate(
          "" => {
            entityTypes: { User: {} },
            actions: { view: { appliesTo: { principalTypes: ["User"], resourceTypes: ["User"] } } }
          }
        )
      end

      it { expect(fragment.as_json).to eq(JSON.parse(json)) }
    end

    context "when the fragment is joined into a schema" do
      subject do
        fragment = CedarPolicy::SchemaFragment.new(text)
        CedarPolicy::Schema.from_fragments([fragment])
        fragment.as_json
      end

      it { is_expected.to eq(CedarPolicy::SchemaFragment.new(text).as_json) }
    end
  end

  describe "#to_cedar" do
    subject(:fragment) { CedarPolicy::SchemaFragment.from_json(json) }

    let(:json) do
      JSON.generate(
        "" => {
          entityTypes: { Role: {}, User: { memberOfTypes: ["Role"] } },
          actions: { view: { appliesTo: { principalTypes: ["User"], resourceTypes: ["Role"] } } }
        }
      )
    end

    it do
      expect(fragment.to_cedar).to eq(<<~SCHEMA)
        entity Role;

        entity User in [Role];

        action "view" appliesTo {
          principal: [User],
          resource: [Role],
          context: {}
        };
      SCHEMA
    end

    it { expect(CedarPolicy::SchemaFragment.new(fragment.to_cedar).as_json).to eq(fragment.as_json) }

    context "when the fragment is read from Cedar text" do
      subject(:fragment) { CedarPolicy::SchemaFragment.new(text) }

      it { expect(CedarPolicy::SchemaFragment.new(fragment.to_cedar).as_json).to eq(fragment.as_json) }
    end

    context "when an entity type takes its shape from a common type" do
      let(:json) do
        JSON.generate(
          "" => {
            commonTypes: { Person: { type: "Record", attributes: {} } },
            entityTypes: { User: { shape: { type: "Person" } } },
            actions: {}
          }
        )
      end

      it do
        expect { fragment.to_cedar }
          .to raise_error(CedarPolicy::SchemaError, /cannot be converted to Cedar schema syntax: \[User\]/)
      end
    end
  end

  describe "#entity_type_annotations" do
    subject { CedarPolicy::SchemaFragment.new(text).entity_type_annotations(entity_type) }

    let(:entity_type) { "User" }

    it { is_expected.to eq("doc" => "A person who signs in") }

    context "when the type has no annotations" do
      let(:entity_type) { "Role" }

      it { is_expected.to eq({}) }
    end

    context "when an annotation has no value" do
      let(:text) { "@deprecated entity User;" }

      it { is_expected.to eq("deprecated" => "") }
    end

    context "when the fragment does not declare the type" do
      let(:entity_type) { "Admin" }

      it { is_expected.to be_nil }
    end

    context "when the fragment is in a namespace" do
      let(:text) { 'namespace App { @doc("A person who signs in") entity User; }' }
      let(:entity_type) { "App::User" }

      it { is_expected.to eq("doc" => "A person who signs in") }
    end

    context "when the type does not parse" do
      let(:entity_type) { "User::" }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the type is not a String" do
      let(:entity_type) { nil }

      it { expect { subject }.to raise_error(TypeError, /into String/) }
    end
  end

  describe "#action_annotations" do
    subject { CedarPolicy::SchemaFragment.new(text).action_annotations(action) }

    let(:action) { CedarPolicy::EntityUid.new("Action", "view") }

    it { is_expected.to eq("doc" => "See an image") }

    context "when the action is a Hash" do
      let(:action) { { type: "Action", id: "view" } }

      it { is_expected.to eq("doc" => "See an image") }
    end

    context "when the action has no annotations" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "delete") }

      it { is_expected.to eq({}) }
    end

    context "when the fragment does not declare the action" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "share") }

      it { is_expected.to be_nil }
    end

    context "when the fragment is in a namespace" do
      let(:text) { 'namespace App { @doc("See an image") action view; }' }
      let(:action) { CedarPolicy::EntityUid.new("App::Action", "view") }

      it { is_expected.to eq("doc" => "See an image") }
    end

    context "when the type is not an action type" do
      let(:action) { CedarPolicy::EntityUid.new("User", "view") }

      it { is_expected.to be_nil }
    end

    context "when the action is nil" do
      let(:action) { nil }

      it { expect { subject }.to raise_error(ArgumentError, "no implicit conversion of NilClass into EntityUid") }
    end
  end

  describe "#annotations_for" do
    subject { CedarPolicy::SchemaFragment.new(text).annotations_for(**keywords) }

    let(:keywords) { { entity_type: "User" } }

    it { is_expected.to eq("doc" => "A person who signs in") }

    context "when an action is given" do
      let(:keywords) { { action: CedarPolicy::EntityUid.new("Action", "view") } }

      it { is_expected.to eq("doc" => "See an image") }
    end

    context "when the fragment is read from JSON" do
      subject { CedarPolicy::SchemaFragment.from_json(json).annotations_for(**keywords) }

      let(:json) do
        JSON.generate(
          "" => {
            entityTypes: { User: { annotations: { doc: "A person who signs in" } } },
            actions: { view: { annotations: { doc: "See an image" } } }
          }
        )
      end

      it { is_expected.to eq("doc" => "A person who signs in") }

      context "when an action is given" do
        let(:keywords) { { action: CedarPolicy::EntityUid.new("Action", "view") } }

        it { is_expected.to eq("doc" => "See an image") }
      end
    end

    context "when the fragment is joined into a schema" do
      subject do
        fragment = CedarPolicy::SchemaFragment.new(text)
        CedarPolicy::Schema.from_fragments([fragment])
        fragment.annotations_for(**keywords)
      end

      it { is_expected.to eq("doc" => "A person who signs in") }
    end

    context "when the fragment does not declare the type" do
      let(:keywords) { { entity_type: "Admin" } }

      it { is_expected.to be_nil }
    end

    context "when both a type and an action are given" do
      let(:keywords) { { entity_type: "User", action: CedarPolicy::EntityUid.new("Action", "view") } }

      it { expect { subject }.to raise_error(ArgumentError, "pass either entity_type: or action:") }
    end

    context "when neither is given" do
      let(:keywords) { {} }

      it { expect { subject }.to raise_error(ArgumentError, "pass either entity_type: or action:") }
    end

    context "when the type is not given by the keyword" do
      subject { CedarPolicy::SchemaFragment.new(text).annotations_for("User") }

      it { expect { subject }.to raise_error(ArgumentError, /wrong number of arguments/) }
    end
  end
end
