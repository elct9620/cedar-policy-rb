# Changelog

## [0.14.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.13.0...v0.14.0) (2026-12-18)


### Features

* list the actions of a Schema with the groups they are in ([#182](https://github.com/elct9620/cedar-policy-rb/issues/182)) ([3f8453d](https://github.com/elct9620/cedar-policy-rb/commit/3f8453dfccbc0b9443c2d4222e64253e72782837))
* read a Schema split across files ([#184](https://github.com/elct9620/cedar-policy-rb/issues/184)) ([f80b0bf](https://github.com/elct9620/cedar-policy-rb/commit/f80b0bfd1da982ff6d90a54fd007e14de44e46ae))
* read the annotations of entity types and actions in a schema fragment ([#185](https://github.com/elct9620/cedar-policy-rb/issues/185)) ([fd418ac](https://github.com/elct9620/cedar-policy-rb/commit/fd418ac79f6a339fd7323bb1dba49e059ec07383))
* ship the RBS signatures of schemas and validation ([#194](https://github.com/elct9620/cedar-policy-rb/issues/194)) ([6334b08](https://github.com/elct9620/cedar-policy-rb/commit/6334b085357f85b6ec74f266881a06715b24578e))
* ship the RBS signatures of templates ([#195](https://github.com/elct9620/cedar-policy-rb/issues/195)) ([ef2e81d](https://github.com/elct9620/cedar-policy-rb/commit/ef2e81ddce65d56326c06f8ea8fa0329b357a798))
* ship the RBS signatures of the classes that authorize a request ([#193](https://github.com/elct9620/cedar-policy-rb/issues/193)) ([93dced9](https://github.com/elct9620/cedar-policy-rb/commit/93dced9e656b5138e8ee97fe84177081df00dfb9))
* write a schema fragment back as JSON or Cedar text ([#186](https://github.com/elct9620/cedar-policy-rb/issues/186)) ([8befa27](https://github.com/elct9620/cedar-policy-rb/commit/8befa270ed6ea9566a4522448173265e95acf969))


### Bug Fixes

* declare the class methods Data gives the scope constraints ([38aa27d](https://github.com/elct9620/cedar-policy-rb/commit/38aa27ddb57e69b70f3070260556a4daceb2ff33))
* keep the causes of a Cedar error in its message ([#187](https://github.com/elct9620/cedar-policy-rb/issues/187)) ([ccbfa86](https://github.com/elct9620/cedar-policy-rb/commit/ccbfa86a2230db5acefb61b3be204d1b3902cb7f))
* keep the dev-only RBS stubs out of the gem ([60656af](https://github.com/elct9620/cedar-policy-rb/commit/60656afbae71b66e86faf12b72c32369177824ca))
* read a nil mode as the default when validating ([1547741](https://github.com/elct9620/cedar-policy-rb/commit/154774152a08ff3365054b37ccbe3b98d3dadee9))
* read the JSON Cedar writes back however deep it nests ([b4c0f38](https://github.com/elct9620/cedar-policy-rb/commit/b4c0f3876c9be4793b5dbeb6036ca884fbdaee3c))
* return the Entities from #each ([89e5f8a](https://github.com/elct9620/cedar-policy-rb/commit/89e5f8a2033e698fd8421bbaa9485ab309505db9))

## [0.13.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.12.1...v0.13.0) (2026-12-11)


### ⚠ BREAKING CHANGES

* #as_json of Context, Entity, Entities and EntityUid returns plain JSON values with String keys instead of the Ruby values given to them.

### Features

* add Duration for Cedar duration values ([c45e53c](https://github.com/elct9620/cedar-policy-rb/commit/c45e53c467a7fdc4d5aa8773e6bb6d4571e9e249))
* give the Cedar JSON of a context or an entity by #as_json ([fed491d](https://github.com/elct9620/cedar-policy-rb/commit/fed491d40de435671b62fdef630fbace7678d50a))
* list the actions for a principal and resource type in a Schema ([#180](https://github.com/elct9620/cedar-policy-rb/issues/180)) ([2f7b747](https://github.com/elct9620/cedar-policy-rb/commit/2f7b747d7a9fe937b22646bc40df04db371aa417))
* list the ancestor types of an entity type in a Schema ([#181](https://github.com/elct9620/cedar-policy-rb/issues/181)) ([f7b4b6e](https://github.com/elct9620/cedar-policy-rb/commit/f7b4b6e1a82a9621825c5aba3bbe5713c381c723))
* list the entity types and actions of a Schema ([#176](https://github.com/elct9620/cedar-policy-rb/issues/176)) ([8b72572](https://github.com/elct9620/cedar-policy-rb/commit/8b72572f1bf4a237f837a2c394c0f7fd5a506594))
* list the principal and resource types of a Schema ([#178](https://github.com/elct9620/cedar-policy-rb/issues/178)) ([9125e74](https://github.com/elct9620/cedar-policy-rb/commit/9125e74ba7e72ee67b013d1d09bbac896ce27661))
* list the principal and resource types of an action in a Schema ([#179](https://github.com/elct9620/cedar-policy-rb/issues/179)) ([87ed949](https://github.com/elct9620/cedar-policy-rb/commit/87ed9492e4744751cb816c9f95187f3aaa68ceb7))
* pass Rails durations as Cedar duration values ([01c7442](https://github.com/elct9620/cedar-policy-rb/commit/01c744233bcfb8092a95513f98cb20f5fe2a9b87))
* pass Ruby times, addresses and decimals as Cedar extension values ([94f5e21](https://github.com/elct9620/cedar-policy-rb/commit/94f5e2166c6bea2f281a244b0382e1ee808b78b9))

## [0.12.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.12.0...v0.12.1) (2026-12-10)


### Bug Fixes

* keep entities that share a UID but differ ([#174](https://github.com/elct9620/cedar-policy-rb/issues/174)) ([6d47040](https://github.com/elct9620/cedar-policy-rb/commit/6d47040080e65aff508a07fd2b7766fd1b1a4ac2))

## [0.12.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.11.0...v0.12.0) (2026-12-10)


### Features

* add #conditions? to Policy and Template ([#172](https://github.com/elct9620/cedar-policy-rb/issues/172)) ([b851ca4](https://github.com/elct9620/cedar-policy-rb/commit/b851ca45b38054235b5cee525216e00bdc3e32c1))

## [0.11.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.10.1...v0.11.0) (2026-12-10)


### ⚠ BREAKING CHANGES

* a policy or template nested deeper than 100 raises ParseError unless depth_limit: allows it.
* CedarPolicy::Decision is removed; compare Response#decision with :allow or :deny, or ask #allow? and #deny?.

### Features

* read the action and resource scope of a Policy and Template ([6e59fdf](https://github.com/elct9620/cedar-policy-rb/commit/6e59fdfd2a5fc39c26b9d7c028638a366959f8ec))
* read the effect of a Policy and whether it has conditions ([#170](https://github.com/elct9620/cedar-policy-rb/issues/170)) ([ff0a85c](https://github.com/elct9620/cedar-policy-rb/commit/ff0a85cf639f59a326f89d59c76a98b64abe48cd))
* read the effect of a Template and whether it has conditions ([f2015d8](https://github.com/elct9620/cedar-policy-rb/commit/f2015d89b39936c4f365dc327a0dcdd02c369edf))
* run Cedar on a fresh stack within CedarPolicy.with_fresh_stack ([e79411e](https://github.com/elct9620/cedar-policy-rb/commit/e79411e9d0c5f1fff21a81090d28b8c57aaf13bd))
* tell a Response's decision as :allow or :deny ([0dc5d08](https://github.com/elct9620/cedar-policy-rb/commit/0dc5d082a6abb608bff3e1bc40362ab54d665225))
* write a Policy, Template and PolicySet as Cedar JSON ([2a29348](https://github.com/elct9620/cedar-policy-rb/commit/2a29348950a1f874af4d32819f37810b72441503))
* write a Policy, Template and PolicySet as Cedar text ([4489849](https://github.com/elct9620/cedar-policy-rb/commit/4489849b682c3f16b0797c6bb23c2cb41fe79452))


### Bug Fixes

* parse policies on a stack of known size, within a depth limit ([76b3631](https://github.com/elct9620/cedar-policy-rb/commit/76b3631d7d0f491273407195f0fb17b622c97822))

## [0.10.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.10.0...v0.10.1) (2026-12-09)


### Bug Fixes

* run Cedar on a stack it can measure ([02e3dfb](https://github.com/elct9620/cedar-policy-rb/commit/02e3dfb23adfe32d5bd2a424f2a5d76ec2f433f5))

## [0.10.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.9.0...v0.10.0) (2026-12-09)


### Features

* add and look up templates in a PolicySet ([5898692](https://github.com/elct9620/cedar-policy-rb/commit/58986929ede8d2af651a2f3ca4bf9406dac29031))
* link a template into a PolicySet and unlink it ([203eeef](https://github.com/elct9620/cedar-policy-rb/commit/203eeef645050a341d5633978fdbaf0a02033f69))
* parse a policy Template and read its principal slot ([4e4f1b8](https://github.com/elct9620/cedar-policy-rb/commit/4e4f1b88265e93415cef484674f7ee8759172f0c))
* remove a template from a PolicySet ([7d50a0d](https://github.com/elct9620/cedar-policy-rb/commit/7d50a0dbe078f61408d59b86462973069e94f189))
* tell a linked Policy's template and slots ([0928dcb](https://github.com/elct9620/cedar-policy-rb/commit/0928dcb735646760088cfed0a4858e7de1d5b247))

## [0.9.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.8.1...v0.9.0) (2026-12-09)


### ⚠ BREAKING CHANGES

* PolicySet#policy_ids is removed. Use `policy_set.map(&:id)` for the IDs, or `policy_set.map { |policy| policy.annotations["id"] }` for the @id values.

### Features

* add and remove policies in a PolicySet ([f7e1061](https://github.com/elct9620/cedar-policy-rb/commit/f7e10612712b7b15ead69f861481e44ea2d34d0a))
* build a single Policy and copy it under a new ID ([dffe542](https://github.com/elct9620/cedar-policy-rb/commit/dffe542feabb15d9d6787bbf6024ab7a14c0cc16))
* parse a Policy from the JSON policy format ([a255f7b](https://github.com/elct9620/cedar-policy-rb/commit/a255f7b96589cfa36d790000c18308e6b5bcc154))
* read the entities and principal scope of a Policy ([2c21a89](https://github.com/elct9620/cedar-policy-rb/commit/2c21a899e1ad9380615abb21ab7c838c40cab72c))
* remove PolicySet#policy_ids ([628bd0a](https://github.com/elct9620/cedar-policy-rb/commit/628bd0ab8847926c113c747e34f1b4498024867a))
* walk a PolicySet with each and Enumerable ([c0996c9](https://github.com/elct9620/cedar-policy-rb/commit/c0996c9f25b6c103e4982915a30bce06e824a1e0))


### Bug Fixes

* read entity IDs back without Cedar's escapes ([4a2ec78](https://github.com/elct9620/cedar-policy-rb/commit/4a2ec78cf5ee4ce2f8c1865aaf93b24ea3d13699))

## [0.8.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.8.0...v0.8.1) (2026-12-09)


### Performance Improvements

* authorize without copying the policy set ([#165](https://github.com/elct9620/cedar-policy-rb/issues/165)) ([c3307d9](https://github.com/elct9620/cedar-policy-rb/commit/c3307d9822237b1b8dc8f0e4509e941baaeb07d4))
* read diagnostics and entity UIDs without copying them ([de22267](https://github.com/elct9620/cedar-policy-rb/commit/de22267f3f44d91555b8bdb94cf5117a7f385615))

## [0.8.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.7.1...v0.8.0) (2026-12-08)


### ⚠ BREAKING CHANGES

* CedarPolicy::AuthorizationError no longer inherits CedarPolicy::Error or StandardError, and AuthorizationError.new takes no message, and #to_s no longer returns the message. Read #policy_id and #message from the errors in Diagnostics#errors as before.
* Entities Cedar cannot read raise CedarPolicy::EntitiesError instead of ArgumentError, and a context Cedar cannot read raises CedarPolicy::ContextError instead of RuntimeError. An input that cannot convert into Entities or Context still raises ArgumentError.
* CedarPolicy.deep_serialize is removed. Entities#to_ary returns the Entity objects and Context#to_hash returns the context as given, no longer their serialized form. An attribute, tag or context value that is neither a JSON value nor an EntityUid now raises JSON::GeneratorError; a nested object with #to_hash is no longer expanded. The gem depends on json >= 2.15.2 for JSON::Coder.
* Entity takes attrs, parents and tags as keyword arguments: Entity.new(uid, attrs: {}, parents: [], tags: {}). The uid stays positional because it is the entity's identity, like the required arguments of the other constructors. A hash entity that omits a key now gets its default instead of nil.
* required_ruby_version is now >= 3.3.0.

### Features

* accept hash-convertible uids and parents in Entity ([df65fed](https://github.com/elct9620/cedar-policy-rb/commit/df65fed9eef7a05f5f46e97d863cb4324e62d44b))
* expose policy id and message of authorization errors ([#155](https://github.com/elct9620/cedar-policy-rb/issues/155)) ([5f16b4e](https://github.com/elct9620/cedar-policy-rb/commit/5f16b4ea111e055987fcb51f89fb07a4cc2240c7))
* look up a policy and its annotations by id ([#157](https://github.com/elct9620/cedar-policy-rb/issues/157)) ([3e05bf6](https://github.com/elct9620/cedar-policy-rb/commit/3e05bf6bceac1a7342ddbc8c574134d6d5770cfc))
* parse policy sets from JSON ([4974de0](https://github.com/elct9620/cedar-policy-rb/commit/4974de05c592a29cfb94d1d76fd6e7bee750db0c))
* report schema warnings ([3f5d4b0](https://github.com/elct9620/cedar-policy-rb/commit/3f5d4b013507fd7411f0f289a61f42dbdd490b9a))
* require Ruby 3.3 or later ([60bc7ac](https://github.com/elct9620/cedar-policy-rb/commit/60bc7acaba5e2a3fb52f37a995d33eb49b9f8a8c))
* root Cedar errors at CedarPolicy::Error ([4fac4af](https://github.com/elct9620/cedar-policy-rb/commit/4fac4af09e8dfd0bc017c86430de82e1ab5a0e9d))
* support entity tags ([e55fb28](https://github.com/elct9620/cedar-policy-rb/commit/e55fb2885694a822c892611ac7faa72baf73888e))
* support schema for entities ([4568a68](https://github.com/elct9620/cedar-policy-rb/commit/4568a68d59339566ad9505e0168e787837b9c121)), closes [#7](https://github.com/elct9620/cedar-policy-rb/issues/7)
* validate policies against a schema ([64c8e74](https://github.com/elct9620/cedar-policy-rb/commit/64c8e7487940e374c8077dca30c0adf07d142604))
* validate requests against a schema ([19513e6](https://github.com/elct9620/cedar-policy-rb/commit/19513e6d8dce0530e68a98e18f8e4a856bb0fe9e)), closes [#7](https://github.com/elct9620/cedar-policy-rb/issues/7)


### Bug Fixes

* accept hash-convertible entities as README describes ([17d81af](https://github.com/elct9620/cedar-policy-rb/commit/17d81af467cd1b21146a363db907c991c62ff033))
* **deps:** bump magnus from 0.8.2 to 0.8.4 ([161e434](https://github.com/elct9620/cedar-policy-rb/commit/161e434b9eba264fcf91df7c76a5e03e18a15c80))
* keep the exception raised by respond_to? ([e7caa43](https://github.com/elct9620/cedar-policy-rb/commit/e7caa431cfcb3b81aec3ad9429fef5ddb79bd952))
* pass entity references in attributes, tags and context ([f27673e](https://github.com/elct9620/cedar-policy-rb/commit/f27673ee7062a5df7686bce1e90afe5b32640f12))
* raise EntitiesError and ContextError for invalid entities and context ([ce5ab6b](https://github.com/elct9620/cedar-policy-rb/commit/ce5ab6b70682eb9ed2ae6e2b1b3ac3a59b821c0e))
* raise SchemaError for an invalid schema ([51040c6](https://github.com/elct9620/cedar-policy-rb/commit/51040c61b892798438b10e0b8e6a9ec3f384dd6b))
* return AuthorizationError as a plain object ([461f4d6](https://github.com/elct9620/cedar-policy-rb/commit/461f4d6e8ecee210f61c54fe7ee4a90d3a37bd04))
* stop printing to stdout when comparing a decision with a non-decision ([d35f522](https://github.com/elct9620/cedar-policy-rb/commit/d35f5227d29a85672cbf04adeaa9ec2352c1535d))


### Code Refactoring

* pass Cedar JSON through JSON::Coder instead of serde_magnus ([da5b689](https://github.com/elct9620/cedar-policy-rb/commit/da5b689f2121bcf7536169a61814daac22678fc0))

## [0.7.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.7.0...v0.7.1) (2026-09-09)


### Bug Fixes

* add Ruby 4.0 to cross-compile matrix ([db45762](https://github.com/elct9620/cedar-policy-rb/commit/db457622f525cac5daae3b1f25b329aa3f9f3faf))

## [0.7.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.6.2...v0.7.0) (2026-02-26)


### Features

* add policy_ids method to PolicySet  ([3812daf](https://github.com/elct9620/cedar-policy-rb/commit/3812dafce10a6574c07316ec73e2e45c15fdcd9f))


### Bug Fixes

* **deps:** enable stable-api-compiled-fallback for Ruby 4.0 support ([c3603ec](https://github.com/elct9620/cedar-policy-rb/commit/c3603ec67e0aa25cba9f57a08c2906a1bb43ccce))

## [0.6.2](https://github.com/elct9620/cedar-policy-rb/compare/v0.6.1...v0.6.2) (2025-08-26)


### Bug Fixes

* improve Ruby version compatibility and cross-compilation ([e08a3a0](https://github.com/elct9620/cedar-policy-rb/commit/e08a3a0c2266a1feb74a83ee38705205653f3625))
* revert rb_sys to 0.9.116 and restore mingw support ([6646b08](https://github.com/elct9620/cedar-policy-rb/commit/6646b08aea8954b0071b29936d03b48854eb203a))
* select correct minimal ruby version for different platform ([9d9fc09](https://github.com/elct9620/cedar-policy-rb/commit/9d9fc09a4c8dec6269cd05b22774c5e03aeb2dce))


### Reverts

* restore rb_sys to 0.9.117 after investigation ([f1e77dd](https://github.com/elct9620/cedar-policy-rb/commit/f1e77ddca61b7c48575c6548620a76cc5954524e))

## [0.6.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.6.0...v0.6.1) (2025-08-26)


### Miscellaneous Chores

* release-as 0.6.1 ([882b4d9](https://github.com/elct9620/cedar-policy-rb/commit/882b4d9566a09f733195fc8216032a2fd0f3c7b9))

## [0.6.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.5.3...v0.6.0) (2025-06-12)


### ⚠ BREAKING CHANGES

* depends on behavior in RubyGems >= 3.3.22

### Features

* adds support for musl libc ([#43](https://github.com/elct9620/cedar-policy-rb/issues/43)) ([563f4f4](https://github.com/elct9620/cedar-policy-rb/commit/563f4f45aeb9f97cccc8aad384702a7ac5dcbc7a))


### Miscellaneous Chores

* release 0.6.0 ([1e18e75](https://github.com/elct9620/cedar-policy-rb/commit/1e18e75574ef30d00cf21de212b88360d718e5b4))

## [0.5.3](https://github.com/elct9620/cedar-policy-rb/compare/v0.5.2...v0.5.3) (2025-06-10)


### Bug Fixes

* pass ruby versions to rb-sys-dock using --ruby-versions flag ([b94f1b7](https://github.com/elct9620/cedar-policy-rb/commit/b94f1b7e9c5d52c4e514c5f8553ccf7a71b25c53))

## [0.5.2](https://github.com/elct9620/cedar-policy-rb/compare/v0.5.1...v0.5.2) (2025-01-22)


### Bug Fixes

* rb-sys version too old cause build failed ([6b58381](https://github.com/elct9620/cedar-policy-rb/commit/6b583811e9d7e8eef3fe1843e7a04f8b9fc6f975))

## [0.5.1](https://github.com/elct9620/cedar-policy-rb/compare/v0.5.0...v0.5.1) (2025-01-22)


### Bug Fixes

* the Gemfile.lock not updated ([8853e74](https://github.com/elct9620/cedar-policy-rb/commit/8853e747188e83aa4ac1bfa7b4d1c361932cdb76))

## [0.5.0](https://github.com/elct9620/cedar-policy-rb/compare/v0.4.0...v0.5.0) (2025-01-22)


### Features

* **deps:** bump rust cedar_policy to v4.3.0 ([9aea4f1](https://github.com/elct9620/cedar-policy-rb/commit/9aea4f130867243b4d61be41a2f8abfd3d021df2))
* **deps:** update cedar-policy to 4.2.0 ([a7218d7](https://github.com/elct9620/cedar-policy-rb/commit/a7218d7c3af0384cfcdae735f07b06c624ea8002))

## [0.4.0](https://github.com/elct9620/cedar-policy-rb/compare/cedar_policy-v0.3.0...cedar_policy/v0.4.0) (2024-10-06)


### Features

* **deps:** upgrade cedar-policy to v4.1.0 ([61d6fa1](https://github.com/elct9620/cedar-policy-rb/commit/61d6fa1a59ab2edd71972410c1d9d697fde60776))


### Bug Fixes

* commitizen hook file bundled into gem ([b0c9c77](https://github.com/elct9620/cedar-policy-rb/commit/b0c9c77459ec614bfd4698d804969adb9b4bccc1))
