use std::collections::BTreeMap;

use cedar_policy::Policy;
use magnus::{method, Error, Module, Ruby};

use crate::CEDAR_POLICY;

#[magnus::wrap(class = "CedarPolicy::Policy")]
pub struct RPolicy(Policy);

impl RPolicy {
    fn id(&self) -> String {
        self.0.id().to_string()
    }

    fn annotations(&self) -> BTreeMap<String, String> {
        self.0
            .annotations()
            .map(|(key, value)| (key.to_string(), value.to_string()))
            .collect()
    }
}

impl From<&Policy> for RPolicy {
    fn from(policy: &Policy) -> Self {
        RPolicy(policy.clone())
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    let class = module.define_class("Policy", ruby.class_object())?;
    class.define_method("id", method!(RPolicy::id, 0))?;
    class.define_method("annotations", method!(RPolicy::annotations, 0))?;

    Ok(())
}
