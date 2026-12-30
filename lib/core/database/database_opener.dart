import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

/// Async callback returning a 64-char hex-encoded 256-bit SQLCipher key.
typedef DatabaseHexKeyProvider = Future<String> Function();

/// Async callback returning the absolute filesystem path for the SQLite DB.
typedef DatabasePathProvider = Future<String> Function();

const String defaultDatabaseFilename = 'leakguard_v1.db';
const String defaultDatabaseKeyStorageName = 'leakguard_sqlcipher_key_v1';

final RegExp _hexKey256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');

/// Generates a cryptographically secure 256-bit key as 64 lowercase hex chars.
String generateRandomHexKey256() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 32; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Reads or creates the 256-bit SQLCipher key in platform secure storage
/// (Android Keystore / iOS Keychain).
Future<String> defaultSecureHexKeyProvider({
  FlutterSecureStorage? storage,
}) async {
  final secureStorage = storage ?? const FlutterSecureStorage();
  final existing = await secureStorage.read(key: defaultDatabaseKeyStorageName);
  if (existing != null && _hexKey256Pattern.hasMatch(existing)) {
    return existing;
  }
  final generated = generateRandomHexKey256();
  await secureStorage.write(
    key: defaultDatabaseKeyStorageName,
    value: generated,
  );
  return generated;
}

/// Default app-private encrypted database file location.
Future<String> defaultDatabasePathProvider() async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, defaultDatabaseFilename);
}

/// Applies mandatory SQLCipher v4 pragmas BEFORE any Drift SQL executes.
///
/// Order per `docs/DOMAIN_CONTRACTS.md` R-07 & §2.5:
/// 1. `PRAGMA key = "x'<hexKey256>'";`
/// 2. `PRAGMA cipher_compatibility = 4;`
/// 3. `PRAGMA foreign_keys = ON;`
void configureSqlCipherRawDb(Database rawDb, String hexKey256) {
  if (!_hexKey256Pattern.hasMatch(hexKey256)) {
    throw ArgumentError(
      'SQLCipher key must be a 64-character hex string (256 bits).',
    );
  }
  rawDb.execute("PRAGMA key = \"x'$hexKey256'\";");
  rawDb.execute('PRAGMA cipher_compatibility = 4;');
  rawDb.execute('PRAGMA foreign_keys = ON;');
}

/// Production SQLCipher v4 opener running on a background isolate.
QueryExecutor openEncryptedQueryExecutor({
  DatabaseHexKeyProvider? keyProvider,
  DatabasePathProvider? pathProvider,
}) {
  return LazyDatabase(() async {
    final resolvePath = pathProvider ?? defaultDatabasePathProvider;
    final resolveKey = keyProvider ?? defaultSecureHexKeyProvider;
    final dbPath = await resolvePath();
    final hexKey = await resolveKey();
    final file = File(dbPath);
    if (!file.parent.existsSync()) {
      await file.parent.create(recursive: true);
    }
    return NativeDatabase.createInBackground(
      file,
      setup: (Database rawDb) => configureSqlCipherRawDb(rawDb, hexKey),
    );
  });
}

/// Direct SQLCipher v4 opener for explicit file path + key (used by backup
/// restore verification and encrypted DB integration tests).
QueryExecutor openEncryptedQueryExecutorAtPath(
  String filePath,
  String hexKey256,
) {
  final file = File(filePath);
  return NativeDatabase(
    file,
    setup: (Database rawDb) => configureSqlCipherRawDb(rawDb, hexKey256),
  );
}

/// Ephemeral in-memory SQLite/SQLCipher executor for deterministic unit tests.
QueryExecutor openInMemoryQueryExecutor() {
  return NativeDatabase.memory(
    setup: (Database rawDb) {
      rawDb.execute('PRAGMA foreign_keys = ON;');
    },
  );
}
