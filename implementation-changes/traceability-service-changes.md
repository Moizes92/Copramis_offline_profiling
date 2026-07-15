# Traceability — BBT Sync Endpoint

## New endpoint

`GET /backoffice/api/v1/growers/bbt-sync`

No request parameters. The authenticated user is resolved from the security context (`X-User-Id` header).

## Flow

1. `CurrentUserContextService.getRequiredUserId()` extracts the BBT user's UUID
2. `UserLocationAssignmentReplica` (table: `user_location_assignment_replica`) is queried by userId — this table is populated via Debezium CDC from user-service location assignments
3. If no record exists → the user is staff, not BBT → returns empty list with a warning log
4. If record exists → `wardIds` list is extracted
5. Delegates to the existing `findByWardIds()` which runs a native PostgreSQL jsonb query:
   - Explodes `grower_replica.farm` (jsonb array) with `jsonb_array_elements`
   - Filters by `elem->'location'->'ward'->>'id'` matching any of the user's ward IDs
   - Re-aggregates matching farms with `jsonb_agg`
   - Returns `GrowerResponse` DTO with farm as `JsonNode`

## Response format

```json
{
  "success": true,
  "data": [
    {
      "id": "uuid",
      "growerName": "...",
      "email": "...",
      "phone": "...",
      "certificateId": "...",
      "certificateStatus": "...",
      "farm": [ ... filtered farms ... ]
    }
  ],
  "message": "Success"
}
```

Same format as `GET /backoffice/api/v1/growers/by-wards?wardIds=...`.
