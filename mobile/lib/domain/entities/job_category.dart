/// Fixed set of backend `JobCategory` enum values, kept in sync manually.
/// Deliberately a plain String list, not a Dart enum — mirrors how
/// Job.status is a raw String rather than a typed enum in this codebase.
const List<String> jobCategories = [
  'PLUMBING',
  'ELECTRICAL',
  'CLEANING',
  'CARPENTRY',
  'PAINTING',
  'MOVING',
  'GARDENING',
  'APPLIANCE_REPAIR',
  'OTHER',
];
