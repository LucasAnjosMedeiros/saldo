import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:postgres/postgres.dart';

import 'paths.dart';
import 'sql_utils.dart';

class PgConfig {
  const PgConfig({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
  });

  final String host;
  final int port;
  final String database;
  final String username;
  final String password;

  Endpoint get endpoint => Endpoint(
    host: host,
    port: port,
    database: database,
    username: username,
    password: password,
  );

  Map<String, Object?> toMap() => {
    'host': host,
    'port': port,
    'dbname': database,
    'user': username,
    'password': password,
  };

  factory PgConfig.fromMap(Map<String, dynamic> map) => PgConfig(
    host: map['host'] as String,
    port: (map['port'] as num).toInt(),
    database: map['dbname'] as String,
    username: map['user'] as String,
    password: map['password'] as String,
  );
}

PgConfig readConfig() {
  final contents = configFile.readAsStringSync().replaceFirst('\uFEFF', '');
  final decoded = jsonDecode(contents);
  if (decoded is! Map) {
    throw const FormatException('Configuração do PostgreSQL inválida.');
  }
  return PgConfig.fromMap(decoded.cast<String, dynamic>());
}

Future<void> configure() async {
  final file = configFile;
  if (file.existsSync()) {
    final settings = readConfig();
    final connection = await Connection.open(
      settings.endpoint,
      settings: const ConnectionSettings(
        sslMode: SslMode.disable,
        connectTimeout: Duration(seconds: 4),
      ),
    );
    await connection.close();
    stdout.writeln('Conexão do Saldo já configurada.');
    return;
  }

  final password = _readPassword(
    'Senha do usuário postgres do pgAdmin (digite e pressione Enter): ',
  );
  final username = 'saldo_app_${_randomHex(4)}';
  final generated = _randomToken(32);
  final settings = PgConfig(
    host: '127.0.0.1',
    port: 5432,
    database: 'postgres',
    username: username,
    password: generated,
  );

  final admin = await Connection.open(
    Endpoint(
      host: '127.0.0.1',
      port: 5432,
      database: 'postgres',
      username: 'postgres',
      password: password,
    ),
    settings: const ConnectionSettings(
      sslMode: SslMode.disable,
      connectTimeout: Duration(seconds: 5),
    ),
  );

  try {
    await admin.runTx((tx) async {
      final schemaResult = await tx.execute(
        r"SELECT to_regnamespace('saldo')",
      );
      final schemaExists = schemaResult.first[0] != null;

      if (schemaExists) {
        for (final table in const ['entries', 'budgets', 'goals']) {
          final result = await tx.execute(
            r'SELECT to_regclass($1)',
            parameters: ['saldo.$table'],
          );
          if (result.first[0] == null) {
            throw StateError(
              'O esquema saldo está incompleto. Confira as tabelas no pgAdmin.',
            );
          }
        }
      }

      final roleResult = await tx.execute(
        r'SELECT 1 FROM pg_roles WHERE rolname = $1',
        parameters: [username],
      );
      if (roleResult.isNotEmpty) {
        await tx.execute(
          'ALTER ROLE ${sqlIdentifier(username)} WITH LOGIN PASSWORD '
          '${sqlLiteral(generated)}',
        );
      } else {
        await tx.execute(
          'CREATE ROLE ${sqlIdentifier(username)} LOGIN PASSWORD '
          '${sqlLiteral(generated)}',
        );
      }

      if (!schemaExists) {
        await tx.execute('CREATE SCHEMA saldo');
        await tx.execute('SET LOCAL search_path TO saldo');
        for (final statement in splitStatements(schemaFile.readAsStringSync())) {
          await tx.execute(statement);
        }
      }

      await tx.execute(
        'GRANT USAGE ON SCHEMA saldo TO ${sqlIdentifier(username)}',
      );
      await tx.execute(
        'GRANT SELECT, INSERT, UPDATE, DELETE ON '
        'saldo.entries, saldo.budgets, saldo.goals TO '
        '${sqlIdentifier(username)}',
      );
    });
  } catch (_) {
    await admin.close(force: true);
    rethrow;
  }

  await admin.close();
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(jsonEncode(settings.toMap()));
  stdout.writeln('Pronto. No pgAdmin abra postgres > Schemas > saldo > Tables.');
}

String _readPassword(String prompt) {
  final environmentPassword = Platform.environment['PGPASSWORD'];
  if (environmentPassword != null && environmentPassword.isNotEmpty) {
    return environmentPassword;
  }
  stdout.write(prompt);
  final line = stdin.readLineSync();
  stdout.writeln();
  if (line == null) {
    throw StateError('Senha não informada.');
  }
  return line;
}

String _randomHex(int bytes) {
  final random = Random.secure();
  return List.generate(
    bytes,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String _randomToken(int length) {
  const characters =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  final random = Random.secure();
  return List.generate(
    length,
    (_) => characters[random.nextInt(characters.length)],
  ).join();
}

Future<void> main() async {
  try {
    await configure();
  } catch (error) {
    stdout.writeln('Configuração interrompida: $error');
    stdin.readLineSync();
    exitCode = 1;
  }
}
