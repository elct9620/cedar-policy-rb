# frozen_string_literal: true

# Policies of a known Cedar expression depth, and the promises every parser keeps about
# `depth_limit:`. A spec includes the examples with `parse`, a lambda taking the depth and the
# keywords, and `deep_source`, the text or JSON of a policy at a depth.
module DepthLimit
  module_function

  # `principal.a.a == 1` nests one level per attribute, above the four of the policy itself.
  def attribute_chain(depth, scope: "principal, action, resource")
    "permit (#{scope}) when { principal#{".a" * (depth - 4)} == 1 };"
  end

  # `true && (true && (...))` nests two levels per conjunction, and is the deepest Cedar's parser
  # recurses per level: inside a Fiber it overflowed at a depth near 120.
  def conjunction(depth, scope: "principal, action, resource")
    levels = (depth - 3) / 2
    "permit (#{scope}) when { #{"true && (" * levels}true#{")" * levels} };"
  end

  def attribute_chain_json(depth, principal: { op: "All" })
    attribute = (depth - 4).times.reduce({ Var: "principal" }) { |left, _| { ".": { left: left, attr: "a" } } }
    JSON.generate(
      effect: "permit", principal: principal, action: { op: "All" }, resource: { op: "All" },
      conditions: [{ kind: "when", body: { "==": { left: attribute, right: { Value: 1 } } } }]
    )
  end
end

RSpec.shared_examples "a parser with a depth limit" do
  it { expect { parse.call(10, depth_limit: 10) }.not_to raise_error }
  it { expect { parse.call(11, depth_limit: 10) }.to raise_error(CedarPolicy::ParseError) }

  it "warns at the caller when depth_limit is above SAFE_DEPTH_LIMIT" do
    expect { parse.call(10, depth_limit: CedarPolicy::SAFE_DEPTH_LIMIT + 1) }
      .to output(/_spec\.rb:\d+: warning: depth_limit #{CedarPolicy::SAFE_DEPTH_LIMIT + 1} is above/).to_stderr
  end

  it { expect { parse.call(10, depth_limit: CedarPolicy::SAFE_DEPTH_LIMIT) }.not_to output.to_stderr }

  [0, -1, 1.5, "10", true].each do |limit|
    it "raises ArgumentError for depth_limit #{limit.inspect}" do
      expect { parse.call(10, depth_limit: limit) }.to raise_error(ArgumentError, /positive Integer/)
    end
  end
end

RSpec.shared_examples "a parser with the default depth limit" do
  it { expect { parse.call(CedarPolicy::DEFAULT_DEPTH_LIMIT) }.not_to raise_error }
  it { expect { parse.call(CedarPolicy::DEFAULT_DEPTH_LIMIT + 1) }.to raise_error(CedarPolicy::ParseError) }

  it "takes nil as the default" do
    expect { parse.call(CedarPolicy::DEFAULT_DEPTH_LIMIT + 1, depth_limit: nil) }
      .to raise_error(CedarPolicy::ParseError)
  end

  it "writes a policy as deep as the default back as JSON" do
    expect { parse.call(CedarPolicy::DEFAULT_DEPTH_LIMIT).as_json }.not_to raise_error
  end

  it "parses a policy as deep as the default inside a Fiber" do
    expect { Fiber.new { parse_deepest.call }.resume }.not_to raise_error
  end
end
