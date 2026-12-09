use cedar_policy::{Authorizer, Decision};
use magnus::{function, method, Error, Module, Object, RModule, Ruby};

use crate::{
    entities::EntitiesWrapper, policy_set::RPolicySet, request::RRequest, response::RResponse,
    stack::with_cedar_stack,
};

#[magnus::wrap(class = "CedarPolicy::Authorizer")]
pub struct RAuthorizer(Authorizer);

impl RAuthorizer {
    fn new() -> Self {
        RAuthorizer(Authorizer::new())
    }

    fn is_authorized(
        &self,
        request: &RRequest,
        policy: &RPolicySet,
        entities: EntitiesWrapper,
    ) -> bool {
        let (policy, entities) = (policy.borrow(), entities.into());
        let response =
            with_cedar_stack(|| self.0.is_authorized(request.into(), &policy, &entities));
        response.decision() == Decision::Allow
    }

    fn authorize(
        &self,
        request: &RRequest,
        policy: &RPolicySet,
        entities: EntitiesWrapper,
    ) -> RResponse {
        let (policy, entities) = (policy.borrow(), entities.into());
        with_cedar_stack(|| self.0.is_authorized(request.into(), &policy, &entities)).into()
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("Authorizer", ruby.class_object())?;
    class.define_singleton_method("new", function!(RAuthorizer::new, 0))?;
    class.define_method("authorize", method!(RAuthorizer::authorize, 3))?;
    class.define_method("authorized?", method!(RAuthorizer::is_authorized, 3))?;
    Ok(())
}
