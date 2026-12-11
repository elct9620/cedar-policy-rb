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

    it { is_expected.to eq("owner" => { "__entity" => { "type" => "User", "id" => "1" } }) }

    context "with a value of a Cedar extension type" do
      let(:context) { CedarPolicy::Context.new({ ttl: CedarPolicy::Duration.new("1h"), at: Time.utc(2026) }) }

      it { is_expected.to eq(JSON.parse(context.to_json)) }
      it { is_expected.to include("ttl" => { "__extn" => { "fn" => "duration", "arg" => "1h" } }) }
      it { is_expected.to include("at" => { "__extn" => { "fn" => "datetime", "arg" => "2026-01-01T00:00:00.000Z" } }) }
    end

    context "with a value that has no JSON form" do
      let(:context) { CedarPolicy::Context.new({ roles: Set["admin"] }) }

      it { expect { context.as_json }.to raise_error(JSON::GeneratorError) }
    end
  end

  describe "#to_json" do
    subject { JSON.parse(context.to_json) }

    it { is_expected.to eq("owner" => { "__entity" => { "type" => "User", "id" => "1" } }) }

    context "when nested in another value" do
      subject { JSON.parse({ context: CedarPolicy::Context.new({ at: Time.utc(2026) }) }.to_json) }

      it {
        is_expected.to eq("context" => { "at" => { "__extn" => { "fn" => "datetime",
                                                                 "arg" => "2026-01-01T00:00:00.000Z" } } })
      }
    end
  end
end
