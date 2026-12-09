use std::{
    cell::{Ref, RefCell},
    collections::HashMap,
    str::FromStr,
};

use cedar_policy::{ParseErrors, PolicyId, PolicySet, SlotId};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    typed_data::Obj,
    value::ReprValue,
    Error, Module, Object, RArray, RHash, RModule, Ruby, Value,
};

use crate::{
    entity_uid::EntityUidWrapper,
    error::{PARSE_ERROR, POLICY_SET_ERROR},
    policy::RPolicy,
    template::RTemplate,
};

#[magnus::wrap(class = "CedarPolicy::PolicySet")]
pub struct RPolicySet(RefCell<PolicySet>);

impl RPolicySet {
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(), _, (), (), (), ()>(args)?;
        let (policy,): (Option<String>,) = args.optional;

        match policy {
            Some(policy) => Self::from_str(&policy)
                .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string())),
            None => Ok(Self(RefCell::new(PolicySet::new()))),
        }
    }

    fn from_json(ruby: &Ruby, json: String) -> Result<Self, Error> {
        PolicySet::from_json_str(json)
            .map(|set| Self(RefCell::new(set)))
            .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string()))
    }

    pub fn borrow(&self) -> Ref<'_, PolicySet> {
        self.0.borrow()
    }

    fn is_empty(&self) -> bool {
        self.0.borrow().is_empty()
    }

    /// Walks the IDs present when it starts and copies each policy only as it yields, so
    /// `first` or `find` stop early, and the block may change the set: a policy removed
    /// meanwhile is skipped, and one added is not visited.
    fn each(ruby: &Ruby, rb_self: Obj<Self>) -> Result<Value, Error> {
        if !ruby.block_given() {
            return Ok(rb_self.enumeratorize("each", ()).as_value());
        }

        let ids: Vec<PolicyId> = rb_self
            .0
            .borrow()
            .policies()
            .map(|policy| policy.id().clone())
            .collect();
        for id in ids {
            let policy = rb_self.0.borrow().policy(&id).map(RPolicy::from);
            if let Some(policy) = policy {
                ruby.yield_value::<RPolicy, Value>(policy)?;
            }
        }
        Ok(rb_self.as_value())
    }

    fn add(ruby: &Ruby, rb_self: Obj<Self>, policy: &RPolicy) -> Result<Obj<Self>, Error> {
        rb_self.check_frozen()?;
        rb_self
            .0
            .borrow_mut()
            .add(policy.into())
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))?;
        Ok(rb_self)
    }

    fn remove(ruby: &Ruby, rb_self: Obj<Self>, id: String) -> Result<RPolicy, Error> {
        rb_self.check_frozen()?;
        rb_self
            .0
            .borrow_mut()
            .remove_static(PolicyId::new(id))
            .map(RPolicy::from)
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))
    }

    fn policy(&self, id: String) -> Option<RPolicy> {
        self.0
            .borrow()
            .policy(&PolicyId::new(id))
            .map(RPolicy::from)
    }

    fn add_template(
        ruby: &Ruby,
        rb_self: Obj<Self>,
        template: &RTemplate,
    ) -> Result<Obj<Self>, Error> {
        rb_self.check_frozen()?;
        rb_self
            .0
            .borrow_mut()
            .add_template(template.into())
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))?;
        Ok(rb_self)
    }

    fn link(ruby: &Ruby, rb_self: Obj<Self>, args: &[Value]) -> Result<Obj<Self>, Error> {
        rb_self.check_frozen()?;
        let args = scan_args::<(String, String), (), (), (), RHash, ()>(args)?;
        let (template_id, new_id) = args.required;
        let kwargs = get_kwargs::<
            _,
            (),
            (
                Option<Option<EntityUidWrapper>>,
                Option<Option<EntityUidWrapper>>,
            ),
            (),
        >(args.keywords, &[], &["principal", "resource"])?;
        let (principal, resource) = kwargs.optional;
        let slots: HashMap<SlotId, _> = [
            principal
                .flatten()
                .map(|uid| (SlotId::principal(), uid.into())),
            resource
                .flatten()
                .map(|uid| (SlotId::resource(), uid.into())),
        ]
        .into_iter()
        .flatten()
        .collect();

        rb_self
            .0
            .borrow_mut()
            .link(PolicyId::new(template_id), PolicyId::new(new_id), slots)
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))?;
        Ok(rb_self)
    }

    fn unlink(ruby: &Ruby, rb_self: Obj<Self>, id: String) -> Result<RPolicy, Error> {
        rb_self.check_frozen()?;
        rb_self
            .0
            .borrow_mut()
            .unlink(PolicyId::new(id))
            .map(RPolicy::from)
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))
    }

    fn remove_template(ruby: &Ruby, rb_self: Obj<Self>, id: String) -> Result<RTemplate, Error> {
        rb_self.check_frozen()?;
        rb_self
            .0
            .borrow_mut()
            .remove_template(PolicyId::new(id))
            .map(RTemplate::from)
            .map_err(|e| Error::new(ruby.get_inner(&POLICY_SET_ERROR), e.to_string()))
    }

    fn templates(ruby: &Ruby, rb_self: &Self) -> RArray {
        let templates: Vec<RTemplate> = rb_self
            .0
            .borrow()
            .templates()
            .map(RTemplate::from)
            .collect();
        ruby.ary_from_iter(templates)
    }

    fn template(&self, id: String) -> Option<RTemplate> {
        self.0
            .borrow()
            .template(&PolicyId::new(id))
            .map(RTemplate::from)
    }
}

impl FromStr for RPolicySet {
    type Err = ParseErrors;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        Ok(Self(RefCell::new(PolicySet::from_str(s)?)))
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("PolicySet", ruby.class_object())?;
    class.define_singleton_method("new", function!(RPolicySet::new, -1))?;
    class.define_singleton_method("from_json", function!(RPolicySet::from_json, 1))?;
    class.include_module(ruby.module_enumerable())?;
    class.define_method("each", method!(RPolicySet::each, 0))?;
    class.define_method("add", method!(RPolicySet::add, 1))?;
    class.define_method("remove", method!(RPolicySet::remove, 1))?;
    class.define_method("empty?", method!(RPolicySet::is_empty, 0))?;
    class.define_method("policy", method!(RPolicySet::policy, 1))?;
    class.define_method("[]", method!(RPolicySet::policy, 1))?;
    class.define_method("add_template", method!(RPolicySet::add_template, 1))?;
    class.define_method("remove_template", method!(RPolicySet::remove_template, 1))?;
    class.define_method("templates", method!(RPolicySet::templates, 0))?;
    class.define_method("template", method!(RPolicySet::template, 1))?;
    class.define_method("link", method!(RPolicySet::link, -1))?;
    class.define_method("unlink", method!(RPolicySet::unlink, 1))?;

    Ok(())
}
