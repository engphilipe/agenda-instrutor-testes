import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../models/documento.dart';
import '../../services/documentos_service.dart';
import '../../services/notificacao_service.dart';
import '../../state/sessao.dart';
import '../../theme/tema.dart';
import '../../utils/formatacao.dart';
import '../../utils/validadores.dart';
import '../../widgets/comuns.dart';

/// Entrega de documentos: selecionar (PDF/PNG/JPG), conferir nome e tamanho,
/// enviar com barra de progresso, receber a notificação e ver os já enviados.
class DocumentosTela extends StatefulWidget {
  const DocumentosTela({super.key});

  @override
  State<DocumentosTela> createState() => _DocumentosTelaState();
}

enum _Resultado { nenhum, sucesso, erro }

class _DocumentosTelaState extends State<DocumentosTela> {
  final _lista = GlobalKey<CarregadorState<List<Documento>>>();

  ArquivoSelecionado? _arquivo;
  bool _selecionando = false;
  bool _enviando = false;
  int _enviados = 0;
  int _total = 0;
  String? _mensagem;
  _Resultado _resultado = _Resultado.nenhum;

  double? get _progresso => _total > 0 ? _enviados / _total : null;

  Future<void> _selecionar() async {
    setState(() => _selecionando = true);
    try {
      final escolhido = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ArquivoSelecionado.tiposAceitos.keys.toList(),
      );
      if (!mounted) return;
      // Fechar o seletor sem escolher nada não é erro: a tela fica como estava.
      if (escolhido == null) return;

      final tamanho = await escolhido.length() ?? 0;
      // Só carrega o conteúdo se o arquivo couber no limite.
      final bytes = tamanho <= Config.tamanhoMaximoDocumento ? await escolhido.readAsBytes() : null;
      final arquivo = ArquivoSelecionado(nome: escolhido.name, tamanho: bytes?.length ?? tamanho, bytes: bytes);
      if (!mounted) return;
      final problema = validarArquivo(arquivo);
      setState(() {
        _arquivo = arquivo;
        _enviados = 0;
        _total = 0;
        _mensagem = problema;
        _resultado = problema == null ? _Resultado.nenhum : _Resultado.erro;
      });
    } catch (e) {
      if (mounted) mostrarErro(context, 'Não foi possível abrir o arquivo: $e');
    } finally {
      if (mounted) setState(() => _selecionando = false);
    }
  }

  Future<void> _enviar() async {
    // Validação antes do envio: sem arquivo, formato errado ou acima do limite.
    final problema = validarArquivo(_arquivo);
    if (problema != null) {
      setState(() {
        _mensagem = problema;
        _resultado = _Resultado.erro;
      });
      return;
    }
    final arquivo = _arquivo!;
    final sessao = context.read<Sessao>();
    final documentos = context.read<DocumentosService>();
    final notificacoes = context.read<NotificacaoService>();

    setState(() {
      _enviando = true;
      _enviados = 0;
      _total = arquivo.tamanho;
      _mensagem = null;
      _resultado = _Resultado.nenhum;
    });
    // Pedida aqui porque o navegador só mostra o pedido após um toque do usuário.
    // O envio não espera a resposta: começa junto.
    final permissao = notificacoes.solicitarPermissao();

    try {
      final enviado = await documentos.enviar(
        usuarioId: sessao.usuarioId,
        arquivo: arquivo,
        aoEnviar: (enviados, total) {
          if (!mounted) return;
          setState(() {
            _enviados = enviados;
            if (total > 0) _total = total;
          });
        },
      );
      if (!mounted) return;
      // Se o usuário ainda não respondeu ao pedido de permissão, não fica esperando.
      final permitido = await permissao.timeout(const Duration(seconds: 5), onTimeout: () => false);
      final notificou = permitido && await notificacoes.documentoEnviado(enviado.nome);
      if (!mounted) return;
      setState(() {
        _arquivo = null;
        _resultado = _Resultado.sucesso;
        _mensagem = notificou
            ? '"${enviado.nome}" enviado com sucesso.'
            : '"${enviado.nome}" enviado com sucesso. '
                  '(As notificações estão bloqueadas neste aparelho/navegador.)';
      });
      await _lista.currentState?.recarregar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resultado = _Resultado.erro;
        _mensagem = mensagemDe(e);
      });
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _abrir(Documento documento) async {
    try {
      final link = await context.read<DocumentosService>().linkParaAbrir(documento);
      final abriu = await launchUrl(link, mode: LaunchMode.externalApplication);
      if (!abriu && mounted) mostrarMensagem(context, 'Não foi possível abrir o arquivo.', erro: true);
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    }
  }

  Future<void> _excluir(Documento documento) async {
    final ok = await confirmar(
      context,
      titulo: 'Excluir documento?',
      mensagem: documento.nome,
      confirmarTexto: 'Excluir',
    );
    if (!ok || !mounted) return;
    try {
      await context.read<DocumentosService>().excluir(documento);
      if (!mounted) return;
      mostrarMensagem(context, 'Documento excluído.');
      await _lista.currentState?.recarregar();
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = context.read<Sessao>().usuarioId;
    return Scaffold(
      appBar: AppBar(title: const Text('Documentos')),
      body: Carregador<List<Documento>>(
        key: _lista,
        carregar: () => context.read<DocumentosService>().listar(id),
        construir: (context, documentos, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            _cartaoDeEnvio(context),
            const Secao('Enviados'),
            if (documentos.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Vazio(icone: Icons.folder_open_outlined, texto: 'Nenhum documento enviado ainda.'),
              ),
            for (final d in documentos)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: Icon(d.ehPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
                    title: Text(d.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${formatarTamanho(d.tamanho)} · ${formatarDataHora(d.enviadoEm)}'),
                    onTap: () => _abrir(d),
                    trailing: IconButton(
                      tooltip: 'Excluir',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _enviando ? null : () => _excluir(d),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cartaoDeEnvio(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final arquivo = _arquivo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enviar documento', style: texto.titleMedium),
            const SizedBox(height: 4),
            Text(
              'PDF, PNG ou JPG · até ${formatarTamanho(Config.tamanhoMaximoDocumento)}',
              style: texto.bodySmall?.copyWith(color: Cores.textoSuave),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _enviando || _selecionando ? null : _selecionar,
              icon: const Icon(Icons.attach_file),
              label: Text(arquivo == null ? 'Selecionar documento' : 'Trocar documento'),
            ),
            if (arquivo != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Cores.campo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Cores.borda),
                ),
                child: Row(
                  children: [
                    Icon(
                      arquivo.extensao == 'pdf' ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                      color: Cores.primaria,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(arquivo.nome, maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text(
                            formatarTamanho(arquivo.tamanho),
                            style: texto.bodySmall?.copyWith(color: Cores.textoSuave),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remover seleção',
                      icon: const Icon(Icons.close),
                      onPressed: _enviando
                          ? null
                          : () => setState(() {
                              _arquivo = null;
                              _mensagem = null;
                              _resultado = _Resultado.nenhum;
                            }),
                    ),
                  ],
                ),
              ),
            ],
            if (_enviando) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _progresso, minHeight: 6),
              const SizedBox(height: 6),
              Text(
                _progresso == null
                    ? 'Enviando…'
                    : 'Enviando… ${(_progresso! * 100).toStringAsFixed(0)}% '
                          '(${formatarTamanho(_enviados)} de ${formatarTamanho(_total)})',
                style: texto.bodySmall,
              ),
            ],
            if (_mensagem != null) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _resultado == _Resultado.sucesso ? Icons.check_circle_outline : Icons.error_outline,
                    size: 20,
                    color: _resultado == _Resultado.sucesso ? Cores.sucesso : Cores.perigoTexto,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _mensagem!,
                      style: TextStyle(color: _resultado == _Resultado.sucesso ? Cores.sucesso : Cores.perigoTexto),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            BotaoAcao(texto: 'Enviar', ocupado: _enviando, aoPressionar: _enviar),
          ],
        ),
      ),
    );
  }
}
