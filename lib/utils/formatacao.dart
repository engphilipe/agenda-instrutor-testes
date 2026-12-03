/// Formatação em pt-BR (datas sempre no fuso de São Paulo).
library;

import 'tempo.dart';

const _diasCurtos = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
const diasDaSemana = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

/// `seg, 03/11`
String formatarData(DateTime dataLocal) =>
    '${_diasCurtos[diaDaSemana(dataLocal)]}, ${_doisDigitos(dataLocal.day)}/${_doisDigitos(dataLocal.month)}';

/// `seg, 03/11 · 09:00–09:50`
String formatarAula(DateTime inicio) {
  final l = paraLocal(inicio);
  final f = l.add(duracaoAula);
  return '${formatarData(soData(l))} · ${_doisDigitos(l.hour)}:${_doisDigitos(l.minute)}–${_doisDigitos(f.hour)}:${_doisDigitos(f.minute)}';
}

/// `R$ 25,00`
String formatarMoeda(int centavos) {
  final reais = (centavos ~/ 100).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return 'R\$ $reais,${_doisDigitos(centavos % 100)}';
}

/// `(11) 98765-4321`
String formatarTelefone(String? digitos) {
  if (digitos == null || digitos.isEmpty) return '';
  if (digitos.length == 11) {
    return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 7)}-${digitos.substring(7)}';
  }
  if (digitos.length == 10) {
    return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 6)}-${digitos.substring(6)}';
  }
  return digitos;
}

const nomesCategoria = {'A': 'Moto (A)', 'B': 'Carro (B)'};

/// Tamanho para exibição (requisito 07): `532 B`, `48,3 KB`, `2,4 MB`.
///
/// O KB é arredondado antes de escolher a unidade: 1.048.575 bytes daria
/// "1024,0 KB", então vira "1,0 MB". Tamanho negativo não existe e é rejeitado.
String formatarTamanho(int bytes) {
  if (bytes < 0) throw ArgumentError.value(bytes, 'bytes', 'não pode ser negativo');
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  final kbArredondado = kb.toStringAsFixed(1);
  if (double.parse(kbArredondado) < 1024) return '${kbArredondado.replaceAll('.', ',')} KB';
  final mb = kb / 1024;
  final texto = mb == mb.roundToDouble() ? mb.toStringAsFixed(0) : mb.toStringAsFixed(1);
  return '${texto.replaceAll('.', ',')} MB';
}

/// `28/11/2026 14:05` (horário de Brasília)
String formatarDataHora(DateTime instante) {
  final l = paraLocal(instante);
  return '${_doisDigitos(l.day)}/${_doisDigitos(l.month)}/${l.year} '
      '${_doisDigitos(l.hour)}:${_doisDigitos(l.minute)}';
}
