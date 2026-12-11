use cedar_policy::{Schema, SchemaWarning};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    value::Lazy,
    Error, IntoValue, Module, Object, RArray, RClass, RHash, RModule, Ruby, Value,
};

use crate::{
    entity_uid::{to_euid_value, EntityUidWrapper},
    error::SCHEMA_ERROR,
    stack::with_parser_stack,
    utils::new_diagnostic,
    CEDAR_POLICY,
};

static SCHEMA_WARNING: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("SchemaWarning")
        .unwrap()
});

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
                .map_err(|e| e.to_string())
        })
        .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    // Cedar reports warnings only for the Cedar schema format.
    fn from_json(ruby: &Ruby, json: String) -> Result<Self, Error> {
        with_parser_stack(|| Schema::from_json_str(&json).map_err(|e| e.to_string()))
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
}

impl<'a> From<&'a RSchema> for &'a Schema {
    fn from(schema: &'a RSchema) -> Self {
        &schema.schema
    }
}

struct SchemaWarningWrapper<'a>(&'a SchemaWarning);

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

    Ok(())
}
