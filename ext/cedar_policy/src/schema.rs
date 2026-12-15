use cedar_policy::{Entity, EntityTypeName, Schema, SchemaFragment, SchemaWarning};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    value::Lazy,
    Class, Error, IntoValue, KwArgs, Module, Object, RArray, RClass, RHash, RModule, Ruby,
    TryConvert, Value,
};

use crate::{
    entities::ENTITIES,
    entity_uid::{to_euid_value, EntityUidWrapper},
    error::{self, ENTITIES_ERROR, PARSE_ERROR, SCHEMA_ERROR},
    schema_fragment::RSchemaFragment,
    stack::with_parser_stack,
    utils::new_diagnostic,
    CEDAR_POLICY,
};

static SCHEMA_WARNING: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("SchemaWarning")
        .unwrap()
});

static ENTITY: Lazy<RClass> =
    Lazy::new(|ruby| ruby.get_inner(&CEDAR_POLICY).const_get("Entity").unwrap());

#[magnus::wrap(class = "CedarPolicy::Schema")]
pub struct RSchema {
    schema: Schema,
    warnings: Vec<SchemaWarning>,
}

impl RSchema {
    fn new(ruby: &Ruby, schema: String) -> Result<Self, Error> {
        with_parser_stack(|| {
            Schema::from_cedarschema_str(&schema)
                .map(|(schema, warnings)| Self {
                    schema,
                    warnings: warnings.collect(),
                })
                .map_err(error::message)
        })
        .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    // Cedar reports warnings only for the Cedar schema format.
    fn from_json(ruby: &Ruby, json: String) -> Result<Self, Error> {
        with_parser_stack(|| Schema::from_json_str(&json).map_err(error::message))
            .map(|schema| Self {
                schema,
                warnings: Vec::new(),
            })
            .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    // Each fragment keeps the warnings of its own text; Cedar reports none when joining them.
    fn from_schema_fragments(ruby: &Ruby, fragments: RArray) -> Result<Self, Error> {
        let fragments = fragments
            .into_iter()
            .map(TryConvert::try_convert)
            .collect::<Result<Vec<&RSchemaFragment>, _>>()?;

        with_parser_stack(|| {
            Schema::from_schema_fragments(fragments.into_iter().map(SchemaFragment::from))
                .map_err(error::message)
        })
        .map(|schema| Self {
            schema,
            warnings: Vec::new(),
        })
        .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    fn warnings(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.warnings.iter().map(SchemaWarningWrapper))
    }

    fn entity_types(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.schema.entity_types().map(|name| name.to_string()))
    }

    fn actions(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.schema.actions().map(to_euid_value))
    }

    fn action_groups(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.schema.action_groups().map(to_euid_value))
    }

    fn principals(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.schema.principals().map(|name| name.to_string()))
    }

    fn resources(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.schema.resources().map(|name| name.to_string()))
    }

    fn principals_for_action(
        ruby: &Ruby,
        rb_self: &Self,
        action: EntityUidWrapper,
    ) -> Option<RArray> {
        rb_self
            .schema
            .principals_for_action(&action.into())
            .map(|types| ruby.ary_from_iter(types.map(|name| name.to_string())))
    }

    fn resources_for_action(
        ruby: &Ruby,
        rb_self: &Self,
        action: EntityUidWrapper,
    ) -> Option<RArray> {
        rb_self
            .schema
            .resources_for_action(&action.into())
            .map(|types| ruby.ary_from_iter(types.map(|name| name.to_string())))
    }

    fn principals_for(
        ruby: &Ruby,
        rb_self: &Self,
        args: &[Value],
    ) -> Result<Option<RArray>, Error> {
        let args = scan_args::<(), (), (), (), RHash, ()>(args)?;
        let action = Self::action_keyword(args.keywords)?;
        Ok(Self::principals_for_action(ruby, rb_self, action))
    }

    fn resources_for(ruby: &Ruby, rb_self: &Self, args: &[Value]) -> Result<Option<RArray>, Error> {
        let args = scan_args::<(), (), (), (), RHash, ()>(args)?;
        let action = Self::action_keyword(args.keywords)?;
        Ok(Self::resources_for_action(ruby, rb_self, action))
    }

    fn action_keyword(keywords: RHash) -> Result<EntityUidWrapper, Error> {
        let kwargs = get_kwargs::<_, (EntityUidWrapper,), (), ()>(keywords, &["action"], &[])?;
        Ok(kwargs.required.0)
    }

    fn actions_for_principal_and_resource(
        ruby: &Ruby,
        rb_self: &Self,
        principal: String,
        resource: String,
    ) -> Result<RArray, Error> {
        let principal = to_entity_type(ruby, &principal)?;
        let resource = to_entity_type(ruby, &resource)?;
        Ok(ruby.ary_from_iter(
            rb_self
                .schema
                .actions_for_principal_and_resource(&principal, &resource)
                .map(to_euid_value),
        ))
    }

    fn actions_for(ruby: &Ruby, rb_self: &Self, args: &[Value]) -> Result<RArray, Error> {
        let args = scan_args::<(), (), (), (), RHash, ()>(args)?;
        let kwargs = get_kwargs::<_, (String, String), (), ()>(
            args.keywords,
            &["principal", "resource"],
            &[],
        )?;
        let (principal, resource) = kwargs.required;
        Self::actions_for_principal_and_resource(ruby, rb_self, principal, resource)
    }

    fn ancestors(
        ruby: &Ruby,
        rb_self: &Self,
        entity_type: String,
    ) -> Result<Option<RArray>, Error> {
        let entity_type = to_entity_type(ruby, &entity_type)?;
        Ok(rb_self
            .schema
            .ancestors(&entity_type)
            .map(|types| ruby.ary_from_iter(types.map(|name| name.to_string()))))
    }

    fn action_entities(ruby: &Ruby, rb_self: &Self) -> Result<Value, Error> {
        let actions = rb_self
            .schema
            .action_entities()
            .map_err(|e| Error::new(ruby.get_inner(&ENTITIES_ERROR), error::message(e)))?;
        let actions = ruby.ary_from_iter(actions.into_iter().map(EntityWrapper));
        ruby.get_inner(&ENTITIES).new_instance((actions,))
    }
}

