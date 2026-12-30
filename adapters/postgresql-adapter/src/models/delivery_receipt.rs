use chrono::{DateTime, Utc};
use sqlx::prelude::FromRow;
use whisper_core::{
    entities::delivery_receipt::DeliveryReceipt,
    values_object::shared_secret::secret_expiration::SecretExpiration,
};

use super::ModelConversionError;

#[derive(Debug, FromRow)]
pub struct PostgreSQLDeliveryReceipt {
    pub status_token: String,
    pub secret_id: String,
    pub expiration: DateTime<Utc>,
    pub opened_at: Option<DateTime<Utc>>,
}

impl TryFrom<PostgreSQLDeliveryReceipt> for DeliveryReceipt {
    type Error = ModelConversionError;

    fn try_from(pg: PostgreSQLDeliveryReceipt) -> Result<Self, Self::Error> {
        Ok(DeliveryReceipt::new(
            pg.status_token.parse()?,
            pg.secret_id.parse()?,
            SecretExpiration::from_datetime(pg.expiration),
            pg.opened_at,
        ))
    }
}
