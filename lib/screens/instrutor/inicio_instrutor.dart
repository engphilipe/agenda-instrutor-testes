import 'package:flutter/material.dart';

import '../../chaves.dart';
import '../perfil/perfil_tela.dart';
import 'agenda_tela.dart';
import 'documentos_tela.dart';
import 'semana_padrao_tela.dart';
import 'veiculos_tela.dart';

/// Telas do app: agenda do dia, horários da semana, veículos, documentos e perfil.
class InicioInstrutor extends StatefulWidget {
  const InicioInstrutor({super.key});

  @override
  State<InicioInstrutor> createState() => _InicioInstrutorState();
}

class _InicioInstrutorState extends State<InicioInstrutor> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (_aba) {
      0 => const AgendaTela(),
      1 => const SemanaPadraoTela(),
      2 => const VeiculosTela(),
      3 => const DocumentosTela(),
      _ => const PerfilTela(),
    },
    bottomNavigationBar: NavigationBar(
      selectedIndex: _aba,
      onDestinationSelected: (i) => setState(() => _aba = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.calendar_today_outlined),
          selectedIcon: Icon(Icons.calendar_today),
          label: 'Agenda',
        ),
        NavigationDestination(
          icon: Icon(Icons.schedule_outlined),
          selectedIcon: Icon(Icons.schedule),
          label: 'Horários',
        ),
        NavigationDestination(
          icon: Icon(Icons.directions_car_outlined),
          selectedIcon: Icon(Icons.directions_car),
          label: 'Veículos',
        ),
        NavigationDestination(
          key: Chaves.abaDocumentos,
          icon: Icon(Icons.upload_file_outlined),
          selectedIcon: Icon(Icons.upload_file),
          label: 'Documentos',
        ),
        NavigationDestination(
          key: Chaves.abaPerfil,
          icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
      ],
    ),
  );
}
