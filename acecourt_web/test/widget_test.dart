import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import '../lib/main.dart';

void main() {
  testWidgets('AceCourt apresenta os acessos principais', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1000));

    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AceCourt());
    await tester.pumpAndSettle();

    expect(find.text('AceCourt'), findsOneWidget);
    expect(find.text('Encontrar quadras'), findsOneWidget);
    expect(find.text('Consultar reserva'), findsOneWidget);
    expect(find.text('Entrar ou criar conta'), findsOneWidget);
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
}
