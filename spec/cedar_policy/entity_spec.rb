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

    it { expect { entity }.to raise_error(ArgumentError, "no implicit conversion of String into EntityUid") }
  end

  describe "with hash euid" do
    let(:uid) { { type: "User", id: 1 } }

    it { is_expected.to have_attributes(uid: CedarPolicy::EntityUid.new("User", 1)) }
  end

  describe "with hash-convertible euid" do
    let(:uid) { instance_double(Hash, to_hash: { type: "User", id: 1 }) }

    it { is_expected.to have_attributes(uid: CedarPolicy::EntityUid.new("User", 1)) }
  end

  describe "with parents" do
    subject(:entity) { CedarPolicy::Entity.new(uid, parents: parents) }

    let(:role) { CedarPolicy::EntityUid.new("Role", "admin") }
    let(:parents) { [role, { type: "Role", id: "editor" }, instance_double(Hash, to_hash: { type: "Group", id: 1 })] }

    it "converts each parent into an EntityUid" do
      expect(entity.parents).to contain_exactly(
        role, CedarPolicy::EntityUid.new("Role", "editor"), CedarPolicy::EntityUid.new("Group", 1)
      )
    end

    context "when a parent is not convertible" do
      let(:parents) { ["Role::admin"] }

      it { expect { entity }.to raise_error(ArgumentError, /into EntityUid/) }
    end
  end

  describe "with tags" do
    subject(:entity) { CedarPolicy::Entity.new(uid, tags: { level: 1 }) }

    it { is_expected.to have_attributes(tags: { level: 1 }) }
  end

  describe "#eql?" do
    let(:other) { CedarPolicy::Entity.new(uid) }

    it { is_expected.to be_eql(other) }

    context "when the other has different attributes" do
      let(:other) { CedarPolicy::Entity.new(uid, attrs: { role: "admin" }) }

      it { is_expected.not_to be_eql(other) }
    end

    context "when the other has different parents" do
      let(:other) { CedarPolicy::Entity.new(uid, parents: [CedarPolicy::EntityUid.new("Group", "admin")]) }

      it { is_expected.not_to be_eql(other) }
    end

    context "when the other has different tags" do
      let(:other) { CedarPolicy::Entity.new(uid, tags: { level: 1 }) }

      it { is_expected.not_to be_eql(other) }
    end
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

    let(:entity) { CedarPolicy::Entity.new(uid, attrs: { since: Time.utc(2026, 1, 2) }) }

    it { is_expected.to eq(JSON.parse(entity.to_json)) }
    it { is_expected.to include("uid" => { "__entity" => { "type" => "User", "id" => "1" } }) }

    it "writes its values as Cedar reads them" do
      expect(entity.as_json["attrs"]).to eq(
        "since" => { "__extn" => { "fn" => "datetime", "arg" => "2026-01-02T00:00:00.000Z" } }
      )
    end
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
