# frozen_string_literal: true

RSpec.describe CedarPolicy::Entity do
  let(:uid) { CedarPolicy::EntityUid.new("User", 1) }
  subject(:entity) { CedarPolicy::Entity.new(uid) }

  it { is_expected.to have_attributes(uid: CedarPolicy::EntityUid.new("User", 1)) }
  it { is_expected.to have_attributes(attrs: {}) }
  it { is_expected.to have_attributes(parents: []) }
  it { is_expected.to have_attributes(tags: {}) }

  describe "with invalid euid" do
    let(:uid) { "1" }

    it { expect { entity }.to raise_error(ArgumentError) }
  end

  describe "with hash euid" do
    let(:uid) { { type: "User", id: 1 } }

    it { is_expected.to have_attributes(uid: CedarPolicy::EntityUid.new("User", 1)) }
  end

  describe "with tags" do
    subject(:entity) { CedarPolicy::Entity.new(uid, tags: { level: 1 }) }

    it { is_expected.to have_attributes(tags: { level: 1 }) }
  end

  describe "#eql?" do
    let(:other) { CedarPolicy::Entity.new(uid) }

    it { is_expected.to be_eql(other) }
  end

  describe "#to_hash" do
    subject { entity.to_hash }

    it { is_expected.to include(uid: CedarPolicy::EntityUid.new("User", 1)) }
    it { is_expected.to include(attrs: {}) }
    it { is_expected.to include(parents: []) }
    it { is_expected.to include(tags: {}) }
  end
end
