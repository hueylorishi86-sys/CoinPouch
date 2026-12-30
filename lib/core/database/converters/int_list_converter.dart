import 'dart:convert';

import 'package:drift/drift.dart';

/// Persists a `List<int>` (e.g. `[3, 1, 0]`) as a JSON array text column.
final class IntListJsonConverter extends TypeConverter<List<int>, String> {
  const IntListJsonConverter();

  @override
  List<int> fromSql(String fromDb) {
    final decoded = jsonDecode(fromDb);
    if (decoded is! List<Object?>) {
      throw FormatException('Expected JSON integer array, got: $fromDb');
    }
    return decoded
        .map((Object? item) {
          if (item is int) return item;
          if (item is num) return item.toInt();
          throw FormatException('Expected integer element in JSON array: $item');
        })
        .toList(growable: false);
  }

  @override
  String toSql(List<int> value) => jsonEncode(value);
}
