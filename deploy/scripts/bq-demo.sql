-- Satellite audit demo. Always Free ~1 TB query/month; this query is partition-friendly.
SELECT event_id, object_name, received_at
FROM events
WHERE received_at >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY)
LIMIT 20;
