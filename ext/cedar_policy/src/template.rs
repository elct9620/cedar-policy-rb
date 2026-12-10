use std::collections::BTreeMap;

use cedar_policy::{Effect, PolicyId, Template, TemplatePrincipalConstraint};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    value::ReprValue,
    Error, Module, Object, RClass, RHash, Ruby, Symbol, Value,
};

use crate::{entity_uid::to_euid_value, error::PARSE_ERROR, CEDAR_POLICY};

#[magnus::wrap(class = "CedarPolicy::Template")]
pub struct RTemplate(Template);

impl RTemplate {
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(String,), (), (), (), RHash, ()>(args)?;
        let (source,) = args.required;
        let id = Self::id_keyword(args.keywords)?;

        Template::parse(id, source)
            .map(Self)
            .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string()))
    }

    fn from_json(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(String,), (), (), (), RHash, ()>(args)?;
        let (json,) = args.required;
        let id = Self::id_keyword(args.keywords)?;

        serde_json::from_str(&json)
            .map_err(|e| e.to_string())
            .and_then(|json| Template::from_json(id, json).map_err(|e| e.to_string()))
            .map(Self)
            .map_err(|message| Error::new(ruby.get_inner(&PARSE_ERROR), message))
    }

    fn id_keyword(keywords: RHash) -> Result<Option<PolicyId>, Error> {
        let kwargs = get_kwargs::<_, (), (Option<Option<String>>,), ()>(keywords, &[], &["id"])?;
        Ok(kwargs.optional.0.flatten().map(PolicyId::new))
    }

    fn id(&self) -> String {
        self.0.id().to_string()
    }

    fn annotations(&self) -> BTreeMap<String, String> {
        self.0
            .annotations()
            .map(|(key, value)| (key.to_string(), value.to_string()))
            .collect()
    }

    fn with_id(&self, id: String) -> Self {
        Self(self.0.new_id(PolicyId::new(id)))
    }

    fn effect(ruby: &Ruby, rb_self: &Self) -> Symbol {
        match rb_self.0.effect() {
            Effect::Permit => ruby.to_symbol("permit"),
            Effect::Forbid => ruby.to_symbol("forbid"),
        }
    }

    fn is_permit(&self) -> bool {
        self.0.effect() == Effect::Permit
    }

    fn is_forbid(&self) -> bool {
        self.0.effect() == Effect::Forbid
    }

    fn has_non_scope_constraint(&self) -> bool {
        self.0.has_non_scope_constraint()
    }

    fn principal_constraint(ruby: &Ruby, rb_self: &Self) -> Result<Value, Error> {
        let (operator, entity_type, entity) = match rb_self.0.principal_constraint() {
            TemplatePrincipalConstraint::Any => ("any", None, None),
            TemplatePrincipalConstraint::Eq(uid) => ("eq", None, uid),
            TemplatePrincipalConstraint::In(uid) => ("in", None, uid),
            TemplatePrincipalConstraint::Is(type_name) => ("is", Some(type_name), None),
            TemplatePrincipalConstraint::IsIn(type_name, uid) => ("is_in", Some(type_name), uid),
        };
        let class: RClass = ruby
            .get_inner(&CEDAR_POLICY)
            .const_get("TemplatePrincipalConstraint")?;

        // Data.new, not new_instance: Data#initialize takes keywords only
        class.funcall(
            "new",
            (
                ruby.to_symbol(operator),
                entity_type.map(|type_name| type_name.to_string()),
                entity.as_ref().map(to_euid_value),
            ),
        )
    }
}

impl From<&Template> for RTemplate {
    fn from(template: &Template) -> Self {
        RTemplate(template.clone())
    }
}

impl From<Template> for RTemplate {
    fn from(template: Template) -> Self {
        RTemplate(template)
    }
}

impl From<&RTemplate> for Template {
    fn from(template: &RTemplate) -> Self {
        template.0.clone()
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    let class = module.define_class("Template", ruby.class_object())?;
    class.define_singleton_method("new", function!(RTemplate::new, -1))?;
    class.define_singleton_method("from_json", function!(RTemplate::from_json, -1))?;
    class.define_method("id", method!(RTemplate::id, 0))?;
    class.define_method("annotations", method!(RTemplate::annotations, 0))?;
    class.define_method("with_id", method!(RTemplate::with_id, 1))?;
    class.define_method("effect", method!(RTemplate::effect, 0))?;
    class.define_method("permit?", method!(RTemplate::is_permit, 0))?;
    class.define_method("forbid?", method!(RTemplate::is_forbid, 0))?;
    class.define_method(
        "non_scope_constraint?",
        method!(RTemplate::has_non_scope_constraint, 0),
    )?;
    class.define_method(
        "principal_constraint",
        method!(RTemplate::principal_constraint, 0),
    )?;

    Ok(())
}
