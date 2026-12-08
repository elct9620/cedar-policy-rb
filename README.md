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

Give the entities a [schema](https://docs.cedarpolicy.com/schema/schema.html) to read them by their declared types. An attribute declared as an entity then takes `{ type:, id: }`, and the actions of the schema join the entities, so `action in` matches an action group.

```ruby
schema = CedarPolicy::Schema.new(<<~SCHEMA) # or CedarPolicy::Schema.from_json(json)
  entity User;
  entity Image { owner: User };
  action AdminActions;
  action view, delete in [AdminActions] appliesTo { principal: [User], resource: [Image] };
SCHEMA

entities = CedarPolicy::Entities.new([
    { uid: { type: "Image", id: "1" }, attrs: { owner: { type: "User", id: "1" } } }
], schema: schema)
```

`Schema.new` and `Schema.from_json` raise `CedarPolicy::ParseError` when the schema is invalid. The authorizer raises `CedarPolicy::EntitiesError` when the entities do not conform to the schema.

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

> The policy which fails to evaluate is skipped. Each error in `#errors` has `#policy_id` and `#message`.

If you want to know which policy is in `#reason`, use `PolicySet#[]` method.

```ruby
policy = policy_set["policy0"]
policy.id          # => "policy0"
policy.annotations # => {"id" => "AdminCanView"}
```

> The `#[]` method, also named `#policy`, returns `nil` when the policy is not found.

## Roadmap

* [ ] Add DSL to improve developer experience
* [ ] Add batch authorization support
* [x] Diagnostics return with response
* [ ] Validator support
* [ ] Schema support

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/elct9620/cedar-policy-rb.

## License

The gem is available as open source under the terms of the [Apache-2.0 License](https://opensource.org/license/apache-2-0).
