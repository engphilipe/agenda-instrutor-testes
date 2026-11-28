enum Papel { aluno, instrutor, admin }

/// Dados pessoais do usuário (tabela `profiles`).
class Perfil {
  const Perfil({
    required this.id,
    required this.papel,
    required this.nome,
    this.telefone,
    this.cidadeId,
  });

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
        id: json['id'] as String,
        papel: switch (json['role']) {
          'instructor' => Papel.instrutor,
          'admin' => Papel.admin,
          _ => Papel.aluno,
        },
        nome: json['nome'] as String,
        telefone: json['telefone'] as String?,
        cidadeId: json['cidade_id'] as int?,
      );

  /// Colunas que o próprio usuário pode alterar.
  Map<String, dynamic> toJson() => {
        'nome': nome,
        'telefone': telefone,
        'cidade_id': cidadeId,
      };

  final String id;
  final Papel papel;
  final String nome;
  final String? telefone;
  final int? cidadeId;

  bool get ehInstrutor => papel == Papel.instrutor;
}
