/// Datas e horas no fuso de São Paulo.
///
/// O banco guarda instantes em UTC; a agenda é pensada em hora local de
/// America/Sao_Paulo, que é UTC-3 o ano todo (sem horário de verão desde 2019).
///
/// Convenções:
/// - "data local" é um `DateTime.utc(ano, mes, dia)` cujos campos representam o
///   dia no calendário de São Paulo;
/// - horários da agenda são minutos desde a meia-noite local (08:20 → 500).
library;

const _offset = Duration(hours: -3);

/// Aulas de 50 minutos, uma logo depois da outra.
const duracaoAula = Duration(minutes: 50);

/// Grade do dia (mesma regra de `public.inicio_na_grade` no banco):
/// 04:00, 04:50, 05:40, … 22:20 (23 horários).
final horariosDaGrade = [for (var m = 240; m <= 1340; m += 50) m];

/// Aluno só cancela até 2 h antes do início.
const antecedenciaCancelamento = Duration(hours: 2);

/// Instante → relógio de São Paulo (campos do DateTime são a hora local).
DateTime paraLocal(DateTime instante) => instante.toUtc().add(_offset);

/// Data local + minutos do dia → instante UTC.
DateTime paraInstante(DateTime dataLocal, int minutos) =>
    DateTime.utc(dataLocal.year, dataLocal.month, dataLocal.day)
        .add(Duration(minutes: minutos))
        .subtract(_offset);

/// Dia de hoje em São Paulo.
DateTime hojeLocal([DateTime? agora]) => soData(paraLocal(agora ?? DateTime.now()));

/// Só a data (meia-noite), em UTC para não sofrer horário de verão: as datas
/// do app representam dias de São Paulo, não instantes.
DateTime soData(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Soma dias pelo calendário (e não por 24 h), mantendo a data à meia-noite.
DateTime somarDias(DateTime dataLocal, int dias) =>
    DateTime.utc(dataLocal.year, dataLocal.month, dataLocal.day + dias);

/// 0 = domingo … 6 = sábado (mesma convenção do banco).
int diaDaSemana(DateTime dataLocal) => dataLocal.weekday % 7;

/// `2026-10-30`
String dataIso(DateTime dataLocal) =>
    '${dataLocal.year.toString().padLeft(4, '0')}-'
    '${dataLocal.month.toString().padLeft(2, '0')}-'
    '${dataLocal.day.toString().padLeft(2, '0')}';

/// Lê uma data `AAAA-MM-DD` do banco como dia local (sem fuso).
DateTime lerData(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

/// `"08:20:00"` → 500
int lerHora(String hora) {
  final p = hora.split(':').map(int.parse).toList();
  return p[0] * 60 + p[1];
}

/// 500 → `"08:20"`
String horaTexto(int minutos) =>
    '${(minutos ~/ 60).toString().padLeft(2, '0')}:${(minutos % 60).toString().padLeft(2, '0')}';
