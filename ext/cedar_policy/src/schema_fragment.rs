use std::collections::BTreeMap;

use cedar_policy::{EntityNamespace, EntityTypeName, EntityUid, SchemaFragment, SchemaWarning};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    Error, Module, Object, RArray, RHash, RModule, Ruby, Value,
};

use crate::{
    annotations::to_annotation_map,
    entity_uid::EntityUidWrapper,
    error::{PARSE_ERROR, SCHEMA_ERROR},
    json,
    schema::{to_entity_type, SchemaWarningWrapper},
    stack::with_parser_stack,
};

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

    fn as_json(ruby: &Ruby, rb_self: &Self, _args: &[Value]) -> Result<Value, Error> {
        let json =
            with_parser_stack(|| rb_self.fragment.to_json_string().map_err(|e| e.to_string()))
                .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))?;
        json::load(ruby, &json)
    }

    fn to_cedar(ruby: &Ruby, rb_self: &Self) -> Result<String, Error> {
        with_parser_stack(|| rb_self.fragment.to_cedarschema().map_err(|e| e.to_string()))
            .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }

    fn warnings(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.warnings.iter().map(SchemaWarningWrapper))
    }

    fn entity_type_annotations(
        ruby: &Ruby,
        rb_self: &Self,
        entity_type: String,
    ) -> Result<Option<BTreeMap<String, String>>, Error> {
        let entity_type = to_entity_type(ruby, &entity_type)?;
        let namespace = to_namespace(ruby, &entity_type)?;
        Ok(rb_self
            .fragment
            .entity_type_annotations(namespace, entity_type.basename())
            .map(to_annotation_map))
    }

    fn action_annotations(
        ruby: &Ruby,
        rb_self: &Self,
        action: EntityUidWrapper,
    ) -> Result<Option<BTreeMap<String, String>>, Error> {
        let action = EntityUid::from(action);
        if action.type_name().basename() != "Action" {
            return Ok(None);
        }
        let namespace = to_namespace(ruby, action.type_name())?;
        Ok(rb_self
            .fragment
            .action_annotations(namespace, action.id())
            .map(to_annotation_map))
    }

    fn annotations_for(
        ruby: &Ruby,
        rb_self: &Self,
        args: &[Value],
    ) -> Result<Option<BTreeMap<String, String>>, Error> {
        let args = scan_args::<(), (), (), (), RHash, ()>(args)?;
        let kwargs = get_kwargs::<_, (), (Option<String>, Option<EntityUidWrapper>), ()>(
            args.keywords,
            &[],
            &["entity_type", "action"],
        )?;
        match kwargs.optional {
            (Some(entity_type), None) => Self::entity_type_annotations(ruby, rb_self, entity_type),
            (None, Some(action)) => Self::action_annotations(ruby, rb_self, action),
            (Some(_), Some(_)) | (None, None) => Err(Error::new(
                ruby.exception_arg_error(),
                "pass either entity_type: or action:",
            )),
        }
    }
}

fn to_namespace(ruby: &Ruby, type_name: &EntityTypeName) -> Result<Option<EntityNamespace>, Error> {
    let namespace = type_name.namespace();
    if namespace.is_empty() {
        return Ok(None);
    }
    namespace
        .parse::<EntityNamespace>()
        .map(Some)
        .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string()))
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
    json::include_serializable(ruby, class)?;
    class.define_method("as_json", method!(RSchemaFragment::as_json, -1))?;
    class.define_method("to_cedar", method!(RSchemaFragment::to_cedar, 0))?;
    class.define_method("warnings", method!(RSchemaFragment::warnings, 0))?;
    class.define_method(
        "entity_type_annotations",
        method!(RSchemaFragment::entity_type_annotations, 1),
    )?;
    class.define_method(
        "action_annotations",
        method!(RSchemaFragment::action_annotations, 1),
    )?;
    class.define_method(
        "annotations_for",
        method!(RSchemaFragment::annotations_for, -1),
    )?;

    Ok(())
}
