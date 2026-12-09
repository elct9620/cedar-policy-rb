# frozen_string_literal: true

# Compares the read-only paths into Cedar across builds of the extension.
# Run `rake bench BENCH_LABEL=<name>` once per build; each run is compared with the earlier ones
# held in tmp/benchmark until that directory is removed.

require "benchmark/ips"
require "fileutils"
require "cedar_policy"

LABEL = ENV.fetch("BENCH_LABEL") { `git rev-parse --short HEAD`.strip }
HELD_DIR = File.expand_path("../tmp/benchmark", __dir__)
POLICY_COUNTS = [1, 50, 500].freeze

FileUtils.mkdir_p(HELD_DIR)

request = CedarPolicy::Request.new(
  CedarPolicy::EntityUid.new("User", "1"),
  CedarPolicy::EntityUid.new("Action", "view"),
  CedarPolicy::EntityUid.new("Photo", "1"),
  CedarPolicy::Context.new
)
entities = CedarPolicy::Entities.new
authorizer = CedarPolicy::Authorizer.new
validator = CedarPolicy::Validator.new(CedarPolicy::Schema.new(<<~SCHEMA))
  entity User;
  entity Photo;
  action view appliesTo { principal: [User], resource: [Photo] };
SCHEMA

def bench(name, count, &block)
  Benchmark.ips do |x|
    x.config(warmup: 2, time: 5)
    x.save!(File.join(HELD_DIR, "#{name}-#{count}.json"))
    x.report("#{LABEL} (#{name}, #{count} policies)", &block)
    x.compare!
  end
end

POLICY_COUNTS.each do |count|
  # Every policy applies to the request, so the diagnostics reason grows with the count.
  policies = CedarPolicy::PolicySet.new('permit(principal, action == Action::"view", resource);' * count)
  response = authorizer.authorize(request, policies, entities)

  bench("authorized?", count) { authorizer.authorized?(request, policies, entities) }
  bench("authorize", count) { authorizer.authorize(request, policies, entities) }
  bench("authorize + diagnostics", count) do
    diagnostics = authorizer.authorize(request, policies, entities).diagnostics
    diagnostics.reason
    diagnostics.errors
  end
  bench("diagnostics", count) do
    diagnostics = response.diagnostics
    diagnostics.reason
    diagnostics.errors
  end
  bench("validate", count) { validator.validate(policies) }
end
