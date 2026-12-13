use cedar_policy::{SchemaFragment, SchemaWarning};
use magnus::{function, method, Error, Module, Object, RArray, RModule, Ruby};

use crate::{error::SCHEMA_ERROR, schema::SchemaWarningWrapper, stack::with_parser_stack};

#[magnus::wrap(class = "CedarPolicy::SchemaFragment")]
pub struct RSchemaFragment {
    fragment: SchemaFragment,
    warnings: Vec<SchemaWarning>,
}

impl RSchemaFragment {
    fn new(ruby: &Ruby, schema: String) -> Result<Self, Error> {
        with_parser_stack(|| {
            SchemaFragment::from_cedarschema_str(&schema)
                .map(|(fragment, warnings)| Self {
                    fragment,
                    warnings: warnings.collect(),
                })
                .map_err(|e| e.to_string())
        })
        .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    // Cedar reports warnings only for the Cedar schema format.
    fn from_json(ruby: &Ruby, json: String) -> Result<Self, Error> {
        with_parser_stack(|| SchemaFragment::from_json_str(&json).map_err(|e| e.to_string()))
            .map(|fragment| Self {
                fragment,
                warnings: Vec::new(),
            })
            .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    fn warnings(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.warnings.iter().map(SchemaWarningWrapper))
    }
}

impl From<&RSchemaFragment> for SchemaFragment {
    fn from(fragment: &RSchemaFragment) -> Self {
        fragment.fragment.clone()
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("SchemaFragment", ruby.class_object())?;
    class.define_singleton_method("new", function!(RSchemaFragment::new, 1))?;
    class.define_singleton_method("from_json", function!(RSchemaFragment::from_json, 1))?;
    class.define_method("warnings", method!(RSchemaFragment::warnings, 0))?;

    Ok(())
}
