use cedar_policy::{EntityUid, Request, Schema};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    Error, Module, Object, RHash, RModule, Ruby, Value,
};
use std::convert::Into;

use crate::{
    context::ContextWrapper,
    entity_uid::{to_euid_value, EntityUidWrapper},
    error::{self, REQUEST_VALIDATION_ERROR},
    schema::RSchema,
};

#[magnus::wrap(class = "CedarPolicy::Request")]
pub struct RRequest(Request);

impl RRequest {
    // The context is parsed after the action, since the schema declares a context per action.
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Self, Error> {
        let args = scan_args::<
            (
                EntityUidWrapper,
                EntityUidWrapper,
                EntityUidWrapper,
                ContextWrapper,
            ),
            (),
            (),
            (),
            RHash,
            (),
        >(args)?;
        let (principal, action, resource, context) = args.required;
        let kwargs =
            get_kwargs::<_, (), (Option<Option<&RSchema>>,), ()>(args.keywords, &[], &["schema"])?;
        let schema: Option<&Schema> = kwargs.optional.0.flatten().map(Into::into);

        let action: EntityUid = action.into();
        let context = context.parse(ruby, schema.map(|schema| (schema, &action)))?;
        Request::new(principal.into(), action, resource.into(), context, schema)
            .map(Self)
            .map_err(|e| Error::new(ruby.get_inner(&REQUEST_VALIDATION_ERROR), error::message(e)))
    }

    fn principal(&self) -> Option<Value> {
        self.0.principal().map(&to_euid_value)
    }

    fn action(&self) -> Option<Value> {
        self.0.action().map(&to_euid_value)
    }

    fn resource(&self) -> Option<Value> {
        self.0.resource().map(&to_euid_value)
    }
}

impl<'a> From<&'a RRequest> for &'a Request {
    fn from(request: &'a RRequest) -> Self {
        &request.0
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("Request", ruby.class_object())?;
    class.define_singleton_method("new", function!(RRequest::new, -1))?;
    class.define_method("principal", method!(RRequest::principal, 0))?;
    class.define_method("action", method!(RRequest::action, 0))?;
    class.define_method("resource", method!(RRequest::resource, 0))?;

    Ok(())
}
