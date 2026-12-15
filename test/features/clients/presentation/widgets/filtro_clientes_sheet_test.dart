import 'package:app_distribuim/features/clients/presentation/models/cliente_filtro.dart';
import 'package:app_distribuim/features/clients/presentation/widgets/filtro_clientes_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('aplica critérios usando rótulos únicos de motoristas', (
    tester,
  ) async {
    ClienteFiltro? resultado;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                resultado = await showModalBottomSheet<ClienteFiltro>(
                  context: context,
                  builder: (_) => const FiltroClientesSheet(
                    filtroAtual: ClienteFiltro(),
                    cidades: ['Santos'],
                    motoristas: {
                      'ana@example.com': 'Ana',
                      'ana2@example.com': 'Ana',
                    },
                  ),
                );
              },
              child: const Text('Abrir filtros'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir filtros'));
    await tester.pumpAndSettle();

    final dropdowns = find.byType(DropdownButton<String?>);
    await tester.tap(dropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Santos').last);
    await tester.pumpAndSettle();

    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    expect(find.text('Ana (ana@example.com)'), findsOneWidget);
    await tester.tap(find.text('Ana (ana@example.com)').last);
    await tester.pumpAndSettle();

    final vendaAPrazo = find.byType(DropdownButton<bool?>);
    await tester.ensureVisible(vendaAPrazo);
    await tester.pumpAndSettle();
    await tester.tap(vendaAPrazo);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Permite').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Aplicar'));
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(resultado?.cidade, 'Santos');
    expect(resultado?.idMotorista, 'ana@example.com');
    expect(resultado?.permiteVendasAPrazo, isTrue);
  });

  testWidgets('limpa todos os critérios ao selecionar Limpar', (tester) async {
    ClienteFiltro? resultado;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                resultado = await showModalBottomSheet<ClienteFiltro>(
                  context: context,
                  builder: (_) => const FiltroClientesSheet(
                    filtroAtual: ClienteFiltro(
                      cidade: 'Santos',
                      idMotorista: 'ana@example.com',
                      permiteVendasAPrazo: true,
                    ),
                    cidades: ['Santos'],
                    motoristas: {'ana@example.com': 'Ana'},
                  ),
                );
              },
              child: const Text('Abrir filtros'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpar'));
    await tester.pumpAndSettle();

    expect(resultado?.cidade, isNull);
    expect(resultado?.idMotorista, isNull);
    expect(resultado?.permiteVendasAPrazo, isNull);
  });
}
