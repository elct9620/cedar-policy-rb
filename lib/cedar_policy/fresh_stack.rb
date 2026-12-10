# frozen_string_literal: true

# The Ruby binding for Cedar, the policy language of AWS.
module CedarPolicy
  class << self
    # Runs the block with every call into Cedar on a fresh stack of its own, as fibers and
    # threads started within it do. Inside a Fiber, Cedar cannot tell how much of the Fiber's
    # stack is left, so a deeply nested policy or entity can overflow it and crash the process;
    # a fresh stack keeps Cedar's own recursion limit in force, at the cost of allocating it.
    def with_fresh_stack
      fresh = Fiber[:cedar_policy_fresh_stack]
      Fiber[:cedar_policy_fresh_stack] = true
      yield
    ensure
      Fiber[:cedar_policy_fresh_stack] = fresh
    end

    private

    def fresh_stack? = Fiber[:cedar_policy_fresh_stack] == true
  end
end
