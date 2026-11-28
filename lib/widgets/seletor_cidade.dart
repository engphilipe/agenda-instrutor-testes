import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cidade.dart';
import '../services/perfil_service.dart';
import 'comuns.dart';

/// Campo de cidade com busca por digitação nos 5.571 municípios do IBGE.
class SeletorCidade extends StatefulWidget {
  const SeletorCidade({
    super.key,
    required this.aoEscolher,
    this.inicial,
    this.rotulo = 'Cidade',
    this.obrigatorio = false,
    this.limparAoEscolher = false,
  });

  final Cidade? inicial;
  final ValueChanged<Cidade?> aoEscolher;
  final String rotulo;
  final bool obrigatorio;

  /// Para listas (ex.: "adicionar cidade"): o campo volta a ficar vazio.
  final bool limparAoEscolher;

  @override
  State<SeletorCidade> createState() => _SeletorCidadeState();
}

class _SeletorCidadeState extends State<SeletorCidade> {
  Cidade? _escolhida;
  String? _erroBusca;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _escolhida = widget.inicial;
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  /// Espera a pessoa parar de digitar antes de consultar o servidor.
  Future<List<Cidade>> _buscar(String termo) {
    _espera?.cancel();
    final resultado = Completer<List<Cidade>>();
    _espera = Timer(const Duration(milliseconds: 300), () async {
      try {
        final cidades = await context.read<PerfilService>().buscarCidades(termo);
        if (mounted && _erroBusca != null) setState(() => _erroBusca = null);
        resultado.complete(cidades);
      } catch (e) {
        if (mounted) setState(() => _erroBusca = mensagemDe(e));
        resultado.complete(const []);
      }
    });
    return resultado.future;
  }

  @override
  Widget build(BuildContext context) => Autocomplete<Cidade>(
        initialValue: TextEditingValue(text: widget.inicial?.toString() ?? ''),
        displayStringForOption: (c) => c.toString(),
        optionsBuilder: (valor) {
          if (valor.text == _escolhida?.toString()) return const [];
          return _buscar(valor.text);
        },
        onSelected: (cidade) {
          _escolhida = cidade;
          widget.aoEscolher(cidade);
        },
        fieldViewBuilder: (context, controller, foco, enviar) {
          if (widget.limparAoEscolher && _escolhida != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              controller.clear();
              _escolhida = null;
            });
          }
          return TextFormField(
            controller: controller,
            focusNode: foco,
            decoration: InputDecoration(
              labelText: widget.rotulo,
              hintText: 'Digite o nome da cidade',
              prefixIcon: const Icon(Icons.location_city),
              errorText: _erroBusca,
              suffixIcon: controller.text.isEmpty || widget.limparAoEscolher
                  ? null
                  : IconButton(
                      tooltip: 'Limpar',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        _escolhida = null;
                        widget.aoEscolher(null);
                      },
                    ),
            ),
            onChanged: (texto) {
              // Texto editado à mão deixa de valer como cidade escolhida.
              if (_escolhida != null && texto != _escolhida.toString()) {
                _escolhida = null;
                widget.aoEscolher(null);
              }
            },
            validator: (_) => widget.obrigatorio && _escolhida == null
                ? 'Escolha a cidade na lista'
                : null,
          );
        },
      );
}
