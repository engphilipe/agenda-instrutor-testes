import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/modelos.dart';
import '../../services/perfil_service.dart';
import '../../state/sessao.dart';
import '../../utils/validadores.dart';
import '../../widgets/comuns.dart';
import '../../widgets/seletor_cidade.dart';

/// Endereço do aluno (privado: o instrutor só vê a cópia na aula com busca).
/// Salvar = PUT (cria ou substitui); remover = DELETE.
class EnderecoTela extends StatelessWidget {
  const EnderecoTela({super.key});

  @override
  Widget build(BuildContext context) {
    final id = context.read<Sessao>().usuarioId;
    return Scaffold(
      appBar: AppBar(title: const Text('Meu endereço')),
      body: Carregador<Endereco?>(
        carregar: () => context.read<PerfilService>().endereco(id),
        construir: (context, endereco, _) => _FormEndereco(endereco: endereco),
      ),
    );
  }
}

class _FormEndereco extends StatefulWidget {
  const _FormEndereco({required this.endereco});

  final Endereco? endereco;

  @override
  State<_FormEndereco> createState() => _FormEnderecoState();
}

class _FormEnderecoState extends State<_FormEndereco> {
  final _form = GlobalKey<FormState>();
  late final _cep = TextEditingController(text: widget.endereco?.cep);
  late final _logradouro = TextEditingController(text: widget.endereco?.logradouro);
  late final _numero = TextEditingController(text: widget.endereco?.numero);
  late final _complemento = TextEditingController(text: widget.endereco?.complemento);
  late final _bairro = TextEditingController(text: widget.endereco?.bairro);
  late Cidade? _cidade = widget.endereco?.cidade;
  bool _ocupado = false;

  @override
  void dispose() {
    for (final c in [_cep, _logradouro, _numero, _complemento, _bairro]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _executar(Future<void> Function() acao, String sucesso) async {
    setState(() => _ocupado = true);
    try {
      await acao();
      if (!mounted) return;
      mostrarMensagem(context, sucesso);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final complemento = _complemento.text.trim();
    _executar(
      () => context.read<PerfilService>().salvarEndereco(
            context.read<Sessao>().usuarioId,
            Endereco(
              cep: somenteDigitos(_cep.text),
              logradouro: _logradouro.text.trim(),
              numero: _numero.text.trim(),
              complemento: complemento.isEmpty ? null : complemento,
              bairro: _bairro.text.trim(),
              cidade: _cidade!,
            ),
          ),
      'Endereço salvo.',
    );
  }

  Future<void> _remover() async {
    final ok = await confirmar(
      context,
      titulo: 'Remover endereço?',
      mensagem: 'Você não poderá pedir busca em casa até cadastrar outro.',
      confirmarTexto: 'Remover',
    );
    if (!ok || !mounted) return;
    await _executar(
      () => context.read<PerfilService>().excluirEndereco(context.read<Sessao>().usuarioId),
      'Endereço removido.',
    );
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _cep,
              decoration: const InputDecoration(labelText: 'CEP', hintText: '00000-000'),
              keyboardType: TextInputType.number,
              validator: validarCep,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _logradouro,
              decoration: const InputDecoration(labelText: 'Rua / Avenida'),
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Informe a rua' : limiteDeTexto(200)(v),
            ),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _numero,
                  decoration: const InputDecoration(labelText: 'Número'),
                  validator: limiteDeTexto(20, obrigatorio: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _complemento,
                  decoration: const InputDecoration(labelText: 'Complemento'),
                  validator: limiteDeTexto(100),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bairro,
              decoration: const InputDecoration(labelText: 'Bairro'),
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Informe o bairro' : limiteDeTexto(100)(v),
            ),
            const SizedBox(height: 12),
            SeletorCidade(
              inicial: _cidade,
              obrigatorio: true,
              aoEscolher: (c) => _cidade = c,
            ),
            const SizedBox(height: 20),
            BotaoAcao(texto: 'Salvar endereço', ocupado: _ocupado, aoPressionar: _salvar),
            if (widget.endereco != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _ocupado ? null : _remover,
                icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                label: Text('Remover endereço', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            ],
          ],
        ),
      );
}
