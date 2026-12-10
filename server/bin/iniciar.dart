import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'configurar.dart';
import 'paths.dart';

Future<void> main() async {
  final port = _port();
  if (await _ready(port)) {
    stdout.writeln('API do Saldo conectada ao PostgreSQL.');
    return;
  }

  if (!configFile.existsSync()) {
    try {
      await configure();
    } catch (error) {
      stderr.writeln('Não foi possível configurar o PostgreSQL: $error');
      exitCode = 1;
      return;
    }
  }

  final process = await Process.start(
    Platform.resolvedExecutable,
    const ['run', 'bin/api.dart'],
    workingDirectory: serverDirectory.path,
    mode: ProcessStartMode.detachedWithStdio,
    environment: {...Platform.environment, 'SALDO_API_QUIET': '1'},
  );

  logFile.parent.createSync(recursive: true);
  final sink = logFile.openWrite(mode: FileMode.append);
  final output = process.stdout.listen(sink.add);
  final errors = process.stderr.listen(sink.add);

  var ready = false;
  for (var attempt = 0; attempt < 60; attempt++) {
    if (await _ready(port)) {
      ready = true;
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  await sink.flush();
  await sink.close();
  await output.cancel();
  await errors.cancel();

  if (!ready) {
    stderr.writeln(
      'API do Saldo indisponível. Confira o PostgreSQL e ${logFile.path}.',
    );
    exitCode = 1;
    return;
  }
  stdout.writeln('API do Saldo conectada ao PostgreSQL.');
}

int _port() =>
    int.tryParse(Platform.environment['SALDO_API_PORT'] ?? '') ?? 8765;

Future<bool> _ready(int port) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 2);
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:$port/health'),
    );
    request.headers.contentType = ContentType.json;
    final payload = utf8.encode('{}');
    request.contentLength = payload.length;
    request.add(payload);
    final response = await request.close().timeout(
      const Duration(seconds: 2),
    );
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      return false;
    }
    final data = jsonDecode(body);
    return data is Map &&
        data['app'] == 'saldo' &&
        data['database'] == 'postgresql';
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}
