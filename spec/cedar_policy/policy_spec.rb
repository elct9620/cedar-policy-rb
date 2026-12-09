# frozen_string_literal: true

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

      it { expect { subject }.to raise_error(CedarPolicy::ParseError) }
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
end
