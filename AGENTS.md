# AGENTS.md

## Intent

This gem is the Ruby binding for AWS Cedar policy.
It gives Ruby applications the capability of policy as code.

## How We Work

| Topic | Rule |
|---|---|
| Behavior | Follow upstream Cedar semantics; check the `cedar-policy` crate source in `~/.cargo/registry` |
| Binding | Opaque objects use `#[magnus::wrap]` as `RXxx`; a class with no Rust behavior is defined in `lib/`, and Rust only looks it up; a value object that needs Cedar to read its input stays in `lib/` and gets a private method from Rust; value objects use `XxxWrapper` into such a class; Ruby values reach Rust as JSON by `#as_json` through `JSONSerializable` |
| Value objects | `Data.define` only for static data Rust hands back, with no input to coerce; otherwise a plain class, since building Ruby objects dominates binding cost; when unsure, measure with `rake bench` |
| Errors | Raised errors inherit `CedarPolicy::Error`, named for the object not built or not changed, with upstream `to_string` followed by its causes (`error::message`); returned diagnostics are plain objects beside their result; Ruby errors only for inputs that cannot convert |
| Testing | Run `rake compile` after a Rust change; specs load the compiled extension |
| Commits | Commit on `main`, no pull requests; push only with user approval |

Run `bin/setup` once after clone; it points git hooks to `.githooks/`.

| When this changes | Also update |
|---|---|
| The public Ruby API | Usage in `README.md`; its signature in `sig/`, one file per class, named as in `lib/` |
| A roadmap item is done | Roadmap checkbox in `README.md` |
| The Rust toolchain | `rust-toolchain.toml` only; the workflows read it |
| The `cedar-policy` crate version | The integration-tests submodule to the matching `release/4.x` tag; then `rake integration:failure_list` |
| A binding capability lands | `rake integration:failure_list`; it drops the requests that now pass |
| The gem version | Nothing by hand; release-please sets it from commit messages |

## Index

| Path | What you learn here |
|---|---|
| `ext/cedar_policy/src/lib.rs` | Where each opaque Ruby class is registered |
| `lib/cedar_policy/error.rb` | The exceptions Cedar errors map to |
| `lib/cedar_policy.rb` | Load order of Ruby classes and the native extension |
| `lib/cedar_policy/json_serializable.rb` | How Ruby values become the Cedar JSON passed to Rust |
| `lib/cedar_policy/entity_uid.rb` | The Ruby-side shape of a value object |
| `spec/cedar_policy/authorizer_spec.rb` | End-to-end authorization behavior |
| `spec/fixtures/cedar_integration_failure_list.yml` | Which upstream Cedar behaviors the binding cannot pass yet, and why |
| `rakelib/native.rake` | How cross-platform native gems are built |
| `.github/workflows/` | The CI gate and the release pipeline |
| `.claude/hooks/` | Checks that run on each edit and at each turn end |
