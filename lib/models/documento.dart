import 'dart:typed_data';

/// Arquivo escolhido no seletor, ainda não enviado.
class ArquivoSelecionado {
  const ArquivoSelecionado({required this.nome, required this.tamanho, this.bytes});

  ArquivoSelecionado.deBytes(this.nome, Uint8List this.bytes) : tamanho = bytes.length;

  final String nome;
  final int tamanho;

  /// Conteúdo do arquivo. Fica nulo quando o arquivo passa do limite: não há
  /// por que carregar na memória algo que não pode ser enviado.
  final Uint8List? bytes;

  /// Extensão em minúsculas, sem o ponto (`pdf`, `png`, `jpg`).
  String get extensao {
    final ponto = nome.lastIndexOf('.');
    return ponto < 0 ? '' : nome.substring(ponto + 1).toLowerCase();
  }

  /// Tipo MIME enviado na parte multipart. O servidor só aceita estes tipos.
  String? get tipoMime => tiposAceitos[extensao];

  static const tiposAceitos = {'pdf': 'application/pdf', 'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg'};
}

/// Documento já enviado (objeto do Supabase Storage).
class Documento {
  const Documento({
    required this.caminho,
    required this.nome,
    required this.tamanho,
    required this.tipoMime,
    required this.enviadoEm,
  });

  /// Item da listagem `POST /storage/v1/object/list/<bucket>`.
  factory Documento.fromJson(Map<String, dynamic> json, String pasta) {
    final arquivo = json['name'] as String;
    final metadados = (json['metadata'] as Map<String, dynamic>?) ?? const {};
    return Documento(
      caminho: '$pasta$arquivo',
      nome: nomeOriginal(arquivo),
      tamanho: (metadados['size'] as num?)?.toInt() ?? 0,
      tipoMime: metadados['mimetype'] as String? ?? '',
      enviadoEm: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Caminho completo no bucket: `<usuario>/entregas/<arquivo>`.
  final String caminho;
  final String nome;
  final int tamanho;
  final String tipoMime;
  final DateTime enviadoEm;

  bool get ehPdf => tipoMime == 'application/pdf';

  /// O arquivo é gravado como `<milissegundos>_<nome>`; tira o prefixo.
  static String nomeOriginal(String arquivo) {
    final sep = arquivo.indexOf('_');
    if (sep > 0 && int.tryParse(arquivo.substring(0, sep)) != null) {
      return arquivo.substring(sep + 1);
    }
    return arquivo;
  }
}
