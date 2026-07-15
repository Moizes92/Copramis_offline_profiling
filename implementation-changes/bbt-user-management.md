# BBT User Management

## Overview

BBT (field-based backoffice staff) users are managed in **user-service** and propagated to traceability & certification via Debezium CDC automatically.

Users now have a `user_type` field to distinguish categories:

| UserType | Description |
|----------|-------------|
| `STAFF` | Regular backoffice office workers |
| `BBT` | Field-based backoffice staff (assigned to zone/council/wards) |
| `WAREHOUSE_OPERATOR` | Portal users with warehouse access scope |
| `PORTAL_USER` | Regular portal users (farmers, aggregators, etc.) |

---

## Step 1: Create User

**Endpoint:** `POST /backoffice/api/v1/users`

Add `user_type` to the existing creation payload:

```json
{
  "firstName": "John",
  "lastName": "Doe",
  "email": "john@example.com",
  "phone": "255712345678",
  "userType": "BBT",
  "orgUnitId": "uuid-org-unit",
  "officeId": "uuid-office",
  "positionId": "uuid-position",
  "sex": "MALE",
  "ageGroup": "EARLY_MIDDLE_ADULTHOOD",
  "identityType": "NIN",
  "identityValue": "123456789"
}
```

**Response:**
```json
{
  "id": "uuid-new-user",
  "firstName": "John",
  "lastName": "Doe",
  "userType": "BBT",
  ...
}
```

**Note for warehouse operators:** When creating via `POST /backoffice/api/v1/portal-users/warehouse-operators`, `userType` is auto-set to `WAREHOUSE_OPERATOR` — no need to include it in the request body.

---

## Step 2: Assign Locations (BBT only)

**Endpoint:** `POST /backoffice/api/v1/users/{userId}/location-assignments`

Create a new set of location assignments. Replaces any existing assignments for this user.

```json
{
  "zoneId": "uuid-zone",
  "councilId": "uuid-council",
  "wardIds": ["uuid-ward-1", "uuid-ward-2", "uuid-ward-3"]
}
```

**Response:**
```json
{
  "userId": "uuid",
  "zone": { "id": "uuid", "name": "Southern Highlands Zone", "level": "ZONE" },
  "council": { "id": "uuid", "name": "Moshi DC", "level": "COUNCIL" },
  "wards": [
    { "id": "uuid", "name": "Kisangesangeni", "level": "WARD" },
    { "id": "uuid", "name": "Rau River", "level": "WARD" }
  ],
  "totalWards": 2
}
```

---

## Other Location Assignment Endpoints

### Get assignments
```
GET /backoffice/api/v1/users/{userId}/location-assignments
```
Returns the same response shape as POST.

### Update (full replace)
```
PUT /backoffice/api/v1/users/{userId}/location-assignments
```
Same request/response as POST. Deletes all existing assignments and creates the new set.

### Remove all assignments
```
DELETE /backoffice/api/v1/users/{userId}/location-assignments
```
Returns `204 No Content`.

---

## Location Selection Flow (Frontend)

The location hierarchy is available via admin-service:

1. **Load zones:** `GET /api/v1/location/zones`
2. **Load councils by zone:** `GET /api/v1/location/councils/{zoneId}` *(if available) or* filter client-side from all councils
3. **Load wards by council:** `GET /api/v1/location/wards/{councilId}` *(if available)*

The frontend submits UUIDs. The backend resolves names automatically.

---

## Edit Flow

### Update user type
```
PUT /backoffice/api/v1/users/{id}
{ "userType": "BBT" }
```

### Replace locations
```
PUT /backoffice/api/v1/users/{userId}/location-assignments
{ "zoneId": "...", "councilId": "...", "wardIds": ["..."] }
```

---

## What Arrives in Traceability & Certification

Traceability and certification receive everything via CDC — no extra API calls needed:

**`user_replica` / `users` table now includes:** `user_type` column (e.g. `"BBT"`, `"WAREHOUSE_OPERATOR"`)

**`user_location_assignment_replica` table contains:**
| Column | Content |
|--------|---------|
| `user_id` | User UUID |
| `zone_id`, `zone_name` | Zone UUID + name |
| `council_id`, `council_name` | Council UUID + name |
| `ward_id`, `ward_name` | Ward UUID + name |
