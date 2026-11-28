import '../database/app_database.dart';
import '../models/aula_pendente.dart';

/// CRUD local das aulas lançadas sem internet (tabela `aulas_pendentes`).
class AulaPendenteRepository {
  Future<int> inserir(AulaPendente aula) async {
    final db = await AppDatabase.abrir();
    return db.insert('aulas_pendentes', aula.toMap()..remove('id'));
  }

  /// Aulas ainda não enviadas ao servidor, da mais antiga para a mais nova.
  Future<List<AulaPendente>> listarPendentes(String usuarioId) async {
    final db = await AppDatabase.abrir();
    final linhas = await db.query(
      'aulas_pendentes',
      where: 'usuario_id = ? AND sincronizado = 0',
      whereArgs: [usuarioId],
      orderBy: 'inicio',
    );
    return linhas.map(AulaPendente.fromMap).toList();
  }

  Future<void> marcarSincronizado(int id) async {
    final db = await AppDatabase.abrir();
    await db.update(
      'aulas_pendentes',
      {'sincronizado': 1, 'erro': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// O servidor recusou (ex.: horário ocupado): guarda o motivo para o instrutor decidir.
  Future<void> registrarErro(int id, String erro) async {
    final db = await AppDatabase.abrir();
    await db.update('aulas_pendentes', {'erro': erro}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> registrarErroLimpo(int id) async {
    final db = await AppDatabase.abrir();
    await db.update('aulas_pendentes', {'erro': null}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> excluir(int id) async {
    final db = await AppDatabase.abrir();
    await db.delete('aulas_pendentes', where: 'id = ?', whereArgs: [id]);
  }
}
