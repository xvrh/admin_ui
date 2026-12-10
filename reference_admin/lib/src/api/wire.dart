import 'package:json_annotation/json_annotation.dart';

/// How a model is written as JSON: its fields by name, a nested model by its
/// own `toJson`, a date in UTC. The shop is never read back from JSON, so
/// there is no `fromJson`, and a getter is written too unless it is marked
/// `@JsonKey(includeToJson: false)`.
const wire = JsonSerializable(
  createFactory: false,
  explicitToJson: true,
  dateTimeUtc: true,
);
