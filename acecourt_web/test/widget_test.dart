import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:acecourt_web/main.dart';

void main() {
  testWidgets('O proprietário vê a quadra e o cliente da nova reserva', (
    tester,
  ) async {
    var reservations = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      final data = request.url.path == '/proprietario/reservas'
          ? reservations
          : [];
      return http.Response(jsonEncode(data), 200);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Dashboard(session: {'token': 'proprietario', 'nome': 'Arena'}),
        ),
      );
      await tester.pumpAndSettle();

      reservations = [
        {
          'id': '12',
          'status': 'pendente',
          'quadra': 'Central',
          'nome_cliente': 'Ana Silva',
        },
      ];
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notificações'));
      await tester.pumpAndSettle();

      expect(
        find.text('Reserva realizada na sua quadra Central por Ana Silva.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Quadra Livre apresenta os acessos principais', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1000));

    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AceCourt());
    await tester.pumpAndSettle();

    expect(find.text('Quadra Livre'), findsOneWidget);
    expect(find.text('Encontrar quadras'), findsOneWidget);
    expect(find.text('Consultar reserva'), findsOneWidget);
    expect(find.text('Entrar ou criar conta'), findsOneWidget);
    expect(find.text('Área do cliente'), findsNothing);
  });

  testWidgets('Cliente consulta reserva sem login', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1000));

    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AceCourt());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Consultar reserva'));
    await tester.tap(find.text('Consultar reserva'));
    await tester.pumpAndSettle();

    expect(find.text('Minha reserva'), findsOneWidget);
    expect(find.text('Telefone com DDD'), findsOneWidget);
    expect(find.text('Código individual de acesso'), findsOneWidget);
  });

  testWidgets('O sino mostra as boas-vindas e limpa o contador ao abrir', (
    tester,
  ) async {
    await tester.pumpWidget(const AceCourt());
    expect(
      tester.widget<Badge>(find.byType(Badge).first).isLabelVisible,
      isTrue,
    );

    await tester.tap(find.byTooltip('Notificações'));
    await tester.pumpAndSettle();

    expect(find.text('Boas-vindas!'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Badge>(find.byType(Badge).first).isLabelVisible,
      isFalse,
    );
  });

  testWidgets('Cancelamento de reserva paga exige confirmação com aviso', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await confirmCancellation(context, {
                  'quadra': 'Central',
                  'status': 'confirmada',
                  'inicio': '2026-12-09T15:00:00Z',
                  'fim': '2026-12-09T16:00:00Z',
                }, reasonRequired: false);
              },
              child: const Text('Cancelar reserva'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Cancelar reserva'));
    await tester.pumpAndSettle();
    expect(find.textContaining('não será reembolsado'), findsOneWidget);

    await tester.tap(find.text('Manter reserva'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.tap(find.text('Cancelar reserva'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar cancelamento'));
    await tester.pumpAndSettle();
    expect(result, '');
  });
}
