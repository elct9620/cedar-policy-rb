use std::collections::BTreeMap;

use cedar_policy::{Policy, PolicyId};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    Error, Module, Object, RHash, Ruby, Value,
};

use crate::{error::PARSE_ERROR, CEDAR_POLICY};

#[magnus::wrap(class = "CedarPolicy::Policy")]
pub struct RPolicy(Policy);

impl RPolicy {
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<(String,), (), (), (), RHash, ()>(args)?;
        let (source,) = args.required;
        let kwargs =
            get_kwargs::<_, (), (Option<Option<String>>,), ()>(args.keywords, &[], &["id"])?;
        let id = kwargs.optional.0.flatten().map(PolicyId::new);

        Policy::parse(id, source)
            .map(Self)
            .map_err(|e| Error::new(ruby.get_inner(&PARSE_ERROR), e.to_string()))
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
    class.define_method("id", method!(RPolicy::id, 0))?;
    class.define_method("annotations", method!(RPolicy::annotations, 0))?;
    class.define_method("with_id", method!(RPolicy::with_id, 1))?;

    Ok(())
}
