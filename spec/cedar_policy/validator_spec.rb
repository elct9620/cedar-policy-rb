# frozen_string_literal: true

RSpec.describe CedarPolicy::Validator do
  subject(:result) { validator.validate(CedarPolicy::PolicySet.new(policy)) }

  let(:validator) { CedarPolicy::Validator.new(schema) }
  let(:schema) do
    CedarPolicy::Schema.new(<<~SCHEMA)
      entity User;
      entity Photo;
      action view appliesTo { principal: [User], resource: [Photo] };
    SCHEMA
  end
  let(:policy) { 'permit(principal, action == Action::"view", resource);' }

  it { is_expected.to be_passed }
  it { is_expected.to have_attributes(errors: [], warnings: []) }

  context "when a policy refers to an undeclared entity type" do
    let(:policy) { 'permit(principal == Admin::"alice", action == Action::"view", resource);' }

    it { is_expected.not_to be_passed }

    it "returns the error with its policy" do
      expect(result.errors).to contain_exactly(
        an_instance_of(CedarPolicy::ValidationError)
          .and(have_attributes(policy_id: "policy0", message: /unrecognized entity type `Admin`/))
      )
    end
  end

  context "when a policy can never apply" do
    let(:policy) { 'permit(principal, action == Action::"view", resource) when { false };' }

    it { is_expected.to be_passed }

    it "returns the warning with its policy" do
      expect(result.warnings).to contain_exactly(
        an_instance_of(CedarPolicy::ValidationWarning)
          .and(have_attributes(policy_id: "policy0", message: /policy is impossible/))
      )
    end
  end

  context "when a policy mixes entity types in a set" do
    let(:policy) do
      'permit(principal, action == Action::"view", resource) when { [principal, resource].contains(principal) };'
    end

    it { is_expected.not_to be_passed }

    context "with the permissive mode" do
      subject(:result) { validator.validate(CedarPolicy::PolicySet.new(policy), mode: :permissive) }

      it { is_expected.to be_passed }
    end
  end

  context "with an unknown mode" do
    subject(:result) { validator.validate(CedarPolicy::PolicySet.new(policy), mode: :partial) }

    it { expect { result }.to raise_error(ArgumentError, /unknown validation mode: :partial/) }
  end

  context "when the schema is not a Schema" do
    let(:schema) { 1 }

    it { expect { result }.to raise_error(TypeError, /into CedarPolicy::Schema/) }
  end

  context "when the policy set is not a PolicySet" do
    subject(:result) { validator.validate(policy) }

    it { expect { result }.to raise_error(TypeError, /into CedarPolicy::PolicySet/) }
  end
end
