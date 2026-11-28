/// Veículo do instrutor (tabela `instructor_vehicles`).
class Veiculo {
  const Veiculo({
    this.id,
    required this.modelo,
    required this.categoria,
    this.ano,
    this.detalhes,
  });

  factory Veiculo.fromJson(Map<String, dynamic> json) => Veiculo(
        id: json['id'] as String,
        modelo: json['modelo'] as String,
        categoria: json['categoria'] as String,
        ano: json['ano'] as int?,
        detalhes: json['detalhes'] as String?,
      );

  /// Nulo enquanto não foi salvo no banco.
  final String? id;
  final String modelo;

  /// `A` (moto) ou `B` (carro)
  final String categoria;
  final int? ano;
  final String? detalhes;

  Map<String, dynamic> toJson() => {
        'modelo': modelo,
        'categoria': categoria,
        'ano': ano,
        'detalhes': detalhes,
      };
}
