/// Aula lançada pelo instrutor sem internet: fica no SQLite do aparelho até
/// ser enviada ao servidor (tabela local `aulas_pendentes`).
class AulaPendente {
  const AulaPendente({
    this.id,
    required this.usuarioId,
    required this.inicio,
    required this.alunoNome,
    this.alunoTelefone,
    this.sincronizado = false,
    this.erro,
  });

  factory AulaPendente.fromMap(Map<String, dynamic> map) => AulaPendente(
        id: map['id'] as int,
        usuarioId: map['usuario_id'] as String,
        inicio: DateTime.parse(map['inicio'] as String),
        alunoNome: map['aluno_nome'] as String,
        alunoTelefone: map['aluno_telefone'] as String?,
        sincronizado: map['sincronizado'] == 1,
        erro: map['erro'] as String?,
      );

  /// Gerado pelo SQLite (AUTOINCREMENT).
  final int? id;
  final String usuarioId;
  final DateTime inicio;
  final String alunoNome;
  final String? alunoTelefone;

  /// 0 = pendente, 1 = enviada ao servidor.
  final bool sincronizado;

  /// Motivo de o servidor ter recusado (ex.: horário já ocupado).
  final String? erro;

  Map<String, dynamic> toMap() => {
        'id': id,
        'usuario_id': usuarioId,
        'inicio': inicio.toUtc().toIso8601String(),
        'aluno_nome': alunoNome,
        'aluno_telefone': alunoTelefone,
        'sincronizado': sincronizado ? 1 : 0,
        'erro': erro,
      };
}
