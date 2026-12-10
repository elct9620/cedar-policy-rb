use std::collections::BTreeMap;

use cedar_policy::{Effect, Policy, PolicyId, PrincipalConstraint};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    value::ReprValue,
    Error, Module, Object, RArray, RClass, RHash, Ruby, Symbol, Value,
};

use crate::{entity_uid::to_euid_value, error::PARSE_ERROR, CEDAR_POLICY};

#[magnus::wrap(class = "CedarPolicy::Policy")]
pub struct RPolicy(Policy);

impl RPolicy {
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(String,), (), (), (), RHash, ()>(args)?;
        let (source,) = args.required;
        let id = Self::id_keyword(args.keywords)?;

        Policy::parse(id, source)
            .map(Self)
            .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string()))
    }

    fn from_json(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(String,), (), (), (), RHash, ()>(args)?;
        let (json,) = args.required;
        let id = Self::id_keyword(args.keywords)?;

        serde_json::from_str(&json)
            .map_err(|e| e.to_string())
            .and_then(|json| Policy::from_json(id, json).map_err(|e| e.to_string()))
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

    fn template_id(&self) -> Option<String> {
        self.0.template_id().map(ToString::to_string)
    }

    /// The slots keyed as `PolicySet#link` takes them, so the links can be linked again.
    /// Each key is the slot's name without its `?`, and the slots follow Cedar's order.
    fn template_links(ruby: &Ruby, rb_self: &Self) -> Result<Option<RHash>, Error> {
        let Some(links) = rb_self.0.template_links() else {
            return Ok(None);
        };
        let hash = ruby.hash_new();
        for (slot, uid) in links.into_iter().collect::<BTreeMap<_, _>>() {
            let name = slot.to_string();
            hash.aset(
                ruby.to_symbol(name.trim_start_matches('?')),
                to_euid_value(&uid),
            )?;
        }
        Ok(Some(hash))
    }

    fn is_static(&self) -> bool {
        self.0.is_static()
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

    fn entity_literals(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.0.entity_literals().iter().map(to_euid_value))
    }

    fn principal_constraint(ruby: &Ruby, rb_self: &Self) -> Result<Value, Error> {
        let (operator, entity_type, entity) = match rb_self.0.principal_constraint() {
            PrincipalConstraint::Any => ("any", None, None),
            PrincipalConstraint::Eq(uid) => ("eq", None, Some(uid)),
            PrincipalConstraint::In(uid) => ("in", None, Some(uid)),
            PrincipalConstraint::Is(type_name) => ("is", Some(type_name), None),
            PrincipalConstraint::IsIn(type_name, uid) => ("is_in", Some(type_name), Some(uid)),
        };
        let class: RClass = ruby
            .get_inner(&CEDAR_POLICY)
            .const_get("PrincipalConstraint")?;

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

impl From<&Policy> for RPolicy {
    fn from(policy: &Policy) -> Self {
        RPolicy(policy.clone())
    }
}

impl From<Policy> for RPolicy {
    fn from(policy: Policy) -> Self {
        RPolicy(policy)
    }
}

impl From<&RPolicy> for Policy {
    fn from(policy: &RPolicy) -> Self {
        policy.0.clone()
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    let class = module.define_class("Policy", ruby.class_object())?;
    class.define_singleton_method("new", function!(RPolicy::new, -1))?;
    class.define_singleton_method("from_json", function!(RPolicy::from_json, -1))?;
    class.define_method("id", method!(RPolicy::id, 0))?;
    class.define_method("annotations", method!(RPolicy::annotations, 0))?;
    class.define_method("with_id", method!(RPolicy::with_id, 1))?;
    class.define_method("template_id", method!(RPolicy::template_id, 0))?;
    class.define_method("template_links", method!(RPolicy::template_links, 0))?;
    class.define_method("static?", method!(RPolicy::is_static, 0))?;
    class.define_method("effect", method!(RPolicy::effect, 0))?;
    class.define_method("permit?", method!(RPolicy::is_permit, 0))?;
    class.define_method("forbid?", method!(RPolicy::is_forbid, 0))?;
    class.define_method(
        "non_scope_constraint?",
        method!(RPolicy::has_non_scope_constraint, 0),
    )?;
    class.define_method("entity_literals", method!(RPolicy::entity_literals, 0))?;
    class.define_method(
        "principal_constraint",
        method!(RPolicy::principal_constraint, 0),
    )?;

    Ok(())
}
