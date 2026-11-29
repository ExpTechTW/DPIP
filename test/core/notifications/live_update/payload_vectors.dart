/// The shared vectors (`test/fixtures/live_activity/payload_vectors.json`)
/// for the tests that need a real `lu` value — read from the file the server
/// and the iOS widget test against, never retyped.
library;

import 'dart:convert';
import 'dart:io';

/// The whole file.
final Map<String, dynamic> payloadVectorsFile = jsonDecode(
  File('test/fixtures/live_activity/payload_vectors.json').readAsStringSync(),
) as Map<String, dynamic>;

/// Every vector, in file order.
final List<Map<String, dynamic>> payloadVectors = [
  for (final vector in payloadVectorsFile['vectors'] as List)
    vector as Map<String, dynamic>,
];

/// The `lu` value of the vector named [name], with its event id and its
/// origin replaced when given — the origin is the one field that has to move
/// for a countdown to have something left to count.
String vectorLu(String name, {DateTime? origin, String? eventId}) {
  final vector = payloadVectors.firstWhere((v) => v['name'] == name);
  final fields = (vector['lu'] as String).split('|');
  if (eventId != null) fields[1] = eventId;
  // Prefix (4, with ts) + version, serial, flags: the origin is field 8.
  if (origin != null) fields[7] = '${origin.millisecondsSinceEpoch ~/ 1000}';
  return fields.join('|');
}
