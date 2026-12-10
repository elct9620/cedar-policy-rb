# frozen_string_literal: true

require_relative "../support/depth_limit"

RSpec.describe CedarPolicy::Template do
  describe ".new" do
    context "when the source is a template" do
      subject { described_class.new("permit (principal == ?principal, action, resource);") }

      it { is_expected.to have_attributes(id: "policy0") }
    end

    context "when an id is given" do
      subject { described_class.new("permit (principal == ?principal, action, resource);", id: "Owner") }

      it { is_expected.to have_attributes(id: "Owner") }
    end

    context "when the source is a static policy" do
      subject { described_class.new("permit (principal, action, resource);") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the source is invalid" do
      subject { described_class.new("invalid") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end
  end

  describe ".from_json" do
    let(:template_json) do
      JSON.generate(
        effect: "permit",
        principal: { op: "==", slot: "?principal" },
        action: { op: "All" },
        resource: { op: "All" },
        conditions: []
      )
    end

    context "when an id is given" do
      subject { described_class.from_json(template_json, id: "Owner") }

      it { is_expected.to have_attributes(id: "Owner") }
    end

    context "when the JSON is malformed" do
      subject { described_class.from_json("{") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the JSON is a static policy" do
      subject do
        described_class.from_json(JSON.generate(JSON.parse(template_json).merge("principal" => { op: "All" })))
      end

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end
  end

  describe "depth limit" do
    let(:scope) { "principal == ?principal, action, resource" }

    context "when parsing the Cedar Language" do
      let(:parse) do
        ->(depth, **options) { described_class.new(DepthLimit.attribute_chain(depth, scope:), **options) }
      end
      let(:parse_deepest) do
        -> { described_class.new(DepthLimit.conjunction(CedarPolicy::DEFAULT_DEPTH_LIMIT, scope:)) }
      end

      it_behaves_like "a parser with a depth limit"
      it_behaves_like "a parser with the default depth limit"
    end

    context "when parsing JSON" do
      let(:principal) { { op: "==", slot: "?principal" } }
      let(:parse) do
        lambda do |depth, **options|
          described_class.from_json(DepthLimit.attribute_chain_json(depth, principal:), **options)
        end
      end

      it_behaves_like "a parser with a depth limit"
    end
  end

  describe "#as_json" do
    subject(:template) { described_class.new("permit (principal == ?principal, action, resource);") }

    it { expect(template.as_json).to include("principal" => { "op" => "==", "slot" => "?principal" }) }
    it { expect(described_class.from_json(template.to_json).as_json).to eq(template.as_json) }
  end

  describe "#to_cedar" do
    subject(:template) { described_class.new(source) }

    let(:source) { "permit (principal == ?principal, action, resource);" }

    it { expect(template.to_cedar).to eq(source) }
    it { expect(template.to_s).to eq(source) }
  end

  describe "#with_id" do
    subject(:template) { described_class.new("@id(\"Owner\") permit (principal == ?principal, action, resource);") }

    it "returns the template under the new id" do
      expect(template.with_id("owner#0")).to have_attributes(id: "owner#0", annotations: { "id" => "Owner" })
    end

    it "keeps the original id" do
      template.with_id("owner#0")
      expect(template.id).to eq("policy0")
    end
  end

  describe "#effect" do
    subject(:template) { described_class.new("#{effect} (principal == ?principal, action, resource);") }

    context "when the template permits" do
      let(:effect) { "permit" }

      it { is_expected.to have_attributes(effect: :permit) }
      it { is_expected.to be_permit }
      it { is_expected.not_to be_forbid }
    end

    context "when the template forbids" do
      let(:effect) { "forbid" }

      it { is_expected.to have_attributes(effect: :forbid) }
      it { is_expected.not_to be_permit }
      it { is_expected.to be_forbid }
    end
  end

  describe "#non_scope_constraint?" do
    subject(:template) { described_class.new("permit (principal == ?principal, action, resource)#{conditions};") }

    context "when the template has only its scope" do
      let(:conditions) { "" }

      it { is_expected.not_to be_non_scope_constraint }
    end

    context "when the template has a when clause" do
      let(:conditions) { ' when { principal.role == "admin" }' }

      it { is_expected.to be_non_scope_constraint }
    end

    context "when the template has an unless clause" do
      let(:conditions) { ' unless { principal.role == "admin" }' }

      it { is_expected.to be_non_scope_constraint }
    end
  end

  describe "#conditions?" do
    subject(:template) { described_class.new("permit (principal == ?principal, action, resource)#{conditions};") }

    context "when the template has only its scope" do
      let(:conditions) { "" }

      it { is_expected.not_to be_conditions }
    end

    context "when the template has a when clause" do
      let(:conditions) { ' when { principal.role == "admin" }' }

      it { is_expected.to be_conditions }
    end

    context "when the template has an unless clause" do
      let(:conditions) { ' unless { principal.role == "admin" }' }

      it { is_expected.to be_conditions }
    end
  end

  describe "#principal_constraint" do
    subject { described_class.new("permit (#{scope}, action, resource == ?resource);").principal_constraint }

    let(:role) { CedarPolicy::EntityUid.new("Role", "Admin") }

    {
      "principal" => [:any, nil, nil, false],
      "principal == ?principal" => [:eq, nil, nil, true],
      "principal == Role::\"Admin\"" => [:eq, nil, :role, false],
      "principal in ?principal" => [:in, nil, nil, true],
      "principal in Role::\"Admin\"" => [:in, nil, :role, false],
      "principal is User" => [:is, "User", nil, false],
      "principal is User in ?principal" => [:is_in, "User", nil, true],
      "principal is User in Role::\"Admin\"" => [:is_in, "User", :role, false]
    }.each do |source, (operator, entity_type, entity, slot)|
      context "when the scope is `#{source}`" do
        let(:scope) { source }

        it do
          expect(subject).to eq(
            CedarPolicy::TemplatePrincipalConstraint.new(
              operator: operator, entity_type: entity_type, entity: entity && public_send(entity)
            )
          )
        end

        it { is_expected.to have_attributes(slot?: slot) }
      end
    end
  end

  describe "#action_constraint" do
    subject do
      described_class.new("permit (principal == ?principal, #{scope}, resource);").action_constraint
    end

    let(:view) { CedarPolicy::EntityUid.new("Action", "view") }
    let(:edit) { CedarPolicy::EntityUid.new("Action", "edit") }

    {
      "action" => [:any, []],
      "action == Action::\"view\"" => [:eq, %i[view]],
      "action in [Action::\"view\", Action::\"edit\"]" => [:in, %i[view edit]]
    }.each do |source, (operator, entities)|
      context "when the scope is `#{source}`" do
        let(:scope) { source }

        it do
          expect(subject).to eq(
            CedarPolicy::ActionConstraint.new(operator: operator, entities: entities.map { public_send(_1) })
          )
        end
      end
    end
  end

  describe "#resource_constraint" do
    subject { described_class.new("permit (principal == ?principal, action, #{scope});").resource_constraint }

    let(:folder) { CedarPolicy::EntityUid.new("Folder", "Shared") }

    {
      "resource" => [:any, nil, nil, false],
      "resource == ?resource" => [:eq, nil, nil, true],
      "resource == Folder::\"Shared\"" => [:eq, nil, :folder, false],
      "resource in ?resource" => [:in, nil, nil, true],
      "resource in Folder::\"Shared\"" => [:in, nil, :folder, false],
      "resource is Document" => [:is, "Document", nil, false],
      "resource is Document in ?resource" => [:is_in, "Document", nil, true],
      "resource is Document in Folder::\"Shared\"" => [:is_in, "Document", :folder, false]
    }.each do |source, (operator, entity_type, entity, slot)|
      context "when the scope is `#{source}`" do
        let(:scope) { source }

        it do
          expect(subject).to eq(
            CedarPolicy::TemplateResourceConstraint.new(
              operator: operator, entity_type: entity_type, entity: entity && public_send(entity)
            )
          )
        end

        it { is_expected.to have_attributes(slot?: slot) }
      end
    end
  end
end
