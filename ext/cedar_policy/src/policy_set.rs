use std::{
    cell::{Ref, RefCell},
    str::FromStr,
};

use cedar_policy::{ParseErrors, PolicyId, PolicySet};
use magnus::{function, method, scan_args::scan_args, Error, Module, Object, RModule, Ruby, Value};

use crate::{error::PARSE_ERROR, policy::RPolicy};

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

    fn policy_ids(&self) -> Vec<String> {
        self.0
            .borrow()
            .policies()
            .map(|policy| {
                // Try to get the @id annotation first, fall back to auto-generated ID
                policy
                    .annotation("id")
                    .map(|s| s.to_string())
                    .unwrap_or_else(|| policy.id().to_string())
            })
            .collect()
    }

    fn policy(&self, id: String) -> Option<RPolicy> {
        self.0
            .borrow()
            .policy(&PolicyId::new(id))
            .map(RPolicy::from)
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
    class.define_method("empty?", method!(RPolicySet::is_empty, 0))?;
    class.define_method("policy_ids", method!(RPolicySet::policy_ids, 0))?;
    class.define_method("policy", method!(RPolicySet::policy, 1))?;
    class.define_method("[]", method!(RPolicySet::policy, 1))?;

    Ok(())
}
