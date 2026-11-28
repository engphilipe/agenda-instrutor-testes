import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// Resposta guardada no SQLite e quando foi salva.
class RespostaSalva {
  const RespostaSalva(this.json, this.salvoEm);

  final Object? json;
  final DateTime salvoEm;
}

/// CRUD local das respostas do servidor (tabela `respostas_cache`).
/// Cada usuário só enxerga as próprias respostas.
class CacheRepository {
  Future<void> salvar(String usuarioId, String chave, Object? json) async {
    final db = await AppDatabase.abrir();
    await db.insert(
      'respostas_cache',
      {
        'usuario_id': usuarioId,
        'chave': chave,
        'json': jsonEncode(json),
        'salvo_em': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<RespostaSalva?> ler(String usuarioId, String chave) async {
    final db = await AppDatabase.abrir();
    final linhas = await db.query(
      'respostas_cache',
      where: 'usuario_id = ? AND chave = ?',
      whereArgs: [usuarioId, chave],
    );
    if (linhas.isEmpty) return null;
    return RespostaSalva(
      jsonDecode(linhas.single['json'] as String),
      DateTime.parse(linhas.single['salvo_em'] as String),
    );
  }

  /// Apaga os dados do usuário ao sair da conta.
  Future<void> limpar(String usuarioId) async {
    final db = await AppDatabase.abrir();
    await db.delete('respostas_cache', where: 'usuario_id = ?', whereArgs: [usuarioId]);
  }
}
