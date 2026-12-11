import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

const maxBackupBytes = 5 * 1024 * 1024;

class BackupFile {
  const BackupFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

enum BackupSaveResult { saved, downloadRequested, cancelled }

/// Fronteira com o sistema de arquivos. A interface pode usar um substituto nos
/// testes, sem abrir seletores nativos.
abstract class BackupFiles {
  Future<BackupFile?> pick();
  Future<BackupSaveResult> save(String name, Uint8List bytes);
}

class DeviceBackupFiles implements BackupFiles {
  @override
  Future<BackupFile?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Escolha um backup do Saldo',
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      throw const FormatException('Não foi possível ler o arquivo selecionado.');
    }
    if (bytes.length > maxBackupBytes) {
      throw const FormatException('O arquivo deve ter no máximo 5 MB.');
    }
    return BackupFile(name: file.name, bytes: Uint8List.fromList(bytes));
  }

  @override
  Future<BackupSaveResult> save(String name, Uint8List bytes) async {
    final location = await FilePicker.platform.saveFile(
      dialogTitle: 'Salvar backup do Saldo',
      fileName: name,
      bytes: bytes,
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    // No web o plugin inicia o download e pode retornar null mesmo no sucesso.
    if (kIsWeb) return BackupSaveResult.downloadRequested;
    return location == null
        ? BackupSaveResult.cancelled
        : BackupSaveResult.saved;
  }
}

/// Validação de envelope antes de pedir confirmação. O banco faz a validação
/// completa dos campos e restaura em transação/etapas controladas.
Map<String, dynamic> decodeBackup(Uint8List bytes) {
  if (bytes.length > maxBackupBytes) {
    throw const FormatException('O arquivo deve ter no máximo 5 MB.');
  }
  final dynamic json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const FormatException('O arquivo não contém um JSON válido.');
  }
  if (json is! Map<String, dynamic> ||
      json['app'] != 'saldo' ||
      (json['schemaVersion'] != 2 &&
          json['schemaVersion'] != 3 &&
          json['schemaVersion'] != 4) ||
      json['entries'] is! List ||
      json['goals'] is! List ||
      json['budgets'] is! List) {
    throw const FormatException(
      'Este arquivo não é um backup compatível do Saldo.',
    );
  }
  return json;
}
