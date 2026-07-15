# Certification — Frontend-facing changes

## Staff/BBT registration fields

### Applicant & Application entities

| Field | Type | Location | Purpose |
|-------|------|----------|---------|
| `is_staff_registration` | `boolean` | `reg_application_entities`, `reg_sub_applications` | `true` when the record was created by a staff/BBT user |

Registration officer ID was removed — `created_by` already identifies who created the record.

### DTOs

#### ApplicantRequestDto (create/update applicant)
```json
{
  "entityType": "INDIVIDUAL|COMPANY",
  "name": "...",
  "bussinessName": "...",
  "createdBy": "uuid",
  "ownerId": "uuid",
  "location": { "region": { "id": "uuid", "name": "..." }, ... },
  "tinNumber": "...",
  "brelaNumber": "...",
  "asRegistrationAgent": false,
  "agentApplicantId": null,
  "staffRegistration": true,
  "applicantDocuments": [ ... ]
}
```

- `staffRegistration` — set to `true` for staff/BBT-created applicants
- `asRegistrationAgent` / `agentApplicantId` — used for agent-created applicants (mutually exclusive with staffRegistration)

#### ApplicationCreateDto (create application)
```json
{
  "applicantId": "uuid",
  "serviceFields": [ ... ],
  "applyAsAgent": false,
  "staffRegistration": true,
  "createdBy": "uuid"
}
```

#### ApplicantDto / ApplicationDto / FrontendApplicationDto
All include `staffRegistration: boolean` in the response. No `registrationOfficer` object.

#### SimplifiedApplicantDto
Includes `staffRegistration: boolean`.

---

## Staff/BBT offline sync & upload

Base URL: `/backoffice/api/v1/offline`

No userId/certificateId in URLs — the user is resolved from the security context (`X-User-Id` header).

### Sync endpoints (download reference data)

| Method | Path | Returns |
|--------|------|---------|
| GET | `/sync/locations` | Ward hierarchy + villages for the user's assigned wards |
| GET | `/sync/required-documents` | All required documents (individual + company) |
| GET | `/sync/service` | Service + required fields assigned to the user's operation |
| GET | `/sync/crops` | Crops configured for the user's operation |

### Upload endpoints

| Method | Path | Purpose |
|--------|------|---------|
| POST | `/upload/applications` | Submit a batch of offline applications; returns `sessionId` |
| GET | `/upload/session-status/{sessionId}` | Poll processing status |

### Upload flow

1. POST `/upload/applications` with `List<ApplicationUploadDTO>` → returns `{ sessionId, totalReceived, message }`
2. Processing happens asynchronously after the transaction commits
3. Frontend polls `GET /upload/session-status/{sessionId}` until status is `COMPLETED`, `PARTIAL_SUCCESS`, or `FAILED`

### Session status response

```json
{
  "sessionId": "uuid",
  "status": "PENDING|IN_PROGRESS|COMPLETED|PARTIAL_SUCCESS|FAILED",
  "startTime": "...",
  "endTime": "...",
  "totalReceived": 10,
  "successCount": 8,
  "errorCount": 2,
  "successfulUploads": [ ... ],
  "failedUploads": [ ... ],
  "message": "..."
}
```

---

## Validation rules

### ApplicantCoreService.createApplicant()

Three registration modes are mutually exclusive:

| Mode | Trigger | ownerId | Validation |
|------|---------|---------|------------|
| **Self** | Default (no flags) | Set to `createdBy` | None |
| **Agent** | `asRegistrationAgent = true` | From request (must differ from createdBy) | Agent must have active assignment with owner (online only) |
| **Staff/BBT** | `staffRegistration = true` | Set to `createdBy` | User must exist in `Users` table with `userType = STAFF` or `BBT` |

---

## Operation types

```java
AGENT  → Certificate-based field agents (portal mobile)
STAFF  → Internal staff users (backoffice mobile)
BBT    → Border/branch team users (backoffice mobile)
```

Stored in `offline_operations.operation_type`. Used to distinguish which kind of user performs an offline operation, with different entities and lookup strategies:
- AGENT → `OfflineAgent` (lookup by `certificateId`)
- STAFF/BBT → `OperationStaff` (lookup by `userId`)
