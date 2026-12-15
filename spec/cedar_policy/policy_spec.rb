# frozen_string_literal: true

require_relative "../support/depth_limit"

RSpec.describe CedarPolicy::Policy do
  describe ".new" do
    context "when the source is a single static policy" do
      subject { described_class.new("permit (principal, action, resource);") }

      it { is_expected.to have_attributes(id: "policy0") }
    end

    context "when an id is given" do
      subject { described_class.new("permit (principal, action, resource);", id: "AllowAll") }

      it { is_expected.to have_attributes(id: "AllowAll") }
    end

    context "when the source is invalid" do
      subject { described_class.new("invalid") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the source has more than one policy" do
      subject { described_class.new("permit (principal, action, resource); forbid (principal, action, resource);") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the source is a template" do
      subject { described_class.new("permit (principal == ?principal, action, resource);") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end
  end

  describe ".from_json" do
    let(:policy_json) do
      JSON.generate(
        effect: "permit",
        principal: { op: "All" },
        action: { op: "All" },
        resource: { op: "All" },
        conditions: []
      )
    end

    context "when an id is given" do
      subject { described_class.from_json(policy_json, id: "AllowAll") }

      it { is_expected.to have_attributes(id: "AllowAll") }
    end

    context "when the JSON is malformed" do
      subject { described_class.from_json("{") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end

    context "when the JSON is not a policy" do
      subject { described_class.from_json("{}") }

      it { expect { subject }.to raise_error(CedarPolicy::ParseError, /missing field/) }
    end

    context "when the JSON is a template" do
      subject do
        described_class.from_json(
          JSON.generate(JSON.parse(policy_json).merge("principal" => { op: "==", slot: "?principal" }))
        )
      end

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
    end
  end

  describe "depth limit" do
    context "when parsing the Cedar Language" do
      let(:parse) { ->(depth, **options) { described_class.new(DepthLimit.attribute_chain(depth), **options) } }
      let(:parse_deepest) { -> { described_class.new(DepthLimit.conjunction(CedarPolicy::DEFAULT_DEPTH_LIMIT)) } }

      it_behaves_like "a parser with a depth limit"
      it_behaves_like "a parser with the default depth limit"
    end

    context "when parsing JSON" do
      let(:parse) do
        ->(depth, **options) { described_class.from_json(DepthLimit.attribute_chain_json(depth), **options) }
      end

      it_behaves_like "a parser with a depth limit"
    end
  end

  describe "#as_json" do
    subject(:policy) do
      described_class.new('@id("A") permit (principal in Role::"Admin", action, resource) when { principal.age > 18 };')
    end

    it { expect(policy.as_json).to include("effect" => "permit", "annotations" => { "id" => "A" }) }
    it { expect(described_class.from_json(policy.to_json).as_json).to eq(policy.as_json) }
    it { expect(JSON.parse(JSON.generate([policy]))).to eq([policy.as_json]) }
  end

  describe "#to_cedar" do
    let(:source) { "permit (principal, action, resource) when { principal.age > 18 };" }

    context "when the policy is parsed from text" do
      subject(:policy) { described_class.new(source) }

      it { expect(policy.to_cedar).to eq(source) }
      it { expect(policy.to_s).to eq(policy.to_cedar) }
    end

    context "when the policy is parsed from JSON" do
      subject(:policy) { described_class.from_json(described_class.new(source).to_json) }

      it { expect { described_class.new(policy.to_cedar) }.not_to raise_error }
      it { expect(described_class.new(policy.to_s).as_json).to eq(policy.as_json) }
    end

    context "when the policy is linked to a template" do
      subject(:policy) do
        CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource);")
                              .link("policy0", "alice", principal: CedarPolicy::EntityUid.new("User", "alice"))
                              .policy("alice")
      end

      it { expect(policy.to_cedar).to be_nil }
      it { expect(policy.to_s).to eq('permit(principal == User::"alice", action, resource);') }
    end
  end

  describe "#with_id" do
    subject(:policy) { described_class.new("@id(\"AllowAll\") permit (principal, action, resource);") }

    it "returns the policy under the new id" do
      expect(policy.with_id("allow#0")).to have_attributes(id: "allow#0", annotations: { "id" => "AllowAll" })
    end

    it "keeps the original id" do
      policy.with_id("allow#0")
      expect(policy.id).to eq("policy0")
    end
  end

  describe "#entity_literals" do
    subject { described_class.new(source).entity_literals }

    let(:source) do
      <<~'POLICY'
        permit (principal in Role::"Admin", action == Action::"view", resource)
        when { resource.owner == User::"a\"b" }
        unless { principal in Group::"Banned" };
      POLICY
    end

    it "returns the entities in the scope, when and unless" do
      expect(subject).to contain_exactly(
        CedarPolicy::EntityUid.new("Role", "Admin"),
        CedarPolicy::EntityUid.new("Action", "view"),
        CedarPolicy::EntityUid.new("User", "a\"b"),
        CedarPolicy::EntityUid.new("Group", "Banned")
      )
    end
  end

  describe "#principal_constraint" do
    subject { described_class.new("permit (#{scope}, action, resource);").principal_constraint }

    let(:role) { CedarPolicy::EntityUid.new("Role", "Admin") }

    {
      "principal" => [:any, nil, nil],
      "principal == Role::\"Admin\"" => [:eq, nil, :role],
      "principal in Role::\"Admin\"" => [:in, nil, :role],
      "principal is User" => [:is, "User", nil],
      "principal is User in Role::\"Admin\"" => [:is_in, "User", :role]
    }.each do |source, (operator, entity_type, entity)|
      context "when the scope is `#{source}`" do
        let(:scope) { source }

        it do
          expect(subject).to eq(
            CedarPolicy::PrincipalConstraint.new(
              operator: operator, entity_type: entity_type, entity: entity && public_send(entity)
            )
          )
        end
      end
    end
  end

  describe "#action_constraint" do
    subject { described_class.new("permit (principal, #{scope}, resource);").action_constraint }

    let(:view) { CedarPolicy::EntityUid.new("Action", "view") }
    let(:edit) { CedarPolicy::EntityUid.new("Action", "edit") }

    {
      "action" => [:any, []],
      "action == Action::\"view\"" => [:eq, %i[view]],
      "action in Action::\"view\"" => [:in, %i[view]],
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
    subject { described_class.new("permit (principal, action, #{scope});").resource_constraint }

    let(:folder) { CedarPolicy::EntityUid.new("Folder", "Shared") }

    {
      "resource" => [:any, nil, nil],
      "resource == Folder::\"Shared\"" => [:eq, nil, :folder],
      "resource in Folder::\"Shared\"" => [:in, nil, :folder],
      "resource is Document" => [:is, "Document", nil],
      "resource is Document in Folder::\"Shared\"" => [:is_in, "Document", :folder]
    }.each do |source, (operator, entity_type, entity)|
      context "when the scope is `#{source}`" do
        let(:scope) { source }

        it do
          expect(subject).to eq(
            CedarPolicy::ResourceConstraint.new(
              operator: operator, entity_type: entity_type, entity: entity && public_send(entity)
            )
          )
        end
      end
    end
  end

  describe "#effect" do
    subject(:policy) { described_class.new("#{effect} (principal, action, resource);") }

    context "when the policy permits" do
      let(:effect) { "permit" }

      it { is_expected.to have_attributes(effect: :permit) }
      it { is_expected.to be_permit }
      it { is_expected.not_to be_forbid }
    end

    context "when the policy forbids" do
      let(:effect) { "forbid" }

      it { is_expected.to have_attributes(effect: :forbid) }
      it { is_expected.not_to be_permit }
      it { is_expected.to be_forbid }
    end
  end

  describe "#non_scope_constraint?" do
    subject(:policy) { described_class.new("permit (principal, action, resource)#{conditions};") }

    context "when the policy has only its scope" do
      let(:conditions) { "" }

      it { is_expected.not_to be_non_scope_constraint }
    end

    context "when the policy has a when clause" do
      let(:conditions) { ' when { principal.role == "admin" }' }

      it { is_expected.to be_non_scope_constraint }
    end

    context "when the policy has an unless clause" do
      let(:conditions) { ' unless { principal.role == "admin" }' }

      it { is_expected.to be_non_scope_constraint }
    end
  end

  describe "#conditions?" do
    subject(:policy) { described_class.new("permit (principal, action, resource)#{conditions};") }

    context "when the policy has only its scope" do
      let(:conditions) { "" }

      it { is_expected.not_to be_conditions }
    end

    context "when the policy has a when clause" do
      let(:conditions) { ' when { principal.role == "admin" }' }

      it { is_expected.to be_conditions }
    end

    context "when the policy has an unless clause" do
      let(:conditions) { ' unless { principal.role == "admin" }' }

      it { is_expected.to be_conditions }
    end
  end

  context "when the policy is linked to a template" do
    subject(:policy) do
      CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource in ?resource);")
                            .link("policy0", "linked", principal: agent, resource: folder)["linked"]
    end

    let(:agent) { CedarPolicy::EntityUid.new("Agent", "responder") }
    let(:folder) { CedarPolicy::EntityUid.new("Folder", "inbox") }

    it { is_expected.not_to be_static }
    it { is_expected.to have_attributes(template_id: "policy0") }
    it { is_expected.to have_attributes(template_links: { principal: agent, resource: folder }) }

    it "keys the slots in Cedar's order" do
      expect(policy.template_links.keys).to eq(%i[principal resource])
    end

    it "links again from its template links" do
      policy_set = CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource in ?resource);")
      policy_set.link(policy.template_id, "again", **policy.template_links)
      expect(policy_set["again"].template_links).to eq(policy.template_links)
    end
  end

  context "when the policy is static" do
    subject(:policy) { described_class.new("permit (principal, action, resource);") }

    it { is_expected.to be_static }
    it { is_expected.to have_attributes(template_id: nil, template_links: nil) }
  end
end
