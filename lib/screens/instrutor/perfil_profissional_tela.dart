import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/modelos.dart';
import '../../services/agenda_service.dart';
import '../../services/api_service.dart';
import '../../services/perfil_service.dart';
import '../../state/sessao.dart';
import '../../utils/formatacao.dart';
import '../../utils/validadores.dart';
import '../../widgets/comuns.dart';
import '../../widgets/seletor_cidade.dart';

/// Dados que aparecem para o aluno na busca e no perfil do instrutor.
class PerfilProfissionalTela extends StatelessWidget {
  const PerfilProfissionalTela({super.key});

  @override
  Widget build(BuildContext context) {
    final id = context.read<Sessao>().usuarioId;
    final agenda = context.read<AgendaService>();
    final perfis = context.read<PerfilService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil profissional')),
      body: Carregador<(Consulta<PerfilProfissional>, Cidade?)>(
        carregar: () async {
          final perfil = await agenda.perfilProfissional(id);
          return (perfil, await perfis.cidade(perfil.dados.cidadeId));
        },
        construir: (context, dados, _) => _Formulario(dados.$1, dados.$2),
      ),
    );
  }
}

class _Formulario extends StatefulWidget {
  const _Formulario(this.consulta, this.cidadePrincipal);

  final Consulta<PerfilProfissional> consulta;
  final Cidade? cidadePrincipal;

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _form = GlobalKey<FormState>();
  late final p = widget.consulta.dados;
  late final _categorias = {...p.categorias};
  late Cidade? _cidade = widget.cidadePrincipal;
  late final _cidadesAtendidas = [...p.cidades];
  late final _bio = TextEditingController(text: p.bio);
  late final _veiculo = TextEditingController(text: p.veiculo);
  late final _ponto = TextEditingController(text: p.pontoEncontro);
  late final _taxa = TextEditingController(
    text: p.taxaBuscaCentavos == null
        ? ''
        : (p.taxaBuscaCentavos! / 100).toStringAsFixed(2).replaceAll('.', ','),
  );
  late bool _ofereceBusca = p.ofereceBusca;
  late bool _ativo = p.ativo;
  bool _tentouEnviar = false;
  bool _ocupado = false;

  String get _id => context.read<Sessao>().usuarioId;

  @override
  void dispose() {
    for (final c in [_bio, _veiculo, _ponto, _taxa]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _texto(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _salvar() async {
    setState(() => _tentouEnviar = true);
    if (!_form.currentState!.validate() || _categorias.isEmpty) return;
    setState(() => _ocupado = true);
    try {
      await context.read<AgendaService>().salvarPerfilProfissional(
            _id,
            PerfilProfissional(
              categorias: _categorias.toList()..sort(),
              status: p.status,
              ativo: _ativo,
              cidadeId: _cidade?.id,
              bio: _texto(_bio),
              veiculo: _texto(_veiculo),
              pontoEncontro: _texto(_ponto),
              ofereceBusca: _ofereceBusca,
              taxaBuscaCentavos: _ofereceBusca ? reaisParaCentavos(_taxa.text) : null,
            ),
          );
      if (!mounted) return;
      mostrarMensagem(context, 'Perfil profissional salvo.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// POST /instructor_cidades
  Future<void> _adicionarCidade(Cidade? cidade) async {
    if (cidade == null || _cidadesAtendidas.contains(cidade)) return;
    try {
      await context.read<AgendaService>().adicionarCidade(_id, cidade.id);
      if (!mounted) return;
      setState(() => _cidadesAtendidas
        ..add(cidade)
        ..sort((a, b) => a.nome.compareTo(b.nome)));
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    }
  }

  /// DELETE /instructor_cidades
  Future<void> _removerCidade(Cidade cidade) async {
    try {
      await context.read<AgendaService>().removerCidade(_id, cidade.id);
      if (!mounted) return;
      setState(() => _cidadesAtendidas.remove(cidade));
      mostrarMensagem(context, '${cidade.nome} removida.');
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          AvisoOffline(widget.consulta.salvoEm),
          Card(
            child: ListTile(
              leading: Icon(
                p.status == 'aprovado' ? Icons.verified : Icons.hourglass_top,
                color: p.status == 'aprovado' ? Colors.green : Colors.amber,
              ),
              title: Text(switch (p.status) {
                'aprovado' => 'Cadastro aprovado',
                'recusado' => 'Cadastro recusado',
                _ => 'Cadastro em análise',
              }),
              subtitle: Text(p.status == 'aprovado'
                  ? 'Você aparece na busca dos alunos.'
                  : 'Você aparece na busca depois da aprovação.'),
            ),
          ),
          const Secao('Categorias em que dá aula'),
          Wrap(spacing: 8, children: [
            for (final c in ['A', 'B'])
              FilterChip(
                label: Text(nomesCategoria[c]!),
                selected: _categorias.contains(c),
                onSelected: (sim) => setState(() => sim ? _categorias.add(c) : _categorias.remove(c)),
              ),
          ]),
          if (_tentouEnviar && _categorias.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Escolha ao menos uma categoria', style: TextStyle(color: cores.error)),
            ),
          const Secao('Cidades'),
          SeletorCidade(
            inicial: _cidade,
            rotulo: 'Cidade principal',
            obrigatorio: true,
            aoEscolher: (c) => _cidade = c,
          ),
          const SizedBox(height: 12),
          Text('Outras cidades em que você atende', style: TextStyle(color: cores.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final c in _cidadesAtendidas)
              c.id == _cidade?.id
                  ? Chip(label: Text('$c (principal)'))
                  : InputChip(
                      label: Text(c.toString()),
                      onDeleted: () => _removerCidade(c),
                      deleteButtonTooltipMessage: 'Remover',
                    ),
          ]),
          const SizedBox(height: 8),
          SeletorCidade(
            rotulo: 'Adicionar cidade',
            limparAoEscolher: true,
            aoEscolher: _adicionarCidade,
          ),
          const Secao('Sobre'),
          TextFormField(
            controller: _veiculo,
            decoration: const InputDecoration(labelText: 'Veículo principal', hintText: 'Ex.: HB20 2022'),
            validator: limiteDeTexto(120),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _bio,
            decoration: const InputDecoration(labelText: 'Apresentação'),
            maxLines: 4,
            maxLength: 1000,
            validator: limiteDeTexto(1000),
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: _ponto,
            decoration: const InputDecoration(labelText: 'Ponto de encontro'),
            validator: limiteDeTexto(300),
          ),
          const Secao('Busca do aluno'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Busco o aluno no endereço dele'),
            value: _ofereceBusca,
            onChanged: (v) => setState(() => _ofereceBusca = v),
          ),
          if (_ofereceBusca)
            TextFormField(
              controller: _taxa,
              decoration: const InputDecoration(labelText: 'Taxa de busca (R\$)', hintText: '25,00'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: validarTaxa,
            ),
          const Secao('Agenda'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aceitando novos agendamentos'),
            subtitle: const Text('Desligue para pausar sem perder a aprovação'),
            value: _ativo,
            onChanged: (v) => setState(() => _ativo = v),
          ),
          const SizedBox(height: 16),
          BotaoAcao(texto: 'Salvar', ocupado: _ocupado, aoPressionar: _salvar),
        ],
      ),
    );
  }
}
