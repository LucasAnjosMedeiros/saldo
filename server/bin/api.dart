import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:postgres/postgres.dart';

import 'configurar.dart';
import 'paths.dart';
import 'sql_utils.dart';

const Map<String, List<String>> _fields = {
  'entries': ['id', 'title', 'category', 'amount_cents', 'date', 'is_income', 'is_paid'],
  'budgets': ['category', 'limit_cents'],
  'goals': ['id', 'title', 'target_cents', 'saved_cents', 'currency', 'deadline'],
};

const Map<String, String> _order = {
  'entries': 'date DESC, id DESC',
  'budgets': 'category',
  'goals': 'lower(title), id',
};

const Set<String> _origins = {'http://localhost:7357', 'http://127.0.0.1:7357'};
const int _maxBytes = 6 * 1024 * 1024;
const int _advisoryLock = 73578765;
const String _badRequestMessage =
    'Confira os campos, as datas e os valores enviados.';
const Map<int, String> _errors = {
  400: _badRequestMessage,
  503: 'PostgreSQL indisponível.',
  500: 'Erro interno.',
};
const ConnectionSettings _connectionSettings = ConnectionSettings(
  sslMode: SslMode.disable,
  connectTimeout: Duration(seconds: 4),
);

final RegExp _datePattern = RegExp(
  r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}(?:\d{3})?Z?',
);

class _BadRequest implements Exception {
  const _BadRequest();
}

late final PgConfig _config;

Future<void> main() async {
  runZonedGuarded(
    () async {
      _config = readConfig();
      final port =
          int.tryParse(Platform.environment['SALDO_API_PORT'] ?? '') ?? 8765;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      logLine('API do Saldo em http://127.0.0.1:$port');
      server.listen(_handleRequest);
    },
    (error, stack) {
      logLine('${error.runtimeType}: $error');
      exitCode = 1;
    },
  );
}

Future<void> _handleRequest(HttpRequest request) async {
  try {
    if (request.method == 'OPTIONS') {
      await _reply(request, _allowed(request) ? 200 : 403, const {});
      return;
    }
    if (request.method != 'POST') {
      await _reply(request, 405, const {'error': 'Método não permitido.'});
      return;
    }
    if (!_allowed(request) || !_isJson(request)) {
      await _reply(request, 403, const {'error': 'Origem ou formato inválido.'});
      return;
    }
    if (request.contentLength > _maxBytes) {
      await _reply(request, 413, const {'error': 'Tamanho de pedido inválido.'});
      return;
    }
    final bytes = <int>[];
    await for (final chunk in request) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) {
        await _reply(
          request,
          413,
          const {'error': 'Tamanho de pedido inválido.'},
        );
        return;
      }
    }
    if (bytes.isEmpty) {
      await _reply(request, 413, const {'error': 'Tamanho de pedido inválido.'});
      return;
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) throw const _BadRequest();
    final data = decoded.cast<String, Object?>();
    final result = await _query(request.uri.pathSegments, data);
    await _reply(request, 200, result);
  } catch (error) {
    final status = _statusFor(error);
    if (status != 400) logLine('${error.runtimeType}: $error');
    try {
      await _reply(request, status, {'error': _errors[status]});
    } catch (_) {
      // A resposta já pode ter sido encerrada.
    }
  }
}

int _statusFor(Object error) {
  if (error is _BadRequest || error is FormatException || error is TypeError) {
    return 400;
  }
  if (error is ServerException) {
    final code = error.code ?? '';
    return code.startsWith('22') || code.startsWith('23') ? 400 : 503;
  }
  return error is PgException || error is SocketException ? 503 : 500;
}

Future<Object?> _query(List<String> route, Map<String, Object?> data) async {
  final connection = await Connection.open(
    _config.endpoint,
    settings: _connectionSettings,
  );
  try {
    final isExport =
        route.length == 2 && route[0] == 'backup' && route[1] == 'export';
    return await connection.runTx(
      (tx) => _dispatch(tx, route, data),
      settings: isExport
          ? TransactionSettings(isolationLevel: IsolationLevel.repeatableRead)
          : null,
    );
  } finally {
    await connection.close(force: true);
  }
}

