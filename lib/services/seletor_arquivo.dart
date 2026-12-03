import 'package:file_picker/file_picker.dart';

import '../config.dart';
import '../models/documento.dart';

/// Escolha do documento a enviar.
///
/// A tela depende desta interface, e não do `file_picker` diretamente, por um
/// motivo: o seletor nativo é uma janela do sistema operacional que o teste de
/// integração não consegue controlar. No app roda o [SeletorArquivoNativo]; no
/// teste, uma implementação que devolve um arquivo conhecido, gerado em memória.
abstract class SeletorArquivo {
  const SeletorArquivo();

  /// Abre a escolha e devolve o arquivo, ou `null` se o usuário cancelar
  /// (cancelar não é erro: a tela só continua como estava).
  Future<ArquivoSelecionado?> escolher();
}

/// Seletor de arquivos do aparelho (`file_picker`), filtrado em PDF, PNG e JPG.
class SeletorArquivoNativo extends SeletorArquivo {
  const SeletorArquivoNativo();

  @override
  Future<ArquivoSelecionado?> escolher() async {
    final escolhido = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ArquivoSelecionado.tiposAceitos.keys.toList(),
    );
    if (escolhido == null) return null;

    final tamanho = await escolhido.length() ?? 0;
    // Só carrega o conteúdo se o arquivo couber no limite: um arquivo que não
    // pode ser enviado não precisa ocupar memória.
    final bytes = tamanho <= Config.tamanhoMaximoDocumento ? await escolhido.readAsBytes() : null;
    return ArquivoSelecionado(nome: escolhido.name, tamanho: bytes?.length ?? tamanho, bytes: bytes);
  }
}
