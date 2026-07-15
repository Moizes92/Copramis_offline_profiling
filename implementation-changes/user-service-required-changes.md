# User-service — Required changes

## 1. Backoffice user creation endpoint

The current backoffice user creation endpoint needs to accept the `userType` field so that admins can create users with the correct type.

### Request DTO changes

Add `userType` field (String, max 50 chars):
```json
{
  "firstName": "...",
  "middleName": "...",
  "lastName": "...",
  "email": "...",
  "phone": "...",
  "username": "...",
  "realm": "master",
  "positionId": "uuid",
  "orgUnitId": "uuid",
  "userType": "STAFF"      // ← NEW: STAFF, BBT, AGENT, WAREHOUSE_OPERATOR, etc.
}
```

The `userType` should be:
- Persisted in the `users` table (`user_type` column, VARCHAR)
- Included in the Kafka/CDC event so downstream services (certification, traceability) receive it

### Backoffice user creation flow

1. Admin creates user via backoffice endpoint
2. User-service sets `userType` and persists to DB
3. Debezium captures the change → CDC event sent to Kafka
4. Certification-service `UserCDCListener` receives the event and updates its `Users` replica
5. The user is now available for staff/BBT assignment in certification offline operations

---

## 2. User listing — filter by userType

Both portal and backoffice user listing endpoints should support filtering by `userType`.

### Backoffice user list

Current: `GET /backoffice/api/v1/users?positionId=...&orgUnitId=...&email=...&username=...`

Add optional query param: `userType=STAFF`

Filter users by their type. Useful for admins to find all BBT users, staff users, etc.

### Portal user list

Current: `GET /portal/api/v1/users?positionId=...&orgUnitId=...&email=...&username=...`

Add optional query param: `userType=WAREHOUSE_OPERATOR`

Portal users are in the `copra-portal` realm. Filtering by userType helps the portal show only relevant users (e.g., warehouse operators for warehouse management features).

---

## 3. Location assignments — region field

`UserLocationAssignment` entity now includes `regionId` and `regionName` (between zone and council).

The PUT `/users/{userId}/locations` endpoint accepts:
```json
{
  "regionId": "uuid",
  "wardIds": ["uuid", "uuid", ...]
}
```

The response now includes the denormalized `region` object with `id` and `name`.

### Soft-delete behavior

PUT replaces the user's ward assignments:
- Wards not in the new list → soft-deleted (`is_deleted = true`, `deleted_at` set)
- Wards in the new list → upserted (insert if new, restore if previously deleted)
- No DELETE endpoint exists — only PUT

---

## 4. User types currently in use

| userType | Description | Realm | Can be assigned to offline operation? |
|----------|-------------|-------|---------------------------------------|
| `AGENT` | Field agent | copra-portal | Yes — via OfflineAgent (certificateId) |
| `STAFF` | Internal staff | master | Yes — via OperationStaff (userId) |
| `BBT` | Border/branch team | master | Yes — via OperationStaff (userId) |
| `WAREHOUSE_OPERATOR` | Warehouse user | copra-portal | No |
| (future types) | ... | ... | ... |

Types are stored as VARCHAR (not a DB enum) so new types can be added without migrations.