Future<Object?> _dispatch(
  Session db,
  List<String> route,
  Map<String, Object?> data,
) async {
  if (_same(route, const ['health'])) {
    await db.execute('SELECT 1 FROM saldo.entries LIMIT 0');
    return const {'app': 'saldo', 'database': 'postgresql'};
  }
  if (_same(route, const ['backup', 'export'])) {
    final result = <String, Object?>{
      'app': 'saldo',
      'schemaVersion': 2,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
    for (final table in _fields.keys) {
      final rows = await db.execute(
        'SELECT * FROM saldo.${sqlIdentifier(table)} '
        'ORDER BY ${sqlIdentifier(_fields[table]!.first)}',
      );
      result[table] = [for (final row in rows) row.toColumnMap()];
    }
    return result;
  }
  if (route.length == 2 && _fields.containsKey(route[0]) && route[1] == 'list') {
    final table = route[0];
    final rows = await db.execute(
      'SELECT * FROM saldo.${sqlIdentifier(table)} ORDER BY ${_order[table]}',
    );
    return [for (final row in rows) row.toColumnMap()];
  }

  await db.execute('SELECT pg_advisory_xact_lock($_advisoryLock)');

  if (_same(route, const ['clear'])) {
    await _clear(db);
  } else if (_same(route, const ['backup', 'import']) ||
      _same(route, const ['demo'])) {
    final restore = _same(route, const ['backup', 'import']);
    if (restore && (data['app'] != 'saldo' || data['schemaVersion'] != 2)) {
      throw const _BadRequest();
    }
    for (final table in _fields.keys) {
      if (data[table] is! List) throw const _BadRequest();
    }
    if (restore) await _clear(db);
    for (final table in _fields.keys) {
      for (final row in data[table] as List) {
        if (row is! Map) throw const _BadRequest();
        await _writeRow(
          db,
          table,
          row.cast<String, Object?>(),
          mode: restore ? 'insert' : 'ignore',
        );
      }
    }
  } else if (route.length == 2 && _fields.containsKey(route[0])) {
    final table = route[0];
    final action = route[1];
    final key = _fields[table]!.first;
    if (action == 'save') {
      await _writeRow(db, table, data);
    } else if (action == 'delete') {
      if (!data.containsKey(key)) throw const _BadRequest();
      await db.execute(
        'DELETE FROM saldo.${sqlIdentifier(table)} '
        'WHERE ${sqlIdentifier(key)} = \$1',
        parameters: [data[key]],
      );
    } else {
      throw const _BadRequest();
    }
  } else {
    throw const _BadRequest();
  }
  return const <String, Object?>{};
}

Future<void> _clear(Session db) async {
  for (final table in _fields.keys) {
    await db.execute('DELETE FROM saldo.${sqlIdentifier(table)}');
  }
}

Future<void> _writeRow(
  Session db,
  String table,
  Map<String, Object?> row, {
  String mode = 'update',
}) async {
  final fields = _fields[table]!;
  for (final key in fields) {
    if (!row.containsKey(key)) throw const _BadRequest();
    final value = row[key];
    if (key.endsWith('_cents') || key == 'is_income' || key == 'is_paid') {
      if (value is! int) throw const _BadRequest();
    } else if (value is! String && !(key == 'deadline' && value == null)) {
      throw const _BadRequest();
    }
    if ((key == 'date' || key == 'deadline') && value != null) {
      if (value is! String) throw const _BadRequest();
      final match = _datePattern.matchAsPrefix(value);
      if (match == null ||
          match.end != value.length ||
          DateTime.tryParse(value) == null) {
        throw const _BadRequest();
      }
    }
  }

  final columns = fields.map(sqlIdentifier).join(', ');
  final placeholders = [
    for (var index = 1; index <= fields.length; index++) '\$$index',
  ].join(', ');
  var query =
      'INSERT INTO saldo.${sqlIdentifier(table)} ($columns) '
      'VALUES ($placeholders)';
  if (mode == 'update') {
    final updates = fields
        .skip(1)
        .map((field) => '${sqlIdentifier(field)} = EXCLUDED.${sqlIdentifier(field)}')
        .join(', ');
    query += ' ON CONFLICT (${sqlIdentifier(fields.first)}) DO UPDATE SET $updates';
  } else if (mode == 'ignore') {
    query += ' ON CONFLICT DO NOTHING';
  }
  await db.execute(query, parameters: [for (final field in fields) row[field]]);
}

bool _allowed(HttpRequest request) {
  final host = (request.headers.value(HttpHeaders.hostHeader) ?? '')
      .split(':')
      .first;
  final origin = request.headers.value('origin');
  return const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(host) &&
      (origin == null || _origins.contains(origin));
}

bool _isJson(HttpRequest request) =>
    request.headers.contentType?.mimeType.toLowerCase() == 'application/json';

Future<void> _reply(HttpRequest request, int status, Object? data) async {
  final response = request.response;
  final payload = utf8.encode(jsonEncode(data));
  final origin = request.headers.value('origin');
  response
    ..statusCode = status
    ..headers.contentType = ContentType('application', 'json', charset: 'utf-8')
    ..contentLength = payload.length;
  if (origin != null && _origins.contains(origin)) {
    response.headers
      ..set('Access-Control-Allow-Origin', origin)
      ..set('Vary', 'Origin')
      ..set('Access-Control-Allow-Headers', 'Content-Type')
      ..set('Access-Control-Allow-Methods', 'POST, OPTIONS');
  }
  response.add(payload);
  await response.close();
}

bool _same(List<String> left, List<String> right) =>
    left.length == right.length &&
    Iterable<int>.generate(left.length).every((i) => left[i] == right[i]);
