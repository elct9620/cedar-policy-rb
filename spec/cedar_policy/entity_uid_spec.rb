# frozen_string_literal: true

RSpec.describe CedarPolicy::EntityUid do
  subject(:uid) { CedarPolicy::EntityUid.new("User", 1) }

  describe "with nested namespace" do
    subject(:uid) { CedarPolicy::EntityUid.new("User::Admin", 1) }

    it { is_expected.to have_attributes(type_name: "User::Admin") }
    it { is_expected.to have_attributes(id: "1") }
  end

  describe "#==" do
    let(:other) { CedarPolicy::EntityUid.new("User", 1) }

    it { is_expected.to eq(other) }
  end

  describe "#eql?" do
    let(:other) { CedarPolicy::EntityUid.new("User", 1) }

    it { is_expected.to be_eql(other) }
  end

  describe "#to_s" do
    subject { uid.to_s }

    it { is_expected.to eq('User::"1"') }
  end

  describe "#to_hash" do
    subject { uid.to_hash }

    it { is_expected.to include(type: "User") }
    it { is_expected.to include(id: "1") }
  end

  describe "#as_json" do
    subject { uid.as_json }

    it { is_expected.to eq("__entity" => { "type" => "User", "id" => "1" }) }
  end

  describe "#to_json" do
    subject { JSON.parse(uid.to_json) }

    it { is_expected.to eq("__entity" => { "type" => "User", "id" => "1" }) }
  end
end
