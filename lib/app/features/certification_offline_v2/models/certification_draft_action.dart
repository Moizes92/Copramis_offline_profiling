/// Network actions offered by an application's three-dot menu.
/// Editing a rejected registration remains a separate form action.
String? certificationDraftSyncActionLabel(String status) => switch (status) {
  'READY_TO_SYNC' => 'Upload',
  'RETRY' || 'UPLOAD_BLOCKED' => 'Retry upload',
  'AWAITING_CONFIRMATION' => 'Retry confirmation',
  'PENDING' ||
  'CLASSIFIED' ||
  'WAITING_FOR_ACCOUNT' ||
  'FAILED' => 'Check status',
  _ => null,
};
