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

Both raise `CedarPolicy::ParseError` when the policies are invalid.

> Currently, the single policy is not supported.

### Schema

A [schema](https://docs.cedarpolicy.com/schema/schema.html) declares the entity types and actions. Pass it to `Request` and `Entities` to read their data by the declared types; the authorizer does not take it.

```ruby
schema = CedarPolicy::Schema.new(<<~SCHEMA) # or CedarPolicy::Schema.from_json(json)
  entity User;
  entity Image { owner: User };
  action AdminActions;
  action view, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
SCHEMA
```

Both raise `CedarPolicy::SchemaError` when the schema is invalid, whether its syntax is wrong or it refers to an undeclared type.

A Cedar schema may still declare a name that shadows another, such as an entity named after a builtin type. Cedar accepts it and reports a warning.

```ruby
CedarPolicy::Schema.new("entity decimal;").warnings.map(&:message)
# => ["The name `decimal` shadows a builtin Cedar name. You'll have to refer to the builtin as `__cedar::decimal`."]
```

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

Attribute, tag, and context values are JSON values (`String`, `Integer`, `true`/`false`, `Array`, `Hash`) or `EntityUid` as an entity reference. Any other value raises `JSON::GeneratorError`, so convert it first, for example a `Set` with `#to_a`.

With a `Schema`, Cedar reads the entities by their declared types: an attribute declared as an entity takes `{ type:, id: }`, and the actions of the schema join the entities, so `action in` matches an action group. The authorizer raises `CedarPolicy::EntitiesError` when the entities do not conform to the schema.

```ruby
entities = CedarPolicy::Entities.new([
    { uid: { type: "Image", id: "1" }, attrs: { owner: { type: "User", id: "1" } } }
], schema: schema)
```

`EntityUid`, `Entity`, `Entities`, and `Context` write the Cedar JSON format by `#as_json` and `#to_json`, as the `json` library and Rails expect.

```ruby
CedarPolicy::EntityUid.new("User", "1").to_json # => {"__entity":{"type":"User","id":"1"}}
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

If you want to get the decision object, use `#authorize` method.

```ruby
response = authorizer.authorize(request, policy_set, entities)
response.decision # => CedarPolicy::Decision::ALLOW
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

> Each error in `#errors` and each warning in `#warnings` has `#policy_id` and `#message`. A warning, such as a policy that can never apply, does not fail the validation.

### Errors

Every error Cedar raises inherits `CedarPolicy::Error` and names the object that cannot be built: `ParseError` for policies and entity IDs, `SchemaError`, `EntitiesError`, `ContextError`, and `RequestValidationError`. An input that cannot convert raises Ruby's `ArgumentError` or `TypeError` instead, and a value without a JSON form raises `JSON::GeneratorError`.

A problem that does not stop the call is returned as a plain object, not raised: an `AuthorizationError` in `Diagnostics#errors`, a `ValidationError` or `ValidationWarning` in `ValidationResult#errors` or `#warnings`, and a `SchemaWarning` in `Schema#warnings`.

## Roadmap

* [ ] Add DSL to improve developer experience
* [ ] Add batch authorization support
* [x] Diagnostics return with response
* [x] Validator support
* [x] Schema support

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To compare performance between builds, run `rake bench BENCH_LABEL=<name>` on each build; every run is compared with the earlier ones kept in `tmp/benchmark`.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/elct9620/cedar-policy-rb.

## License

The gem is available as open source under the terms of the [Apache-2.0 License](https://opensource.org/license/apache-2-0).
