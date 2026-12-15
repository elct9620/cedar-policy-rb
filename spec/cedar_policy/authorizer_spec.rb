# frozen_string_literal: true

require "active_support"
require "active_support/core_ext/integer/time"
require "active_support/core_ext/numeric/time"
# spec_helper loads cedar_policy before ActiveSupport, so its support is required by hand
require "cedar_policy/active_support"

RSpec.describe CedarPolicy::Request do
  let(:principal) { CedarPolicy::EntityUid.new("User", "1") }
  let(:action) { CedarPolicy::EntityUid.new("Action", "view") }
  let(:resource) { CedarPolicy::EntityUid.new("Image", "1") }
  let(:ctx) { CedarPolicy::Context.new }

  let(:request) { CedarPolicy::Request.new(principal, action, resource, ctx) }
  let(:entities) { [] }

  let(:policy_set) { CedarPolicy::PolicySet.new(policy) }
  let(:policy) do
    <<~POLICY
      permit(
        principal,
        action,
        resource
      );
    POLICY
  end

  let(:authorizer) { CedarPolicy::Authorizer.new }

  subject { authorizer.authorized?(request, policy_set, entities) }

  it { is_expected.to be_truthy }

  describe "with empty entities" do
    let(:entities) { CedarPolicy::Entities.new }

    it { is_expected.to be_truthy }
  end

  describe "with nested namespace principal" do
    let(:principal) { CedarPolicy::EntityUid.new("Admin::User", "1") }

    it { is_expected.to be_truthy }
  end

  describe "with invalid namespace principal" do
    let(:principal) { CedarPolicy::EntityUid.new("Admin/User", "1") }

    it { expect { subject }.to raise_error(CedarPolicy::ParseError).with_message(/unexpected token/) }
  end

  describe "with invalid principal" do
    let(:principal) { 1 }

    it { expect { subject }.to raise_error(ArgumentError).with_message(/no implicit conversion/) }
  end

  describe "with an input whose respond_to? raises" do
    let(:failure) { Class.new(StandardError) }
    let(:input) do
      error = failure
      Class.new { define_method(:respond_to?) { |*| raise error } }.new
    end

    context "when it is the principal" do
      let(:principal) { input }

      it { expect { subject }.to raise_error(failure) }
    end

    context "when it is the context" do
      let(:ctx) { input }

      it { expect { subject }.to raise_error(failure) }
    end

    context "when it is the entities" do
      let(:entities) { input }

      it { expect { subject }.to raise_error(failure) }
    end
  end

  describe "with uid only entity" do
    let(:policy) do
      <<~POLICY
        permit(
          principal == User::"1",
          action == Action::"view",
          resource == Image::"1"
        );
      POLICY
    end
    let(:entities) do
      CedarPolicy::Entities.new([
                                  CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("Image", "1"))
                                ])
    end

    it { is_expected.to be_truthy }
  end

  describe "with role attribute" do
    let(:policy) do
      <<~POLICY
        permit(
          principal == User::"1",
          action == Action::"view",
          resource
        ) when { principal.role == "admin" };
      POLICY
    end
    let(:entities) do
      CedarPolicy::Entities.new(
        [
          CedarPolicy::Entity.new(
            CedarPolicy::EntityUid.new("User", "1"),
            attrs: { role: "admin" }
          )
        ]
      )
    end

    it { is_expected.to be_truthy }

    context "when called inside a Fiber" do
      subject do
        cedar = authorizer
        args = [request, policy_set, entities]
        Fiber.new { cedar.authorized?(*args) }.resume
      end

      it { is_expected.to be_truthy }
    end

    context "when a deeply nested policy is evaluated in a Fiber of another Thread" do
      # On glibc this Fiber's stack lies above its thread's, where Cedar cannot measure it;
      # records nested 90 deep overflowed it without a fresh stack.
      let(:policy_set) do
        record = (1..90).reduce('"admin"') { |inner, _| "{ a: #{inner} }" }
        CedarPolicy::PolicySet.new("permit (principal, action, resource) when { #{record} == #{record} };")
      end

      it "authorizes on a fresh stack" do
        cedar = authorizer
        args = [request, policy_set, entities]
        decision = CedarPolicy.with_fresh_stack { Thread.new { Fiber.new { cedar.authorized?(*args) }.resume }.value }
        expect(decision).to be_truthy
      end
    end
  end

  describe "with role parents" do
    let(:policy) do
      <<~POLICY
        permit(
          principal == User::"1",
          action == Action::"view",
          resource
        ) when { principal in Role::"admin" };
      POLICY
    end
    let(:entities) do
      CedarPolicy::Entities.new(
        [
          CedarPolicy::Entity.new(
            CedarPolicy::EntityUid.new("User", "1"),
            parents: [CedarPolicy::EntityUid.new("Role", "admin")]
          ),
          CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("Role", "admin"))
        ]
      )
    end

    it { is_expected.to be_truthy }

    context "when the principal is given again without the role" do
      let(:entities) do
        CedarPolicy::Entities.new(
          [
            CedarPolicy::Entity.new(principal, parents: [CedarPolicy::EntityUid.new("Role", "admin")]),
            CedarPolicy::Entity.new(principal)
          ]
        )
      end

      it { expect { subject }.to raise_error(CedarPolicy::EntitiesError, /duplicate entity entry/) }
    end
  end

  describe "with resource tags" do
    let(:policy) do
      <<~POLICY
        permit(
          principal == User::"1",
          action == Action::"view",
          resource
        ) when { resource.hasTag("visibility") && resource.getTag("visibility") == "public" };
      POLICY
    end
    let(:entities) do
      CedarPolicy::Entities.new(
        [
          CedarPolicy::Entity.new(
            CedarPolicy::EntityUid.new("Image", "1"),
            tags: { visibility: "public" }
          )
        ]
      )
    end

    it { is_expected.to be_truthy }
  end

  describe "with context" do
    let(:policy) do
      <<~POLICY
        permit(
          principal,
          action,
          resource
        ) when { context.mfa_enabled == true };
      POLICY
    end
    let(:ctx) { CedarPolicy::Context.new({ mfa_enabled: true }) }

    it { is_expected.to be_truthy }

    context "when called inside a Fiber" do
      subject do
        cedar = authorizer
        args = [request, policy_set, entities]
        Fiber.new { cedar.authorize(*args) }.resume
      end

      it { is_expected.to have_attributes(decision: :allow) }
      it { is_expected.to have_attributes(diagnostics: have_attributes(errors: be_none)) }
    end

    context "when called by Enumerator#next" do
      subject do
        cedar = authorizer
        args = [request, policy_set, entities]
        Enumerator.new { |yielder| yielder << cedar.authorized?(*args) }.next
      end

      it { is_expected.to be_truthy }
    end
  end

  describe "with a context Cedar cannot read" do
    let(:ctx) { CedarPolicy::Context.new({ ip: { __extn: { fn: "ip", arg: "nope" } } }) }

    it { expect { subject }.to raise_error(CedarPolicy::ContextError, /invalid IP address/) }
  end

  describe "with entity references as values" do
    let(:policy) do
      <<~POLICY
        permit(principal, action, resource) when { resource.owner == principal };
        permit(principal, action, resource) when { resource.editors.contains(principal) };
        permit(principal, action, resource) when { resource.getTag("owner") == principal };
        permit(principal, action, resource) when { context.owner == principal };
      POLICY
    end
    let(:image) { CedarPolicy::Entity.new(resource, attrs: attrs, tags: tags) }
    let(:entities) { CedarPolicy::Entities.new([image]) }
    let(:attrs) { { owner: action, editors: [] } }
    let(:tags) { { owner: action } }

    it { is_expected.to be_falsy }

    context "when an attribute refers to the principal" do
      let(:attrs) { { owner: principal, editors: [] } }

      it { is_expected.to be_truthy }
    end

    context "when a set attribute contains the principal" do
      let(:attrs) { { owner: action, editors: [principal] } }

      it { is_expected.to be_truthy }
    end

    context "when a tag refers to the principal" do
      let(:tags) { { owner: principal } }

      it { is_expected.to be_truthy }
    end

    context "when the context refers to the principal" do
      let(:ctx) { CedarPolicy::Context.new({ owner: principal }) }

      it { is_expected.to be_truthy }
    end
  end

  describe "with a value that has no JSON form" do
    let(:entities) { CedarPolicy::Entities.new([CedarPolicy::Entity.new(resource, attrs: { value: value })]) }

    context "when it is a Set" do
      let(:value) { Set[1] }

      it { expect { subject }.to raise_error(JSON::GeneratorError, /Set not allowed/) }
    end

    context "when it is only hash-convertible" do
      let(:value) { instance_double(Hash, to_hash: { level: 1 }) }

      it { expect { subject }.to raise_error(JSON::GeneratorError) }
    end
  end

  describe "with a Ruby value of a Cedar extension type" do
    let(:policy) { "permit(principal, action, resource) when { context.value == #{literal} };" }
    let(:ctx) { CedarPolicy::Context.new({ value: value }) }

    let(:literal) { 'datetime("2026-01-02T03:04:05.123Z")' }
    let(:at) { Time.utc(2026, 1, 2, 3, 4, Rational(5_123_456, 1_000_000)) }

    context "when it is a Time, to the millisecond" do
      let(:value) { at }

      it { is_expected.to be_truthy }
    end

    context "when it is a Time in another zone" do
      let(:value) { at.getlocal("+08:00") }

      it { is_expected.to be_truthy }
    end

    context "when it answers is_a?(Time), as Rails' TimeWithZone does" do
      # A stand-in for ActiveSupport::TimeWithZone, which wraps a Time, answers is_a?(Time)
      # and writes itself as a string by #as_json.
      let(:zoned_time) do
        Class.new(SimpleDelegator) do
          def is_a?(klass) = klass == Time || super
          def as_json(*) = __getobj__.iso8601
        end
      end
      let(:value) { zoned_time.new(at) }

      it { is_expected.to be_truthy }
    end

    context "when it is a DateTime" do
      let(:value) { DateTime.new(2026, 1, 2, 11, 4, Rational(5_123, 1_000), "+08:00") }

      it { is_expected.to be_truthy }
    end

    context "when it is a Date" do
      let(:value) { Date.new(2026, 1, 2) }
      let(:literal) { 'datetime("2026-01-02")' }

      it { is_expected.to be_truthy }
    end

    context "when it is an IPAddr" do
      let(:value) { IPAddr.new("10.1.2.0/24") }
      let(:literal) { 'ip("10.1.2.0/24")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a BigDecimal" do
      let(:value) { BigDecimal("1") }
      let(:literal) { 'decimal("1.0")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a BigDecimal finer than Cedar's four digits" do
      let(:value) { BigDecimal("1.00001") }
      let(:literal) { 'decimal("1.0")' }

      it { expect { subject }.to raise_error(CedarPolicy::ContextError, /too many digits/) }
    end

    context "when it is a Duration" do
      let(:value) { CedarPolicy::Duration.new("90m") }
      let(:literal) { 'duration("1h30m")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a Rails duration" do
      let(:value) { 1.5.days }
      let(:literal) { 'duration("36h")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a Rails duration of weeks and hours" do
      let(:value) { 1.week + 2.hours }
      let(:literal) { 'duration("7d2h")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a negative Rails duration" do
      let(:value) { -1.day }
      let(:literal) { 'duration("-1d")' }

      it { is_expected.to be_truthy }
    end

    context "when it is a Rails duration in months, whose length varies" do
      let(:value) { 1.month }
      let(:literal) { 'duration("30d")' }

      it { expect { subject }.to raise_error(ArgumentError, /months/) }
    end

    context "when it is an entity attribute" do
      let(:policy) { "permit(principal, action, resource) when { resource.at == #{literal} };" }
      let(:ctx) { CedarPolicy::Context.new }
      let(:entities) { CedarPolicy::Entities.new([CedarPolicy::Entity.new(resource, attrs: { at: at })]) }

      it { is_expected.to be_truthy }
    end
  end

  describe "with schema" do
    let(:schema) do
      CedarPolicy::Schema.new(<<~SCHEMA)
        entity User { isAdmin?: Bool };
        entity Image { owner: User };
        action AdminActions;
        action view, edit, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
      SCHEMA
    end
    let(:policy) do
      <<~POLICY
        permit(principal, action in Action::"AdminActions", resource) when { principal has isAdmin && principal.isAdmin };
        permit(principal, action == Action::"edit", resource) when { resource.owner == principal };
      POLICY
    end
    let(:owner) { { type: "User", id: "2" } }
    let(:data) { [{ uid: principal, attrs: { isAdmin: true } }, { uid: resource, attrs: { owner: owner } }] }
    let(:entities) { CedarPolicy::Entities.new(data, schema: schema) }

    context "when the action is in an action group" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "delete") }

      it { is_expected.to be_truthy }

      context "without schema" do
        let(:entities) { CedarPolicy::Entities.new(data) }

        it { is_expected.to be_falsy }
      end
    end

    context "when an attribute refers to the principal" do
      let(:action) { CedarPolicy::EntityUid.new("Action", "edit") }
      let(:data) { [{ uid: principal, attrs: {} }, { uid: resource, attrs: { owner: owner } }] }
      let(:owner) { { type: "User", id: "1" } }

      it { is_expected.to be_truthy }

      context "without schema" do
        let(:entities) { CedarPolicy::Entities.new(data) }

        it { is_expected.to be_falsy }
      end
    end

    context "when the entities do not conform" do
      let(:owner) { "User::1" }

      it { expect { subject }.to raise_error(CedarPolicy::EntitiesError, /in attribute `owner` on `Image::"1"`/) }
    end

    context "when an entity does not have an attribute the schema requires" do
      let(:data) { [{ uid: principal, attrs: {} }, { uid: resource, attrs: {} }] }

      it { expect { subject }.to raise_error(CedarPolicy::EntitiesError, /`Image::"1"` to have attribute `owner`/) }
    end

    context "when the schema is not a Schema" do
      let(:schema) { 1 }

      it { expect { subject }.to raise_error(TypeError, /into CedarPolicy::Schema/) }
    end
  end

  describe "with policy defined" do
    let(:policy) do
      <<~POLICY
        permit(
          principal == AdminUser::"1",
          action == Action::"view",
          resource
        );
      POLICY
    end

    it { is_expected.to be_falsey }
  end

  describe "#authorize" do
    subject { authorizer.authorize(request, policy_set, entities) }

    it { is_expected.to have_attributes(decision: :allow) }
    it { is_expected.to be_allow }
    it { is_expected.not_to be_deny }
    it { is_expected.to have_attributes(diagnostics: be_a(CedarPolicy::Diagnostics)) }
    it { is_expected.to have_attributes(diagnostics: have_attributes(reason: ["policy0"])) }
    it { is_expected.to have_attributes(diagnostics: have_attributes(errors: be_none)) }

    describe "when the policy denies the request" do
      let(:policy) do
        <<~POLICY
          permit(
            principal == AdminUser::"1",
            action == Action::"view",
            resource
          );
        POLICY
      end

      it { is_expected.to have_attributes(decision: :deny) }
      it { is_expected.not_to be_allow }
      it { is_expected.to be_deny }
      it {
        is_expected.to have_attributes(diagnostics: have_attributes(errors: be_none))
      }
    end

    describe "when the policy fails to evaluate" do
      let(:policy) do
        <<~POLICY
          permit(
            principal,
            action,
            resource
          ) when { principal.role == "admin" };
        POLICY
      end
      let(:entities) do
        CedarPolicy::Entities.new(
          [
            CedarPolicy::Entity.new(CedarPolicy::EntityUid.new("User", "1"))
          ]
        )
      end

      it { is_expected.to have_attributes(decision: :deny) }
      it {
        is_expected.to have_attributes(
          diagnostics: have_attributes(
            errors: contain_exactly(
              be_a(CedarPolicy::AuthorizationError).and(
                have_attributes(
                  policy_id: "policy0",
                  message: 'error while evaluating policy `policy0`: `User::"1"` does not have the attribute `role`'
                )
              )
            )
          )
        )
      }
    end

    describe "when the policy has annotations" do
      let(:policy) do
        <<~POLICY
          permit(
            principal == ?principal,
            action,
            resource
          );

          @id("AllowAll")
          permit(
            principal,
            action,
            resource
          );
        POLICY
      end

      it { is_expected.to have_attributes(diagnostics: have_attributes(reason: ["policy1"])) }
      it { expect(policy_set["policy1"]).to have_attributes(annotations: { "id" => "AllowAll" }) }
    end

    describe "when the policy set is built from several documents" do
      let(:documents) do
        {
          "reader" => "permit(principal, action == Action::\"view\", resource);",
          "guard" => <<~POLICY
            permit(principal, action == Action::"edit", resource);
            forbid(principal, action == Action::"view", resource) when { context.blocked };
          POLICY
        }
      end
      let(:ctx) { CedarPolicy::Context.new({ blocked: true }) }
      let(:policy_set) do
        documents.each_with_object(CedarPolicy::PolicySet.new) do |(name, source), set|
          CedarPolicy::PolicySet.new(source).each_with_index do |policy, index|
            set.add(policy.with_id("#{name}##{index}"))
          end
        end
      end

      it { is_expected.to have_attributes(decision: :deny) }
      it { is_expected.to have_attributes(diagnostics: have_attributes(reason: ["guard#1"])) }
    end
  end
end
