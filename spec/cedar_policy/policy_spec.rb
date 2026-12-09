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
end
