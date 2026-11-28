import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Banco SQLite local do aparelho.
///
/// - `respostas_cache`: última resposta de cada consulta ao servidor, para o app
///   continuar mostrando os dados sem internet.
/// - `aulas_pendentes`: aulas lançadas pelo instrutor sem internet, aguardando
///   envio ao servidor (sincronizado 0 = pendente, 1 = enviada).
///
/// No Android usa o SQLite nativo (sqflite). No navegador usa SQLite compilado
/// para WebAssembly (web/sqlite3.wasm), gravado no IndexedDB (sqflite_common_ffi_web).
class AppDatabase {
  static Future<Database>? _aberto;

  /// Permite aos testes trocarem o banco (ex.: SQLite em memória).
  @visibleForTesting
  static DatabaseFactory? fabricaDeTeste;

  static Future<Database> abrir() => _aberto ??= _abrir();

  static Future<Database> _abrir() async {
    // Na web, sem worker: o SQLite roda na própria página (funciona também no Safari do
    // iPhone, que não tem SharedWorker em versões antigas).
    final fabrica = fabricaDeTeste ?? (kIsWeb ? databaseFactoryFfiWebNoWebWorker : databaseFactory);
    final caminho = fabricaDeTeste != null
        ? inMemoryDatabasePath
        : kIsWeb
            ? 'agenda_instrutor.db'
            : join(await getDatabasesPath(), 'agenda_instrutor.db');

    return fabrica.openDatabase(
      caminho,
      options: OpenDatabaseOptions(version: 1, onCreate: _criar),
    );
  }

  static Future<void> _criar(Database db, int versao) async {
    await db.execute('''
      CREATE TABLE respostas_cache (
        usuario_id TEXT NOT NULL,
        chave TEXT NOT NULL,
        json TEXT NOT NULL,
        salvo_em TEXT NOT NULL,
        PRIMARY KEY (usuario_id, chave)
      )
    ''');
    await db.execute('''
      CREATE TABLE aulas_pendentes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id TEXT NOT NULL,
        inicio TEXT NOT NULL,
        aluno_nome TEXT NOT NULL,
        aluno_telefone TEXT,
        sincronizado INTEGER NOT NULL DEFAULT 0,
        erro TEXT
      )
    ''');
  }

  @visibleForTesting
  static Future<void> fechar() async {
    final db = await _aberto;
    _aberto = null;
    await db?.close();
  }
}
