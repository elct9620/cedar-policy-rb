# frozen_string_literal: true

RSpec.describe CedarPolicy::Request do
  let(:principal) { CedarPolicy::EntityUid.new("User", "1") }
  let(:action) { CedarPolicy::EntityUid.new("Action", "view") }
  let(:resource) { CedarPolicy::EntityUid.new("Image", "1") }

  subject(:request) { CedarPolicy::Request.new(principal, action, resource, {}) }

  describe "#principal" do
    subject { request.principal }

    it { is_expected.to eq(CedarPolicy::EntityUid.new("User", "1")) }

    describe "with an id that Cedar escapes" do
      let(:principal) { CedarPolicy::EntityUid.new("User", "a\"b\\c") }

      it { is_expected.to eq(principal) }
    end

    describe "with empty principal" do
      let(:principal) { nil }

      it {
        expect do
          request
        end.to raise_error(ArgumentError).with_message("no implicit conversion of NilClass into EntityUid")
      }
    end
  end

  describe "#action" do
    subject { request.action }

    it { is_expected.to eq(CedarPolicy::EntityUid.new("Action", "view")) }

    describe "with empty action" do
      let(:action) { nil }

      it {
        expect do
          request
        end.to raise_error(ArgumentError).with_message("no implicit conversion of NilClass into EntityUid")
      }
    end
  end

  describe "#resource" do
    subject { request.resource }

    it { is_expected.to eq(CedarPolicy::EntityUid.new("Image", 1)) }

    describe "with empty resource" do
      let(:resource) { nil }

      it {
        expect do
          request
        end.to raise_error(ArgumentError).with_message("no implicit conversion of NilClass into EntityUid")
      }
    end
  end

  describe "with schema" do
    subject(:request) { CedarPolicy::Request.new(principal, action, resource, context, schema: schema) }

    let(:schema) do
      CedarPolicy::Schema.new(<<~SCHEMA)
        entity User;
        entity Image;
        entity Folder;
        action view appliesTo { principal: [User], resource: [Image], context: { owner: User, level: Long } };
      SCHEMA
    end
    let(:context) { { owner: { type: "User", id: "1" }, level: 1 } }

    it { is_expected.to be_a(CedarPolicy::Request) }

    context "when built inside a Fiber" do
      subject(:request) do
        args = [principal, action, resource, context]
        options = { schema: schema }
        Fiber.new { CedarPolicy::Request.new(*args, **options) }.resume
      end

      it { is_expected.to be_a(CedarPolicy::Request) }
    end

    context "when the context refers to the principal" do
      let(:policy_set) { CedarPolicy::PolicySet.new("permit(principal, action, resource) when { context.owner == principal };") }
      let(:entities) { CedarPolicy::Entities.new([], schema: schema) }

      it { expect(CedarPolicy::Authorizer.new.authorized?(request, policy_set, entities)).to be_truthy }
    end

    context "when the resource type does not apply to the action" do
      let(:resource) { CedarPolicy::EntityUid.new("Folder", "1") }

      it { expect { request }.to raise_error(CedarPolicy::RequestValidationError, /resource type `Folder`/) }
    end

    context "when the context does not conform" do
      let(:context) { { owner: { type: "User", id: "1" }, level: "high" } }

      it { expect { request }.to raise_error(CedarPolicy::RequestValidationError, /context .* is not valid/) }
    end

    context "when the action is not in the schema" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "edit") }

      it { expect { request }.to raise_error(CedarPolicy::ContextError, /not defined in the supplied schema/) }
    end

    context "when the schema is nil" do
      let(:schema) { nil }

      it { is_expected.to be_a(CedarPolicy::Request) }
    end

    context "when the schema is not a Schema" do
      let(:schema) { 1 }

      it { expect { request }.to raise_error(TypeError, /into CedarPolicy::Schema/) }
    end
  end
end
