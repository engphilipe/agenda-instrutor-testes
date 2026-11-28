/// Veículo do instrutor (tabela `instructor_vehicles`).
class Veiculo {
  const Veiculo({
    this.id,
    required this.modelo,
    required this.categoria,
    this.ano,
    this.detalhes,
    this.fotos = const [],
    this.criadoEm,
  });

  factory Veiculo.fromJson(Map<String, dynamic> json) => Veiculo(
        id: json['id'] as String,
        modelo: json['modelo'] as String,
        categoria: json['categoria'] as String,
        ano: json['ano'] as int?,
        detalhes: json['detalhes'] as String?,
        fotos: List<String>.from(json['fotos'] as List? ?? const []),
        criadoEm: json['criado_em'] as String?,
      );

  /// Nulo enquanto não foi salvo no banco.
  final String? id;
  final String modelo;

  /// `A` (moto) ou `B` (carro)
  final String categoria;
  final int? ano;
  final String? detalhes;

  /// Fotos enviadas pelo site (o app não altera, só preserva no PUT).
  final List<String> fotos;
  final String? criadoEm;

  /// Campos do cadastro (POST).
  Map<String, dynamic> toJson() => {
        'modelo': modelo,
        'categoria': categoria,
        'ano': ano,
        'detalhes': detalhes,
      };

  /// Registro inteiro, como o PUT exige (todas as colunas da tabela).
  Map<String, dynamic> toJsonCompleto(String instrutorId) => {
        'id': id,
        'instructor_id': instrutorId,
        ...toJson(),
        'fotos': fotos,
        'criado_em': criadoEm,
      };

  Veiculo copiarCom({String? modelo, String? categoria, int? ano, String? detalhes}) => Veiculo(
        id: id,
        modelo: modelo ?? this.modelo,
        categoria: categoria ?? this.categoria,
        ano: ano,
        detalhes: detalhes,
        fotos: fotos,
        criadoEm: criadoEm,
      );
}
