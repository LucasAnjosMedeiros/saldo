import 'dart:io';

final File _scriptFile = File.fromUri(Platform.script);
final Directory serverDirectory = _scriptFile.parent.parent;
final Directory projectDirectory = serverDirectory.parent;

String get localAppData =>
    Platform.environment['LOCALAPPDATA'] ??
    Platform.environment['HOME'] ??
    Directory.systemTemp.path;

Directory get saldoDirectory =>
    Directory('$localAppData${Platform.pathSeparator}Saldo');

File get configFile {
  final override = Platform.environment['SALDO_PG_CONFIG'];
  if (override != null && override.trim().isNotEmpty) {
    return File(override);
  }
  return File(
    '${saldoDirectory.path}${Platform.pathSeparator}postgres.json',
  );
}

File get logFile =>
    File('${saldoDirectory.path}${Platform.pathSeparator}api.log');

File get schemaFile => File(
  '${projectDirectory.path}${Platform.pathSeparator}docs'
  '${Platform.pathSeparator}schema.sql',
);

void logLine(String message) {
  try {
    logFile.parent.createSync(recursive: true);
    logFile.writeAsStringSync(
      '$message\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {
    // Sem permissão para gravar o log: segue apenas com a saída padrão.
  }
  if (Platform.environment['SALDO_API_QUIET'] != '1') {
    stdout.writeln(message);
  }
}
