use cedar_policy::{Schema, SchemaWarning};
use magnus::{
    function, method, value::Lazy, Attr, Error, IntoValue, Module, Object, RArray, RClass, RModule,
    Ruby, Value,
};

use crate::{error::SCHEMA_ERROR, stack::with_parser_stack, utils::new_diagnostic, CEDAR_POLICY};

/// A name the schema declares that shadows another; the schema is still valid.
static SCHEMA_WARNING: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("SchemaWarning", ruby.class_object())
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

    ruby.get_inner(&SCHEMA_WARNING)
        .define_attr("message", Attr::Read)?;

    Ok(())
}
