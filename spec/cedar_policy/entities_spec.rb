# frozen_string_literal: true

RSpec.describe CedarPolicy::Entities do
  subject(:entities) { CedarPolicy::Entities.new }

  it { is_expected.to be_none }
  it { is_expected.to have_attributes(schema: nil) }

  describe "with schema" do
    let(:schema) { CedarPolicy::Schema.new("entity User;") }

    subject(:entities) { CedarPolicy::Entities.new([], schema: schema) }

    # A schema compares by identity, as upstream gives it no equality.
    it { expect(entities.schema).to be(schema) }
    it { expect(entities.as_json).to eq([]) }
  end

  describe "have one entity" do
    let(:uid) { CedarPolicy::EntityUid.new("User", 1) }
    let(:entity) { CedarPolicy::Entity.new(uid) }

    subject(:entities) { CedarPolicy::Entities.new([entity]) }

    it { is_expected.to be_one }
  end

  describe "have duplicate entities" do
    let(:uid) { CedarPolicy::EntityUid.new("User", 1) }
    let(:entity) { CedarPolicy::Entity.new(uid) }
    let(:other_entity) { CedarPolicy::Entity.new(uid) }

    subject(:entities) { CedarPolicy::Entities.new([entity, other_entity]) }

    it { is_expected.to be_one }

    context "when they have different attributes" do
      let(:other_entity) { CedarPolicy::Entity.new(uid, attrs: { role: "admin" }) }

      it { is_expected.to contain_exactly(entity, other_entity) }
    end
  end

  describe "with hash entity" do
    let(:entity) { { uid: { type: "User", id: 1 }, attrs: {}, parents: [] } }

    subject(:entities) { CedarPolicy::Entities.new([entity]) }

    it { is_expected.to be_one }

    describe "when euid only" do
      let(:entity) { { uid: { type: "User", id: 1 } } }

      it { is_expected.to be_one }
      it { expect(entities.first).to have_attributes(attrs: {}, parents: [], tags: {}) }
    end

    describe "with tags" do
      let(:entity) { { uid: { type: "User", id: 1 }, tags: { level: 1 } } }

      it { expect(entities.first).to have_attributes(tags: { level: 1 }) }
    end
  end

  describe "with hash-convertible entity" do
    let(:entity) { instance_double(Hash, to_hash: { uid: { type: "User", id: 1 } }) }

    subject(:entities) { CedarPolicy::Entities.new([entity]) }

    it { is_expected.to be_one }
  end

  describe "with an entity that is not hash-convertible" do
    subject(:entities) { CedarPolicy::Entities.new(["User::1"]) }

    it { expect { entities }.to raise_error(TypeError, /into Hash/) }
  end

  describe "#each" do
    subject(:entities) { CedarPolicy::Entities.new([CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("User", 1))]) }

    it { expect(entities.each { nil }).to be(entities) }
  end

  describe "#to_ary" do
    let(:entity) { CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("User", 1)) }

    subject { CedarPolicy::Entities.new([entity]).to_ary }

    it { is_expected.to eq([entity]) }
  end

  describe "#to_json" do
    let(:entity) { CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("User", 1)) }

    subject { JSON.parse(CedarPolicy::Entities.new([entity]).to_json) }

    it { is_expected.to eq([JSON.parse(entity.to_json)]) }
  end
end
