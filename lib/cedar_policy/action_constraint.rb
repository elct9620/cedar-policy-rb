# frozen_string_literal: true

module CedarPolicy
  # The action scope of a policy or template, which holds no slot. `operator` is one of `:any`,
  # `:eq` and `:in`; `entities` lists the actions, empty for `:any`, one for `:eq`, and those
  # of `in` for `:in`, where `in Action::"a"` reads as `in [Action::"a"]`.
  ActionConstraint = Data.define(:operator, :entities)
end