pub fn to_entity_type(ruby: &Ruby, name: &str) -> Result<EntityTypeName, Error> {
    name.parse::<EntityTypeName>()
        .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), error::message(e)))
}

impl<'a> From<&'a RSchema> for &'a Schema {
    fn from(schema: &'a RSchema) -> Self {
        &schema.schema
    }
}

/// Only for the actions of a schema, which have no attributes or tags.
struct EntityWrapper(Entity);

impl IntoValue for EntityWrapper {
    fn into_value_with(self, handle: &Ruby) -> Value {
        let (uid, _, parents) = self.0.into_inner();
        let kwargs = handle.hash_new();
        kwargs
            .aset(
                handle.to_symbol("parents"),
                handle.ary_from_iter(parents.iter().map(to_euid_value)),
            )
            .unwrap();
        handle
            .get_inner(&ENTITY)
            .new_instance((to_euid_value(&uid), KwArgs(kwargs)))
            .unwrap()
    }
}

pub struct SchemaWarningWrapper<'a>(pub &'a SchemaWarning);

impl IntoValue for SchemaWarningWrapper<'_> {
    fn into_value_with(self, handle: &Ruby) -> Value {
        new_diagnostic(
            handle,
            handle.get_inner(&SCHEMA_WARNING),
            &[("@message", self.0.to_string())],
        )
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("Schema", ruby.class_object())?;
    class.define_singleton_method("new", function!(RSchema::new, 1))?;
    class.define_singleton_method("from_json", function!(RSchema::from_json, 1))?;
    class.define_singleton_method(
        "from_schema_fragments",
        function!(RSchema::from_schema_fragments, 1),
    )?;
    class.define_singleton_method(
        "from_fragments",
        function!(RSchema::from_schema_fragments, 1),
    )?;
    class.define_method("warnings", method!(RSchema::warnings, 0))?;
    class.define_method("entity_types", method!(RSchema::entity_types, 0))?;
    class.define_method("actions", method!(RSchema::actions, 0))?;
    class.define_method("action_groups", method!(RSchema::action_groups, 0))?;
    class.define_method("principals", method!(RSchema::principals, 0))?;
    class.define_method("resources", method!(RSchema::resources, 0))?;
    class.define_method(
        "principals_for_action",
        method!(RSchema::principals_for_action, 1),
    )?;
    class.define_method("principals_for", method!(RSchema::principals_for, -1))?;
    class.define_method(
        "resources_for_action",
        method!(RSchema::resources_for_action, 1),
    )?;
    class.define_method("resources_for", method!(RSchema::resources_for, -1))?;
    class.define_method(
        "actions_for_principal_and_resource",
        method!(RSchema::actions_for_principal_and_resource, 2),
    )?;
    class.define_method("actions_for", method!(RSchema::actions_for, -1))?;
    class.define_method("ancestors", method!(RSchema::ancestors, 1))?;
    class.define_method("ancestors_of", method!(RSchema::ancestors, 1))?;
    class.define_method("action_entities", method!(RSchema::action_entities, 0))?;

    Ok(())
}
