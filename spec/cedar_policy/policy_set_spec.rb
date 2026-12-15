# frozen_string_literal: true

require_relative "../support/depth_limit"

RSpec.describe CedarPolicy::PolicySet do
  subject { CedarPolicy::PolicySet.new }

  it { is_expected.to be_empty }

  describe "with policy string" do
    subject { CedarPolicy::PolicySet.new(policy_str) }

    context "when the policy string is empty" do
      let(:policy_str) { "" }

      it { is_expected.to be_empty }
    end

    context "when the policy string is invalid" do
      let(:policy_str) { "invalid" }

      it "raises an error" do
        expect { subject }.to raise_error(CedarPolicy::ParseError)
      end
    end

    context "when the policy string is valid" do
      let(:policy_str) do
        <<~POLICY
          permit (
            principal,
            action,
            resource
          );
        POLICY
      end

      it { is_expected.not_to be_empty }
    end
  end

  describe ".from_json" do
    subject { CedarPolicy::PolicySet.from_json(policy_json) }

    context "when the policy JSON is invalid" do
      let(:policy_json) { "{}" }

      it "raises an error" do
        expect { subject }.to raise_error(CedarPolicy::ParseError)
      end
    end

    context "when the policy JSON is valid" do
      let(:policy_json) do
        JSON.generate(
          staticPolicies: {
            TestPolicy: {
              effect: "permit",
              principal: { op: "All" },
              action: { op: "All" },
              resource: { op: "All" },
              conditions: []
            }
          },
          templates: {},
          templateLinks: []
        )
      end

      it { is_expected.not_to be_empty }
      it { expect(subject["TestPolicy"]).to have_attributes(id: "TestPolicy") }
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
        lambda do |depth, **options|
          policy = JSON.parse(DepthLimit.attribute_chain_json(depth))
          described_class.from_json(
            JSON.generate(staticPolicies: { deep: policy }, templates: {}, templateLinks: []), **options
          )
        end
      end

      it_behaves_like "a parser with a depth limit"
    end
  end

  describe "#as_json" do
    subject(:policy_set) do
      described_class.new("permit (principal, action, resource); permit (principal == ?principal, action, resource);")
    end

    let(:alice) { CedarPolicy::EntityUid.new("User", "alice") }
    let(:restored) { described_class.from_json(policy_set.to_json) }

    before { policy_set.link("policy1", "alice", principal: alice) }

    it { expect(policy_set.as_json).to include("staticPolicies", "templates", "templateLinks") }
    it { expect(restored.map(&:id)).to match_array(policy_set.map(&:id)) }
    it { expect(restored.templates.map(&:id)).to eq(["policy1"]) }
    it { expect(restored["alice"]).to have_attributes(template_id: "policy1", template_links: { principal: alice }) }
  end

  describe "#to_cedar" do
    subject(:policy_set) do
      described_class.new("permit (principal, action, resource); permit (principal == ?principal, action, resource);")
    end

    it { expect(described_class.new(policy_set.to_cedar).map(&:id)).to eq(policy_set.map(&:id)) }
    it { expect(policy_set.to_s).to be_a(String) }

    context "when a policy is linked to a template" do
      before { policy_set.link("policy1", "alice", principal: CedarPolicy::EntityUid.new("User", "alice")) }

      it { expect(policy_set.to_cedar).to be_nil }
      it { expect(policy_set.to_s).to include('permit(principal == User::"alice", action, resource);') }
    end
  end

  describe "#each" do
    subject(:policy_set) { CedarPolicy::PolicySet.new(policy_str) }

    let(:policy_str) do
      <<~POLICY
        permit (principal, action, resource);
        forbid (principal, action, resource);
      POLICY
    end

    it "yields each policy in the order of the source" do
      expect { |block| policy_set.each(&block) }.to yield_successive_args(
        have_attributes(id: "policy0"), have_attributes(id: "policy1")
      )
    end

    it "returns an enumerator without a block" do
      expect(policy_set.each.with_index.map { |policy, index| [policy.id, index] })
        .to eq([["policy0", 0], ["policy1", 1]])
    end

    it { is_expected.to be_a(Enumerable) }

    it "visits only the policies present when it starts" do
      visited = []
      policy_set.each do |policy|
        visited << policy.id
        policy_set.add(policy.with_id("#{policy.id}-copy"))
      end
      expect(visited).to eq(%w[policy0 policy1])
    end

    it "skips a policy removed while it walks" do
      visited = []
      policy_set.each do |policy|
        visited << policy.id
        policy_set.remove("policy1") if policy.id == "policy0"
      end
      expect(visited).to eq(["policy0"])
    end
  end

  describe "#add" do
    subject(:policy_set) { CedarPolicy::PolicySet.new }

    let(:policy) { CedarPolicy::Policy.new("permit (principal, action, resource);", id: "AllowAll") }

    it "returns the policy set" do
      expect(policy_set.add(policy)).to be(policy_set)
    end

    it "makes the policy findable by its id" do
      policy_set.add(policy)
      expect(policy_set["AllowAll"]).to have_attributes(id: "AllowAll")
    end

    context "when the id is already in the set" do
      before { policy_set.add(policy) }

      it { expect { policy_set.add(policy) }.to raise_error(CedarPolicy::PolicySetError, /AllowAll/) }
    end

    context "when the policy is linked to a template" do
      let(:policy) do
        json = JSON.generate(
          staticPolicies: {},
          templates: {
            Template: {
              effect: "permit",
              principal: { op: "==", slot: "?principal" },
              action: { op: "All" },
              resource: { op: "All" },
              conditions: []
            }
          },
          templateLinks: [
            { templateId: "Template", newId: "Linked", values: { "?principal" => { type: "User", id: "1" } } }
          ]
        )
        CedarPolicy::PolicySet.from_json(json)["Linked"]
      end

      it { expect { policy_set.add(policy) }.to raise_error(CedarPolicy::PolicySetError) }
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it { expect { policy_set.add(policy) }.to raise_error(FrozenError) }
    end
  end

  describe "#remove" do
    subject(:policy_set) { CedarPolicy::PolicySet.new("permit (principal, action, resource);") }

    it "returns the removed policy" do
      expect(policy_set.remove("policy0")).to have_attributes(id: "policy0")
    end

    it "takes the policy out of the set" do
      policy_set.remove("policy0")
      expect(policy_set).to be_empty
    end

    context "when the id is not in the set" do
      it { expect { policy_set.remove("missing") }.to raise_error(CedarPolicy::PolicySetError, /missing/) }
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it { expect { policy_set.remove("policy0") }.to raise_error(FrozenError) }
    end
  end

  describe "#policy" do
    subject { CedarPolicy::PolicySet.new(policy_str).policy("policy0") }

    context "when the policy has annotations" do
      let(:policy_str) do
        <<~POLICY
          @id("TestPermitPolicy")
          @advice
          permit (principal, action, resource);
        POLICY
      end

      it { is_expected.to have_attributes(id: "policy0", annotations: { "advice" => "", "id" => "TestPermitPolicy" }) }
    end

    context "when the policy has no annotations" do
      let(:policy_str) { "permit (principal, action, resource);" }

      it { is_expected.to have_attributes(id: "policy0", annotations: {}) }
    end

    context "when the policy does not exist" do
      let(:policy_str) { "" }

      it { is_expected.to be_nil }
    end

    context "when the id is a template" do
      let(:policy_str) { "permit (principal == ?principal, action, resource);" }

      it { is_expected.to be_nil }
    end
  end

  describe "#[]" do
    subject { CedarPolicy::PolicySet.new(policy_str)["policy0"] }

    context "when the policy exists" do
      let(:policy_str) { "permit (principal, action, resource);" }

      it { is_expected.to have_attributes(id: "policy0") }
    end

    context "when the policy does not exist" do
      let(:policy_str) { "" }

      it { is_expected.to be_nil }
    end
  end

  describe "#add_template" do
    subject(:policy_set) { CedarPolicy::PolicySet.new }

    let(:template) { CedarPolicy::Template.new("permit (principal == ?principal, action, resource);", id: "Owner") }

    it "returns the policy set" do
      expect(policy_set.add_template(template)).to be(policy_set)
    end

    it "makes the template findable by its id" do
      policy_set.add_template(template)
      expect(policy_set.template("Owner")).to have_attributes(id: "Owner")
    end

    it "keeps the template out of the policies" do
      policy_set.add_template(template)
      expect(policy_set).to be_none
    end

    context "when the id is already in the set" do
      before { policy_set.add_template(template) }

      it { expect { policy_set.add_template(template) }.to raise_error(CedarPolicy::PolicySetError, /Owner/) }
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it { expect { policy_set.add_template(template) }.to raise_error(FrozenError) }
    end
  end

  describe "#templates" do
    subject { CedarPolicy::PolicySet.new(policy_str).templates }

    let(:policy_str) do
      <<~POLICY
        permit (principal == ?principal, action, resource);
        permit (principal, action, resource);
        forbid (principal in ?principal, action, resource);
      POLICY
    end

    it "returns the templates only, in the order of the source" do
      expect(subject).to match(
        [
          an_instance_of(CedarPolicy::Template).and(have_attributes(id: "policy0")),
          an_instance_of(CedarPolicy::Template).and(have_attributes(id: "policy2"))
        ]
      )
    end

    context "when templates are added" do
      subject(:policy_set) { CedarPolicy::PolicySet.new }

      it "returns them in the order they were added" do
        %w[z a m].each do |id|
          policy_set.add_template(CedarPolicy::Template.new("permit (principal == ?principal, action, resource);", id:))
        end
        expect(policy_set.templates.map(&:id)).to eq(%w[z a m])
      end
    end

    context "when the set has no template" do
      let(:policy_str) { "permit (principal, action, resource);" }

      it { is_expected.to eq([]) }
    end
  end

  describe "#template" do
    subject { CedarPolicy::PolicySet.new(policy_str).template("policy0") }

    context "when the template exists" do
      let(:policy_str) { "@id(\"Owner\") permit (principal == ?principal, action, resource);" }

      it { is_expected.to have_attributes(id: "policy0", annotations: { "id" => "Owner" }) }
    end

    context "when the id is a static policy" do
      let(:policy_str) { "permit (principal, action, resource);" }

      it { is_expected.to be_nil }
    end
  end

  describe "#link" do
    subject(:policy_set) { CedarPolicy::PolicySet.new(policy_str) }

    let(:policy_str) { "permit (principal == ?principal, action, resource in ?resource);" }
    let(:agent) { CedarPolicy::EntityUid.new("Agent", "responder") }
    let(:folder) { CedarPolicy::EntityUid.new("Folder", "inbox") }

    it "returns the policy set" do
      expect(policy_set.link("policy0", "policy0@responder", principal: agent, resource: folder)).to be(policy_set)
    end

    it "adds the linked policy with the slots filled" do
      policy_set.link("policy0", "policy0@responder", principal: agent, resource: { type: "Folder", id: "inbox" })
      expect(policy_set["policy0@responder"].principal_constraint).to eq(
        CedarPolicy::PrincipalConstraint.new(operator: :eq, entity_type: nil, entity: agent)
      )
    end

    it "authorizes as the template with the slots filled" do
      policy_set.link("policy0", "policy0@responder", principal: agent, resource: folder)
      request = CedarPolicy::Request.new(agent, CedarPolicy::EntityUid.new("Action", "view"), folder, {})
      response = CedarPolicy::Authorizer.new.authorize(request, policy_set, CedarPolicy::Entities.new)
      expect(response).to have_attributes(decision: :allow)
    end

    context "when a slot is left unfilled" do
      it do
        expect { policy_set.link("policy0", "policy0@responder", principal: agent) }
          .to raise_error(CedarPolicy::PolicySetError, /not provided as arguments: \?resource/)
      end
    end

    context "when a slot is given nil" do
      it do
        expect { policy_set.link("policy0", "policy0@responder", principal: agent, resource: nil) }
          .to raise_error(CedarPolicy::PolicySetError)
      end
    end

    context "when the template has no slot for a keyword given nil" do
      let(:policy_str) { "permit (principal == ?principal, action, resource);" }

      it "links as if the keyword were not given" do
        policy_set.link("policy0", "policy0@responder", principal: agent, resource: nil)
        expect(policy_set["policy0@responder"].principal_constraint).to eq(
          CedarPolicy::PrincipalConstraint.new(operator: :eq, entity_type: nil, entity: agent)
        )
      end
    end

    context "when the template does not exist" do
      it do
        expect { policy_set.link("missing", "linked", principal: agent, resource: folder) }
          .to raise_error(CedarPolicy::PolicySetError)
      end
    end

    context "when the new id is already in the set" do
      before { policy_set.link("policy0", "linked", principal: agent, resource: folder) }

      it do
        expect { policy_set.link("policy0", "linked", principal: agent, resource: folder) }
          .to raise_error(CedarPolicy::PolicySetError)
      end
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it do
        expect { policy_set.link("policy0", "linked", principal: agent, resource: folder) }
          .to raise_error(FrozenError)
      end
    end
  end

  describe "#unlink" do
    subject(:policy_set) do
      CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource);")
                            .link("policy0", "linked", principal: CedarPolicy::EntityUid.new("Agent", "responder"))
    end

    it "returns the unlinked policy" do
      expect(policy_set.unlink("linked")).to have_attributes(id: "linked")
    end

    it "takes the policy out of the set and keeps the template" do
      policy_set.unlink("linked")
      expect([policy_set.to_a, policy_set.templates.map(&:id)]).to eq([[], ["policy0"]])
    end

    context "when the id is a static policy" do
      subject(:policy_set) { CedarPolicy::PolicySet.new("permit (principal, action, resource);") }

      it { expect { policy_set.unlink("policy0") }.to raise_error(CedarPolicy::PolicySetError, /policy0/) }
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it { expect { policy_set.unlink("linked") }.to raise_error(FrozenError) }
    end
  end

  describe "#remove with a linked policy" do
    subject(:policy_set) do
      CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource);")
                            .link("policy0", "linked", principal: CedarPolicy::EntityUid.new("Agent", "responder"))
    end

    it { expect { policy_set.remove("linked") }.to raise_error(CedarPolicy::PolicySetError, /linked/) }
  end

  describe "#remove_template" do
    subject(:policy_set) { CedarPolicy::PolicySet.new("permit (principal == ?principal, action, resource);") }

    it "returns the removed template" do
      expect(policy_set.remove_template("policy0")).to have_attributes(id: "policy0")
    end

    it "takes the template out of the set" do
      policy_set.remove_template("policy0")
      expect(policy_set.templates).to eq([])
    end

    context "when a policy is linked to the template" do
      before { policy_set.link("policy0", "linked", principal: CedarPolicy::EntityUid.new("Agent", "responder")) }

      it { expect { policy_set.remove_template("policy0") }.to raise_error(CedarPolicy::PolicySetError, /policy0/) }
    end

    context "when the id is a static policy" do
      subject(:policy_set) { CedarPolicy::PolicySet.new("permit (principal, action, resource);") }

      it { expect { policy_set.remove_template("policy0") }.to raise_error(CedarPolicy::PolicySetError, /policy0/) }
    end

    context "when the policy set is frozen" do
      before { policy_set.freeze }

      it { expect { policy_set.remove_template("policy0") }.to raise_error(FrozenError) }
    end
  end
end
