import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/veiculo.dart';
import '../../services/api_service.dart';
import '../../services/veiculos_service.dart';
import '../../state/sessao.dart';
import '../../utils/formatacao.dart';
import '../../utils/validadores.dart';
import '../../widgets/comuns.dart';

/// Veículos do instrutor: listar (GET), cadastrar (POST), editar (PUT) e excluir (DELETE).
class VeiculosTela extends StatefulWidget {
  const VeiculosTela({super.key});

  @override
  State<VeiculosTela> createState() => _VeiculosTelaState();
}

class _VeiculosTelaState extends State<VeiculosTela> {
  final _carregador = GlobalKey<CarregadorState<Consulta<List<Veiculo>>>>();

  Future<void> _abrirFormulario([Veiculo? veiculo]) async {
    final salvou = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormVeiculo(veiculo: veiculo),
    );
    if (salvou == true) await _carregador.currentState?.recarregar();
  }

  Future<void> _excluir(Veiculo veiculo) async {
    final ok = await confirmar(
      context,
      titulo: 'Excluir veículo?',
      mensagem: veiculo.modelo,
      confirmarTexto: 'Excluir',
    );
    if (!ok || !mounted) return;
    try {
      await context.read<VeiculosService>().excluir(veiculo.id!);
      if (!mounted) return;
      mostrarMensagem(context, 'Veículo excluído.');
      await _carregador.currentState?.recarregar();
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = context.read<Sessao>().usuarioId;
    return Scaffold(
      appBar: AppBar(title: const Text('Meus veículos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirFormulario,
        icon: const Icon(Icons.add),
        label: const Text('Veículo'),
      ),
      body: Carregador<Consulta<List<Veiculo>>>(
        key: _carregador,
        carregar: () => context.read<VeiculosService>().listar(id),
        construir: (context, consulta, _) {
          final veiculos = consulta.dados;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
            children: [
              AvisoOffline(consulta.salvoEm),
              if (veiculos.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Vazio(
                    icone: Icons.directions_car_outlined,
                    texto: 'Nenhum veículo cadastrado.\nToque em "+ Veículo" para adicionar.',
                  ),
                ),
              for (final v in veiculos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: Icon(v.categoria == 'A' ? Icons.two_wheeler : Icons.directions_car),
                      title: Text(v.ano == null ? v.modelo : '${v.modelo} ${v.ano}'),
                      subtitle: Text([nomesCategoria[v.categoria] ?? v.categoria, ?v.detalhes].join(' · ')),
                      onTap: () => _abrirFormulario(v),
                      trailing: IconButton(
                        tooltip: 'Excluir',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _excluir(v),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FormVeiculo extends StatefulWidget {
  const _FormVeiculo({this.veiculo});

  /// Nulo para cadastrar um novo.
  final Veiculo? veiculo;

  @override
  State<_FormVeiculo> createState() => _FormVeiculoState();
}

class _FormVeiculoState extends State<_FormVeiculo> {
  final _form = GlobalKey<FormState>();
  late final _modelo = TextEditingController(text: widget.veiculo?.modelo);
  late final _ano = TextEditingController(text: widget.veiculo?.ano?.toString());
  late final _detalhes = TextEditingController(text: widget.veiculo?.detalhes);
  late String _categoria = widget.veiculo?.categoria ?? 'B';
  bool _ocupado = false;

  @override
  void dispose() {
    for (final c in [_modelo, _ano, _detalhes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _ocupado = true);
    final detalhes = _detalhes.text.trim();
    // Edição parte do registro original para manter as colunas que a tela não mostra.
    final veiculo = (widget.veiculo ?? const Veiculo(modelo: '', categoria: 'B')).copiarCom(
      modelo: _modelo.text.trim(),
      categoria: _categoria,
      ano: int.tryParse(_ano.text.trim()),
      detalhes: detalhes.isEmpty ? null : detalhes,
    );
    try {
      final service = context.read<VeiculosService>();
      final instrutorId = context.read<Sessao>().usuarioId;
      if (veiculo.id == null) {
        await service.criar(instrutorId, veiculo);
      } else {
        await service.atualizar(instrutorId, veiculo);
      }
      if (!mounted) return;
      mostrarMensagem(context, veiculo.id == null ? 'Veículo cadastrado.' : 'Veículo atualizado.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.veiculo == null ? 'Novo veículo' : 'Editar veículo',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'B', label: Text('Carro (B)'), icon: Icon(Icons.directions_car)),
                  ButtonSegment(value: 'A', label: Text('Moto (A)'), icon: Icon(Icons.two_wheeler)),
                ],
                selected: {_categoria},
                onSelectionChanged: (s) => setState(() => _categoria = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _modelo,
                decoration: const InputDecoration(labelText: 'Modelo', hintText: 'Ex.: HB20 1.0'),
                validator: validarModelo,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ano,
                decoration: const InputDecoration(labelText: 'Ano (opcional)'),
                keyboardType: TextInputType.number,
                validator: validarAno,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detalhes,
                decoration: const InputDecoration(
                  labelText: 'Detalhes (opcional)',
                  hintText: 'Ex.: câmbio manual, duplo comando',
                ),
                maxLength: 200,
                validator: limiteDeTexto(200),
              ),
              const SizedBox(height: 8),
              BotaoAcao(texto: 'Salvar', ocupado: _ocupado, aoPressionar: _salvar),
            ],
          ),
        ),
      );
}
