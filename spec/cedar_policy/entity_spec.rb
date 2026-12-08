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

  describe "#as_json" do
    subject { entity.as_json }

    it { is_expected.to eq(entity.to_hash) }
  end

  describe "#to_json" do
    subject(:entity) { CedarPolicy::Entity.new(uid, attrs: { owner: uid }) }

    it "writes entity references in the __entity form" do
      expect(JSON.parse(entity.to_json)).to include(
        "uid" => { "__entity" => { "type" => "User", "id" => "1" } },
        "attrs" => { "owner" => { "__entity" => { "type" => "User", "id" => "1" } } }
      )
    end

    it "keeps the caller's generator options" do
      expect(JSON.pretty_generate(entity)).to include(%(\n  "uid": {\n    "__entity": {))
    end
  end
end
