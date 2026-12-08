# frozen_string_literal: true

RSpec.describe CedarPolicy::Context do
  let(:uid) { CedarPolicy::EntityUid.new("User", "1") }

  subject(:context) { CedarPolicy::Context.new({ owner: uid }) }

  describe "#to_hash" do
    subject { context.to_hash }

    it { is_expected.to eq(owner: uid) }

    context "with a hash-convertible context" do
      subject { CedarPolicy::Context.new(instance_double(Hash, to_hash: { mfa: true })).to_hash }

      it { is_expected.to eq(mfa: true) }
    end
  end

  describe "#as_json" do
    subject { context.as_json }

    it { is_expected.to eq(owner: uid) }
  end

  describe "#to_json" do
    subject { JSON.parse(context.to_json) }

    it { is_expected.to eq("owner" => { "__entity" => { "type" => "User", "id" => "1" } }) }
  end
end
