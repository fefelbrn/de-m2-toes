-- One row per event: at-least-once delivery can land an event twice, the first offset read wins.
select
    event_id,
    event_type,
    schema_version,
    timestamp(event_time) as event_at,
    timestamp(emitted_at) as emitted_at,
    session_id,
    buyer_id,
    p_id,
    qty,
    price,
    order_id,
    payment_method,
    amount,
    currency,
    safe.parse_json(items) as items,
    kafka_partition,
    kafka_offset,
    emitted_date
from {{ source('bronze', 'clickstream') }}
qualify row_number() over (partition by event_id order by kafka_partition, kafka_offset) = 1
