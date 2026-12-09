# frozen_string_literal: true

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
end
