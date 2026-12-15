Cedar Policy
===

Ruby bindings for Cedar policy evaluation engine.

## Installation

Install the gem and add to the application's Gemfile by executing:

    $ bundle add cedar_policy

If bundler is not being used to manage dependencies, install the gem by executing:

    $ gem install cedar_policy

## Usage

> [!WARNING]
> This gem is still under development and the API may change in the future.

### PolicySet

Define a policy by Cedar Language:

```ruby
policy = <<~POLICY
          @id("AdminCanView")
          permit(
            principal == AdminUser::"1",
            action == Action::"view",
            resource
          );
        POLICY
policy_set = CedarPolicy::PolicySet.new(policy)
```

Or parse the policies from the [JSON policy format](https://docs.cedarpolicy.com/policies/json-format.html):

```ruby
policy_set = CedarPolicy::PolicySet.from_json(File.read("policies.json"))
```

`PolicySet`, `Policy`, and `Template` write the same format back by `#as_json` and `#to_json`, as the `json` library and Rails expect. A policy set keeps its IDs, templates, and links, so `.from_json` restores it.

```ruby
CedarPolicy::PolicySet.from_json(policy_set.to_json)
```

Both raise `CedarPolicy::ParseError` when the policies are invalid.

Parsing also raises `CedarPolicy::ParseError` for an expression nested deeper than `depth_limit:`, so an untrusted policy cannot exhaust the stack while it is parsed. Without it, or with `nil`, the limit is `CedarPolicy::DEFAULT_DEPTH_LIMIT`; it cannot be turned off. `Policy`, `Template`, and their `.from_json` take the same keyword.

```ruby
CedarPolicy::PolicySet.new(policy, depth_limit: 200)
```

> A limit above `CedarPolicy::SAFE_DEPTH_LIMIT` is allowed with a warning: a policy that deep can overflow the stack Cedar runs on and crash the process.

A `PolicySet` is `Enumerable` over its policies, static and linked to a template, in the order of the source. `Policy#id` is the ID Cedar uses in `Diagnostics#reason`; parsed policies get `policy0`, `policy1`, and so on, while an `@id` annotation stays in `Policy#annotations`.

```ruby
policy_set.map(&:id)                                 # => ["policy0"]
policy_set.map { |policy| policy.annotations["id"] } # => ["AdminCanView"]
```

The block may add or remove policies while it walks: it visits the policies present when it starts, skipping any removed meanwhile.

Add or remove a policy in place. Both raise `CedarPolicy::PolicySetError` when Cedar refuses the change, such as an ID already in the set or one not in it, and `FrozenError` once the set is frozen.

```ruby
policy_set.add(policy)        # => policy_set
policy_set.remove("policy0")  # => the removed CedarPolicy::Policy
```

A template in the source stays out of the policies; read them with `#templates`, in the order of the source or of adding, or one by its ID with `#template`, and add or remove one in place with `#add_template` and `#remove_template`, which raise like `#add` and `#remove`; a template still linked cannot be removed.

```ruby
policy_set.templates                  # => [#<CedarPolicy::Template>]
policy_set.template("policy1")        # => CedarPolicy::Template, or nil
policy_set.add_template(template)     # => policy_set
policy_set.remove_template("policy1") # => the removed CedarPolicy::Template
```

Link a template to fill its `?principal` and `?resource` slots, each an `EntityUid` or a `{ type:, id: }` hash, where `nil` counts as not given; the linked policy joins the policies under the new ID. Remove it with `#unlink`, since `#remove` takes only a static policy. Both raise `CedarPolicy::PolicySetError` when Cedar refuses, such as a slot left unfilled or an ID already in the set.

```ruby
policy_set.link("policy1", "policy1@alice", principal: CedarPolicy::EntityUid.new("User", "alice")) # => policy_set
policy_set.unlink("policy1@alice") # => the unlinked CedarPolicy::Policy
```

To combine several documents in one set, give each policy an ID that names its document, so `Diagnostics#reason` points back to it:

```ruby
combined = CedarPolicy::PolicySet.new
documents.each do |name, source|
  CedarPolicy::PolicySet.new(source).each_with_index do |policy, index|
    combined.add(policy.with_id("#{name}##{index}"))
  end
end
```

### Policy

Parse a single static policy from the Cedar Language or the [JSON policy format](https://docs.cedarpolicy.com/policies/json-format.html), optionally with its ID; without one, Cedar picks the ID. A source with more than one policy, or a template, raises `CedarPolicy::ParseError`.

```ruby
policy = CedarPolicy::Policy.new(<<~POLICY, id: "AdminCanView")
  permit(principal in Role::"Admin", action == Action::"view", resource);
POLICY
policy = CedarPolicy::Policy.from_json(File.read("policy.json"), id: "AdminCanView")

policy.id                       # => "AdminCanView"
policy.with_id("admin#0").id    # => "admin#0", a copy; the original keeps its ID
```

Write a policy back as Cedar text with `#to_cedar`, which answers `nil` where the text cannot stand for it, such as a policy linked to a template. `#to_s` always answers text to read, the source as written where there is one, with the slots filled for a linked policy. `Template` and `PolicySet` answer both the same way; to restore a policy set with its IDs, templates, and links, use `#to_json`.

```ruby
policy.to_cedar # => "permit(principal in Role::\"Admin\", action == Action::\"view\", resource);\n"
policy.to_s     # => the same text, as it was parsed from it
```

Read whether a policy permits or forbids, and whether it has a `when` or `unless` clause:

```ruby
policy.effect                # => :permit
policy.permit?               # => true
policy.forbid?               # => false
policy.conditions?           # => false
```

> The `#conditions?` method, also named `#non_scope_constraint?` after Cedar's Rust API, tells whether the policy has a `when` or `unless` clause.

Read the entities a policy names, in its scope and its conditions, and its scope:

```ruby
policy.entity_literals
# => [Action::"view", Role::"Admin"]
policy.principal_constraint
# => #<data CedarPolicy::PrincipalConstraint operator=:in, entity_type=nil, entity=Role::"Admin">
policy.action_constraint
# => #<data CedarPolicy::ActionConstraint operator=:eq, entities=[Action::"view"]>
policy.resource_constraint
# => #<data CedarPolicy::ResourceConstraint operator=:any, entity_type=nil, entity=nil>
```

For the principal and the resource, the `operator` is one of `:any`, `:eq`, `:in`, `:is` and `:is_in`; `entity_type` is set for `:is` and `:is_in`, and `entity` for `:eq`, `:in` and `:is_in`. For the action, the `operator` is one of `:any`, `:eq` and `:in`, and `entities` lists the actions it names, so `action in Action::"view"` reads as `action in [Action::"view"]`. Match a scope by its fields:

```ruby
case policy.principal_constraint
in { operator: :in, entity: } then entity # => Role::"Admin"
in { operator: :any } then nil
end

policy.resource_constraint in { operator: :any } # => true
```

A policy linked to a template tells which template and which entities it came from; a static policy answers `nil` to both. The links take the keywords of `PolicySet#link`, in Cedar's slot order, so they link again as they are.

```ruby
policy = policy_set["policy1@alice"]
policy.static?        # => false
policy.template_id    # => "policy1"
policy.template_links # => { principal: User::"alice" }
```

### Template

Parse a policy template, a policy whose scope holds the `?principal` or `?resource` slot, from the Cedar Language or the JSON policy format. A source without a slot raises `CedarPolicy::ParseError`; parse it as a `Policy` instead.

```ruby
template = CedarPolicy::Template.new(<<~TEMPLATE, id: "CanView")
  permit(principal == ?principal, action == Action::"view", resource);
TEMPLATE
template = CedarPolicy::Template.from_json(File.read("template.json"), id: "CanView")

template.id                    # => "CanView"
template.with_id("view#0").id  # => "view#0", a copy; the original keeps its ID
template.effect                # => :permit, with #permit? and #forbid? as on Policy
template.conditions?           # => false, also named #non_scope_constraint? as on Policy
template.principal_constraint
# => #<data CedarPolicy::TemplatePrincipalConstraint operator=:eq, entity_type=nil, entity=nil>
template.principal_constraint.slot? # => true
template.action_constraint
# => #<data CedarPolicy::ActionConstraint operator=:eq, entities=[Action::"view"]>
template.resource_constraint
# => #<data CedarPolicy::TemplateResourceConstraint operator=:any, entity_type=nil, entity=nil>
```

The fields read as on `Policy`, except that `entity` is `nil` where the principal or resource scope holds its slot, and `#slot?` tells so; the action scope holds no slot.

### Schema

A [schema](https://docs.cedarpolicy.com/schema/schema.html) declares the entity types and actions. Pass it to `Request` and `Entities` to read their data by the declared types; the authorizer does not take it.

```ruby
schema = CedarPolicy::Schema.new(<<~SCHEMA) # or CedarPolicy::Schema.from_json(json)
  entity Role;
  entity User in [Role];
  entity Image { owner: User };
  action AdminActions;
  action view, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
SCHEMA
```

Both raise `CedarPolicy::SchemaError` when the schema is invalid, whether its syntax is wrong or it refers to an undeclared type.

List the entity types and actions it declares, the action groups among them, the entity types its actions take as the principal or the resource, and the actions that take a given principal and resource type, in no particular order:

```ruby
schema.entity_types  # => ["Image", "Role", "User"]
schema.actions       # => [Action::"AdminActions", Action::"delete", Action::"view"]
schema.action_groups # => [Action::"AdminActions"]
schema.principals    # => ["User", "User"], once for each action that takes it
schema.resources     # => ["Image", "Image"]

action = CedarPolicy::EntityUid.new("Action", "view") # or { type: "Action", id: "view" }
schema.principals_for(action:) # => ["User"], or nil
schema.resources_for(action:)  # => ["Image"], or nil
schema.actions_for(principal: "User", resource: "Image") # => [Action::"delete", Action::"view"]
```

List the entity types that an entity of a type can be in, directly or through another, in no particular order:

```ruby
schema.ancestors_of("User") # => ["Role"], or nil
```

Read the actions as entities whose parents are the action groups they are in, directly or through another, in no particular order:

```ruby
admin = CedarPolicy::EntityUid.new("Action", "AdminActions")
schema.action_entities.select { |action| action.parents.include?(admin) }.map(&:uid)
# => [Action::"delete", Action::"view"]
```

A Cedar schema may still declare a name that shadows another, such as an entity named after a builtin type. Cedar accepts it and reports a warning.

```ruby
CedarPolicy::Schema.new("entity decimal;").warnings.map(&:message)
# => ["The name `decimal` shadows a builtin Cedar name. You'll have to refer to the builtin as `__cedar::decimal`."]
```

A schema split across files is read one file at a time as a `CedarPolicy::SchemaFragment`, in either format. A fragment may refer to types that another fragment declares, and `Schema.from_fragments` builds one schema from them:

```ruby
identity = CedarPolicy::SchemaFragment.new(File.read("schema/identity.cedarschema"))
images = CedarPolicy::SchemaFragment.from_json(File.read("schema/images.cedarschema.json"))
schema = CedarPolicy::Schema.from_fragments([identity, images])
schema.entity_types # => ["Image", "Role", "User"]
```

A fragment raises `CedarPolicy::SchemaError` when its syntax is wrong, and the schema built from them when they refer to an undeclared type or declare one twice. Each fragment holds the warnings of its file in `#warnings`; the schema built from them has none.

Read the annotations, such as `@doc`, that a fragment declares on an entity type or an action:

```ruby
fragment = CedarPolicy::SchemaFragment.new(<<~SCHEMA)
  @doc("A person who signs in")
  entity User;
  entity Image;
  @doc("See an image")
  action view appliesTo { principal: [User], resource: [Image] };
SCHEMA
fragment.annotations_for(entity_type: "User") # => {"doc" => "A person who signs in"}, or nil
fragment.annotations_for(action: CedarPolicy::EntityUid.new("Action", "view")) # => {"doc" => "See an image"}, or nil
```

Write a fragment back as JSON with `#as_json` and `#to_json`, or as Cedar text with `#to_cedar`, which raises `CedarPolicy::SchemaError` where the text cannot stand for it, such as an entity type that takes its shape from a common type:

```ruby
fragment = CedarPolicy::SchemaFragment.new("entity Role; entity User in [Role];")
fragment.to_json # => {"":{"entityTypes":{"Role":{},"User":{"memberOfTypes":["Role"]}},"actions":{}}}
CedarPolicy::SchemaFragment.from_json(fragment.to_json).to_cedar # => "entity Role;\n\nentity User in [Role];\n"
```

The annotations and the written form stay with the fragment; the schema built from fragments has neither.

### Request

Prepare the Entity's ID via `EntityUid` or an object with `#to_hash` method which returns a hash with `:type` and `:id` keys.

```ruby
principal = CedarPolicy::EntityUid.new("AdminUser", "1") # or { type: "AdminUser", id: "1" }
action = CedarPolicy::EntityUid.new("Action", "view")
resource = CedarPolicy::EntityUid.new("Image", "1")
```

The `Context` object is used to store the request context. Use `Context` or an object with `#to_hash` method which returns a hash.

```ruby
ctx = CedarPolicy::Context.new({ ip: "127.0.0.1" }) # or { ip: "127.0.0.1" }
```
> The `Context` object can initialize without any arguments as an empty context.

Create a `Request` object with the principal, action, resource, and context.

```ruby
request = CedarPolicy::Request.new(principal, action, resource, ctx)
```

With a `Schema`, Cedar reads the context by the type the action declares and checks the request against the schema. It raises `CedarPolicy::RequestValidationError` when the request does not conform, and `CedarPolicy::ContextError` when Cedar cannot read the context, such as for an action the schema does not declare.

```ruby
request = CedarPolicy::Request.new(principal, action, resource, ctx, schema: schema)
```

### Entities

Define the entities with related this request. It should be an array of `Entity` objects, or hashes (or objects with `#to_hash` method) with `:uid`, `:attrs`, `:parents`, and `:tags` keys. Only `:uid` is required. Like the IDs of a `Request`, the `:uid` and each parent can be an `EntityUid` or an object with `#to_hash` method which returns a hash with `:type` and `:id` keys.

```ruby
entities = CedarPolicy::Entities.new([
    CedarPolicy::Entity.new(
        CedarPolicy::EntityUid.new("User", "1"),
        attrs: { role: "admin" },
        parents: [] # Parents' EntityUid
    ),
    {
        uid: { type: "Image", id: "1" },
        attrs: {},
        parents: [],
        tags: { visibility: "public" }
    }
])
```

Attribute, tag, and context values are JSON values (`String`, `Integer`, `true`/`false`, `Array`, `Hash`), `EntityUid` as an entity reference, or a Ruby value of a Cedar extension type. Any other value raises `JSON::GeneratorError`, so convert it first, for example a `Set` with `#to_a`.

| Ruby | Cedar |
|---|---|
| `Time`, and what answers `is_a?(Time)` as Rails' `ActiveSupport::TimeWithZone` does | `datetime`, in UTC to the millisecond; a finer fraction is dropped |
| `DateTime` | `datetime`, as its `#to_time` |
| `Date` | `datetime` at its midnight in UTC |
| `IPAddr` | `ipaddr`, with its prefix |
| `BigDecimal` | `decimal`; Cedar raises for more than four fraction digits |
| `CedarPolicy::Duration`, from the text Cedar's `duration()` reads, which raises `CedarPolicy::ParseError` when Cedar cannot read it | `duration`; two of the same length are equal, as in Cedar |
| Rails' `ActiveSupport::Duration` | `duration` to the millisecond; months and years raise `ArgumentError`, as their length varies |

```ruby
ctx = CedarPolicy::Context.new({
  now: Time.now, ip: IPAddr.new("10.0.0.1"), amount: BigDecimal("9.99"),
  ttl: CedarPolicy::Duration.new("1h30m")
})
```

ActiveSupport stays optional. When it is loaded before `cedar_policy`, as in a Rails application, `ActiveSupport::Duration` is supported at once. Otherwise require its support after both:

```ruby
require "cedar_policy"
require "active_support"
require "cedar_policy/active_support"
```

With a `Schema`, Cedar reads the entities by their declared types: an attribute declared as an entity takes `{ type:, id: }`, and the actions of the schema join the entities, so `action in` matches an action group. The authorizer raises `CedarPolicy::EntitiesError` when the entities do not conform to the schema.

```ruby
entities = CedarPolicy::Entities.new([
    { uid: { type: "Image", id: "1" }, attrs: { owner: { type: "User", id: "1" } } }
], schema: schema)
```

`EntityUid`, `Duration`, `Entity`, `Entities`, and `Context` write the Cedar JSON format by `#as_json` and `#to_json`, as the `json` library and Rails expect. `#as_json` gives what `#to_json` writes, read back with `String` keys, so the extension values above keep their Cedar form inside any other value, even when Rails writes it.

```ruby
CedarPolicy::EntityUid.new("User", "1").to_json # => {"__entity":{"type":"User","id":"1"}}
CedarPolicy::Context.new({ at: Time.utc(2026) }).as_json
# => {"at" => {"__extn" => {"fn" => "datetime", "arg" => "2026-01-01T00:00:00.000Z"}}}
```

### Authorizer

Create an `Authorizer` object and authorize the request with the policy set and entities.

```ruby
authorizer = CedarPolicy::Authorizer.new
```

If boolean result is enough, use `#authorized?` method.

```ruby
authorizer.authorized?(request, policy_set, entities) # => true
```

If you want the decision with why it was made, use `#authorize` method; the decision is `:allow` or `:deny`, also told by `#allow?` and `#deny?`.

```ruby
response = authorizer.authorize(request, policy_set, entities)
response.decision # => :allow
response.allow?   # => true
response.deny?    # => false
```

If you want to know why the decision is made, use `#diagnostics` method.

```ruby
response.diagnostics.reason # => ["policy0"]
response.diagnostics.errors # => []
```

> The policy which fails to evaluate is skipped. Each error in `#errors` is an `AuthorizationError` with `#policy_id` and `#message`; it is returned, not raised.

If you want to know which policy is in `#reason`, use `PolicySet#[]` method.

```ruby
policy = policy_set["policy0"]
policy.id          # => "policy0"
policy.annotations # => {"id" => "AdminCanView"}
```

> The `#[]` method, also named `#policy`, returns `nil` when the policy is not found.

Authorizing gives the same decision in any thread or fiber, Alpine (musl) included. Inside a Fiber started from a Thread other than the main one, Cedar cannot tell how much of the Fiber's stack is left: on Linux, evaluating an expression nested about 70 levels deep, such as records within records, can overflow it and crash the process instead of failing with `recursion limit reached`, within `DEFAULT_DEPTH_LIMIT`. Where Cedar runs in such a Fiber, as in a server like Falcon, call it within `CedarPolicy.with_fresh_stack`:

```ruby
CedarPolicy.with_fresh_stack do
  authorizer.authorized?(request, policy_set, entities)
end
```

Only the calls into Cedar within the block run on a fresh stack, those of fibers and threads it starts included, so wrapping more, such as a whole request, slows nothing else.

> A fresh stack is allocated on each call: authorizing took about five times as long within the block in our measurement.

### Validator

Check the policies against a schema before authorizing with them. Cedar validates in strict mode by default and reports each problem with the policy it belongs to.

```ruby
# policy0: permit(principal == Admin::"alice", action == Action::"view", resource);
result = CedarPolicy::Validator.new(schema).validate(policy_set)
result.passed?               # => false
result.errors.map(&:message) # => ["for policy `policy0`, unrecognized entity type `Admin`"]
```

Pass `mode: :permissive` to allow policies that are well typed but outside the strict form, such as a set of mixed entity types. Cedar marks the permissive mode as experimental.

```ruby
CedarPolicy::Validator.new(schema).validate(policy_set, mode: :permissive)
```

Templates are checked with their slots open, and each linked policy with the entities it links: an entity type the schema does not declare is an error, while one the action does not apply to is only a warning that the policy can never apply.

> Each error in `#errors` and each warning in `#warnings` has `#policy_id` and `#message`. A warning, such as a policy that can never apply, does not fail the validation.

### Errors

Every error Cedar raises inherits `CedarPolicy::Error` and names the object that cannot be built or changed: `ParseError` for policies, templates, entity IDs, entity types and durations, `PolicySetError`, `SchemaError` for schemas and their fragments, `EntitiesError`, `ContextError`, and `RequestValidationError`. Its message is Cedar's, followed by the errors that caused it, such as the entity that does not conform to the schema. An input that cannot convert raises Ruby's `ArgumentError` or `TypeError` instead, and a value without a JSON form raises `JSON::GeneratorError`.

A problem that does not stop the call is returned as a plain object, not raised: an `AuthorizationError` in `Diagnostics#errors`, a `ValidationError` or `ValidationWarning` in `ValidationResult#errors` or `#warnings`, and a `SchemaWarning` in `Schema#warnings` or `SchemaFragment#warnings`.

## Roadmap

* [ ] Add DSL to improve developer experience
* [ ] Add batch authorization support, once Cedar takes it out of its experimental `tpe` feature
* [x] Diagnostics return with response
* [x] Validator support
* [x] Schema support

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To compare performance between builds, run `rake bench BENCH_LABEL=<name>` on each build; every run is compared with the earlier ones kept in `tmp/benchmark`.

To install this gem onto your local machine, run `bundle exec rake install`. Releases are cut by [release-please](https://github.com/googleapis/release-please) from the commit messages: merging its release pull request tags the version and publishes the gems to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/elct9620/cedar-policy-rb.

## License

The gem is available as open source under the terms of the [Apache-2.0 License](https://opensource.org/license/apache-2-0).
