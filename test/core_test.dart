import 'package:agenda_instrutor_flutter/utils/erros.dart';
import 'package:agenda_instrutor_flutter/utils/formatacao.dart';
import 'package:agenda_instrutor_flutter/utils/grade.dart';
import 'package:agenda_instrutor_flutter/utils/tempo.dart';
import 'package:agenda_instrutor_flutter/utils/validadores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tempo (São Paulo = UTC-3)', () {
    test('hora local vira instante UTC', () {
      final segunda = DateTime.utc(2030, 3, 4);
      expect(paraInstante(segunda, 9 * 60 + 50), DateTime.utc(2030, 3, 4, 12, 50));
      expect(diaDaSemana(segunda), 1);
      expect(diaDaSemana(DateTime.utc(2030, 3, 3)), 0);
    });

    test('instante perto da meia-noite UTC cai no dia anterior em SP', () {
      expect(hojeLocal(DateTime.utc(2030, 3, 5, 1)), DateTime.utc(2030, 3, 4));
    });

    test('datas e horas em texto', () {
      expect(dataIso(DateTime.utc(2030, 3, 4)), '2030-03-04');
      expect(lerData('2030-03-04'), DateTime.utc(2030, 3, 4));
      expect(lerHora('08:10:00'), 490);
      expect(horaTexto(490), '08:10');
    });

    test('grade de 50 em 50 minutos, de 04:00 a 22:20 (igual ao banco)', () {
      expect(horariosDaGrade, hasLength(23));
      expect(horariosDaGrade.take(3).map(horaTexto), ['04:00', '04:50', '05:40']);
      expect(horaTexto(horariosDaGrade.last), '22:20');
    });
  });

  group('grade', () {
    final segunda = DateTime.utc(2030, 3, 4);
    final antes = DateTime.utc(2030, 3, 1);
    // 08:10 até 11:30 → abre 08:10, 09:00, 09:50 e 10:40.
    const regras = [Regra(1, 490, 690)];

    test('regra semanal abre horários; bloqueio fecha; extra abre; aula ocupa', () {
      final grade = gradeDoDia(
        segunda,
        regras: regras,
        excecoes: [
          Excecao(segunda, 590, 640, 'bloqueio'),
          Excecao(segunda, 840, 890, 'extra'),
        ],
        ocupados: [Intervalo(paraInstante(segunda, 540), paraInstante(segunda, 540).add(duracaoAula))],
        agora: antes,
      );
      EstadoHorario estado(int h) => grade.firstWhere((x) => x.hora == h).estado;

      expect(grade, hasLength(23));
      expect(estado(490), EstadoHorario.livre);
      expect(estado(540), EstadoHorario.ocupado);
      expect(estado(590), EstadoHorario.fechado);
      expect(estado(640), EstadoHorario.livre);
      expect(estado(690), EstadoHorario.fechado);
      expect(estado(840), EstadoHorario.livre);
    });

    test('horário que já começou não é agendável', () {
      final grade = gradeDoDia(
        segunda,
        regras: regras,
        excecoes: const [],
        ocupados: const [],
        agora: paraInstante(segunda, 540),
      );
      expect(grade.firstWhere((x) => x.hora == 540).estado, EstadoHorario.passado);
      expect(grade.firstWhere((x) => x.hora == 590).estado, EstadoHorario.livre);
    });

    test('semana padrão ↔ regras agrupa horários consecutivos', () {
      final regras = regrasDaSemana({1: {490, 540, 590, 840}, 3: {}});
      expect(regras.map((r) => r.toJson()), [
        {'dia_semana': 1, 'hora_inicio': '08:10', 'hora_fim': '10:40'},
        {'dia_semana': 1, 'hora_inicio': '14:00', 'hora_fim': '14:50'},
      ]);
      expect(semanaDasRegras(regras)[1], {490, 540, 590, 840});
      expect(semanaDasRegras(regras)[3], isEmpty);
    });

    test('última aula do dia fecha a regra em 23:10', () {
      expect(regrasDaSemana({2: {1340}}).single.toJson()['hora_fim'], '23:10');
    });
  });

  group('validadores', () {
    test('e-mail', () {
      expect(validarEmail('ana@exemplo.com'), isNull);
      expect(validarEmail('ana@'), isNotNull);
      expect(validarEmail(''), isNotNull);
    });

    test('senha exige 8 caracteres com letras e números', () {
      expect(validarSenha('abc12345'), isNull);
      expect(validarSenha('abcdefgh'), isNotNull);
      expect(validarSenha('1234567'), isNotNull);
    });

    test('telefone com DDD', () {
      expect(validarTelefone(''), isNull);
      expect(validarTelefone('', opcional: false), isNotNull);
      expect(validarTelefone('(11) 98765-4321'), isNull);
      expect(validarTelefone('98765'), isNotNull);
    });

    test('CEP e taxa', () {
      expect(validarCep('01310-100'), isNull);
      expect(validarCep('0131'), isNotNull);
      expect(validarTaxa('25,50'), isNull);
      expect(validarTaxa('-1'), isNotNull);
      expect(reaisParaCentavos('25,50'), 2550);
    });

    test('veículo', () {
      expect(validarModelo('H'), isNotNull);
      expect(validarModelo('HB20'), isNull);
      expect(validarAno(''), isNull);
      expect(validarAno('1975'), isNotNull);
      expect(validarAno('2022'), isNull);
    });
  });

  group('formatação', () {
    test('busca sem acento', () {
      expect(semAcento('São José dos Pinhais'), 'sao jose dos pinhais');
    });

    test('moeda, telefone e aula', () {
      expect(formatarMoeda(123456), r'R$ 1.234,56');
      expect(formatarTelefone('11987654321'), '(11) 98765-4321');
      expect(formatarAula(DateTime.utc(2030, 3, 4, 12)), 'seg, 04/03 · 09:00–09:50');
    });
  });

  group('erros', () {
    test('código de regra do banco vira mensagem em português', () {
      final e = erroDaResposta(400, {'code': 'P0001', 'message': 'PRAZO_CANCELAMENTO_EXPIRADO'});
      expect(e.codigo, 'PRAZO_CANCELAMENTO_EXPIRADO');
      expect(e.mensagem, contains('2 horas'));
    });

    test('erros do Auth, de formato e do servidor', () {
      expect(erroDaResposta(400, {'error_code': 'invalid_credentials'}).mensagem,
          'E-mail ou senha incorretos.');
      expect(erroDaResposta(400, {'code': '23514'}).tipo, TipoErro.validacao);
      expect(erroDaResposta(503, null).tipo, TipoErro.servico);
    });
  });
}
