# frozen_string_literal: true

RSpec.describe CedarPolicy::Schema do
  let(:text) do
    <<~SCHEMA
      entity Role;
      entity User in [Role];
      entity Image { owner: User };
      action AdminActions;
      action view, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
    SCHEMA
  end
  let(:identity) { CedarPolicy::SchemaFragment.new("entity Role; entity User in [Role];") }
  let(:images) do
    CedarPolicy::SchemaFragment.new(<<~SCHEMA)
      entity Image { owner: User };
      action AdminActions;
      action view, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
    SCHEMA
  end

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

    context "when the schema is empty" do
      let(:text) { "" }

      it do
        is_expected.to have_attributes(
          entity_types: [], actions: [], action_groups: [], principals: [], resources: []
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

  describe ".from_schema_fragments" do
    subject(:schema) { CedarPolicy::Schema.from_schema_fragments(fragments) }

    let(:fragments) { [identity, images] }

    it do
      is_expected.to have_attributes(
        entity_types: match_array(CedarPolicy::Schema.new(text).entity_types),
        actions: match_array(CedarPolicy::Schema.new(text).actions),
        warnings: []
      )
    end

    context "when a name shadows a builtin" do
      let(:fragments) { [identity, CedarPolicy::SchemaFragment.new("entity decimal;")] }

      it { is_expected.to have_attributes(warnings: []) }
    end

    context "when the fragments come in another order" do
      let(:fragments) { [images, identity] }

      it { is_expected.to have_attributes(entity_types: contain_exactly("Image", "Role", "User")) }
    end

    context "when a fragment is in the JSON schema format" do
      let(:images) do
        CedarPolicy::SchemaFragment.from_json(
          JSON.generate(
            "" => {
              entityTypes: { Image: {} },
              actions: { view: { appliesTo: { principalTypes: ["User"], resourceTypes: ["Image"] } } }
            }
          )
        )
      end

      it { is_expected.to have_attributes(entity_types: contain_exactly("Image", "Role", "User")) }
    end

    context "when the fragments refer to an undeclared type" do
      let(:fragments) { [images] }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError, /failed to resolve types: User/) }
    end

    context "when two fragments declare the same type" do
      let(:fragments) { [identity, identity] }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError, /duplicate entity type/) }
    end

    context "when a fragment is not a SchemaFragment" do
      let(:fragments) { ["entity User;"] }

      it { expect { schema }.to raise_error(TypeError, /into CedarPolicy::SchemaFragment/) }
    end

    context "when a deeply nested schema is built inside a Fiber" do
      let(:fragments) { [CedarPolicy::SchemaFragment.new("entity User { a: #{"{ a: " * 500}Long#{" }" * 500} };")] }

      it { expect(Fiber.new { schema }.resume).to be_a(CedarPolicy::Schema) }
    end
  end

  describe ".from_fragments" do
    subject(:schema) { CedarPolicy::Schema.from_fragments(fragments) }

    let(:fragments) { [identity, images] }

    it do
      is_expected.to have_attributes(
        entity_types: match_array(CedarPolicy::Schema.new(text).entity_types),
        actions: match_array(CedarPolicy::Schema.new(text).actions),
        warnings: []
      )
    end

    context "when the fragments refer to an undeclared type" do
      let(:fragments) { [images] }

      it { expect { schema }.to raise_error(CedarPolicy::SchemaError, /failed to resolve types: User/) }
    end
  end

  describe "#entity_types" do
    subject { CedarPolicy::Schema.new(text).entity_types }

    it { is_expected.to contain_exactly("Image", "Role", "User") }

    context "when the schema is in a namespace" do
      let(:text) { "namespace App { entity User; }" }

      it { is_expected.to eq(["App::User"]) }
    end
  end

  describe "#actions" do
    subject { CedarPolicy::Schema.new(text).actions }

    it { is_expected.to contain_exactly(*%w[AdminActions delete view].map { CedarPolicy::EntityUid.new("Action", _1) }) }

    context "when the schema is in a namespace" do
      let(:text) { "namespace App { entity User; action view appliesTo { principal: [User], resource: [User] }; }" }

      it { is_expected.to eq([CedarPolicy::EntityUid.new("App::Action", "view")]) }
    end
  end

  describe "#action_groups" do
    subject { CedarPolicy::Schema.new(text).action_groups }

    it { is_expected.to eq([CedarPolicy::EntityUid.new("Action", "AdminActions")]) }
  end

  describe "#principals" do
    subject { CedarPolicy::Schema.new(text).principals }

    it { is_expected.to eq(%w[User User]) }
  end

  describe "#resources" do
    subject { CedarPolicy::Schema.new(text).resources }

    it { is_expected.to eq(%w[Image Image]) }
  end

  describe "#principals_for_action" do
    subject { CedarPolicy::Schema.new(text).principals_for_action(action) }

    let(:action) { CedarPolicy::EntityUid.new("Action", "view") }

    it { is_expected.to eq(["User"]) }

    context "when the action is a Hash" do
      let(:action) { { type: "Action", id: "view" } }

      it { is_expected.to eq(["User"]) }
    end

    context "when the action applies to nothing" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "AdminActions") }

      it { is_expected.to eq([]) }
    end

    context "when the schema does not declare the action" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "share") }

      it { is_expected.to be_nil }
    end

    context "when the action is nil" do
      let(:action) { nil }

      it { expect { subject }.to raise_error(ArgumentError, "no implicit conversion of NilClass into EntityUid") }
    end
  end

  describe "#principals_for" do
    subject { CedarPolicy::Schema.new(text).principals_for(action:) }

    let(:action) { CedarPolicy::EntityUid.new("Action", "view") }

    it { is_expected.to eq(["User"]) }

    context "when the schema does not declare the action" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "share") }

      it { is_expected.to be_nil }
    end

    context "when the action is not given by the keyword" do
      subject { CedarPolicy::Schema.new(text).principals_for(action) }

      it { expect { subject }.to raise_error(ArgumentError, /wrong number of arguments/) }
    end
  end

  describe "#resources_for_action" do
    subject { CedarPolicy::Schema.new(text).resources_for_action(action) }

    let(:action) { CedarPolicy::EntityUid.new("Action", "view") }

    it { is_expected.to eq(["Image"]) }

    context "when the action is a Hash" do
      let(:action) { { type: "Action", id: "view" } }

      it { is_expected.to eq(["Image"]) }
    end

    context "when the action applies to nothing" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "AdminActions") }

      it { is_expected.to eq([]) }
    end

    context "when the schema does not declare the action" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "share") }

      it { is_expected.to be_nil }
    end

    context "when the action is nil" do
      let(:action) { nil }

      it { expect { subject }.to raise_error(ArgumentError, "no implicit conversion of NilClass into EntityUid") }
    end
  end

  describe "#resources_for" do
    subject { CedarPolicy::Schema.new(text).resources_for(action:) }

    let(:action) { CedarPolicy::EntityUid.new("Action", "view") }

    it { is_expected.to eq(["Image"]) }

    context "when the schema does not declare the action" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "share") }

      it { is_expected.to be_nil }
    end

    context "when the action is not given by the keyword" do
      subject { CedarPolicy::Schema.new(text).resources_for(action) }

      it { expect { subject }.to raise_error(ArgumentError, /wrong number of arguments/) }
    end
  end

  describe "#actions_for_principal_and_resource" do
    subject { CedarPolicy::Schema.new(text).actions_for_principal_and_resource(principal, resource) }

    let(:principal) { "User" }
    let(:resource) { "Image" }

    it { is_expected.to contain_exactly(*%w[delete view].map { CedarPolicy::EntityUid.new("Action", _1) }) }

    context "when no action takes the types" do
      let(:resource) { "User" }

      it { is_expected.to eq([]) }
    end

    context "when the schema does not declare the type" do
      let(:principal) { "Admin" }

      it { is_expected.to eq([]) }
    end

    context "when the type does not parse" do
      let(:principal) { "User::" }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the type is not a String" do
      let(:resource) { nil }

      it { expect { subject }.to raise_error(TypeError, /into String/) }
    end
  end

  describe "#actions_for" do
    subject { CedarPolicy::Schema.new(text).actions_for(principal:, resource:) }

    let(:principal) { "User" }
    let(:resource) { "Image" }

    it { is_expected.to contain_exactly(*%w[delete view].map { CedarPolicy::EntityUid.new("Action", _1) }) }

    context "when no action takes the types" do
      let(:resource) { "User" }

      it { is_expected.to eq([]) }
    end

    context "when the types are not given by the keywords" do
      subject { CedarPolicy::Schema.new(text).actions_for(principal, resource) }

      it { expect { subject }.to raise_error(ArgumentError, /wrong number of arguments/) }
    end
  end

  describe "#ancestors" do
    subject { CedarPolicy::Schema.new(text).ancestors(entity_type) }

    let(:entity_type) { "User" }

    it { is_expected.to eq(["Role"]) }

    context "when its parent has a parent" do
      let(:text) { "entity Role; entity Group in [Role]; entity User in [Group];" }

      it { is_expected.to contain_exactly("Group", "Role") }
    end

    context "when the type has no parents" do
      let(:entity_type) { "Role" }

      it { is_expected.to eq([]) }
    end

    context "when the schema does not declare the type" do
      let(:entity_type) { "Admin" }

      it { is_expected.to be_nil }
    end

    context "when the schema is in a namespace" do
      let(:text) { "namespace App { entity Role; entity User in [Role]; }" }
      let(:entity_type) { "App::User" }

      it { is_expected.to eq(["App::Role"]) }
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

  describe "#ancestors_of" do
    subject { CedarPolicy::Schema.new(text).ancestors_of(entity_type) }

    let(:entity_type) { "User" }

    it { is_expected.to eq(["Role"]) }

    context "when the schema does not declare the type" do
      let(:entity_type) { "Admin" }

      it { is_expected.to be_nil }
    end
  end

  describe "#action_entities" do
    subject { CedarPolicy::Schema.new(text).action_entities }

    let(:admin) { CedarPolicy::EntityUid.new("Action", "AdminActions") }

    it { is_expected.to be_a(CedarPolicy::Entities) }

    it do
      is_expected.to contain_exactly(
        have_attributes(uid: admin, parents: Set[]),
        have_attributes(uid: CedarPolicy::EntityUid.new("Action", "view"), parents: Set[admin]),
        have_attributes(uid: CedarPolicy::EntityUid.new("Action", "delete"), parents: Set[admin])
      )
    end

    context "when an action group is in another" do
      let(:text) { "action AdminActions; action ImageActions in [AdminActions]; action view in [ImageActions];" }

      it do
        is_expected.to include(
          have_attributes(
            uid: CedarPolicy::EntityUid.new("Action", "view"),
            parents: Set[CedarPolicy::EntityUid.new("Action", "ImageActions"), admin]
          )
        )
      end
    end

    context "when the schema declares no action" do
      let(:text) { "entity User;" }

      it { is_expected.to be_none }
    end
  end
end
