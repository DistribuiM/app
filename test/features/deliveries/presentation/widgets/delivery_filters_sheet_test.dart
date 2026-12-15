import 'package:app_distribuim/features/clients/domain/entities/cliente.dart';
import 'package:app_distribuim/features/clients/domain/entities/endereco.dart';
import 'package:app_distribuim/features/deliveries/domain/entities/entrega.dart';
import 'package:app_distribuim/features/deliveries/domain/entities/filtros_entrega.dart';
import 'package:app_distribuim/features/deliveries/presentation/widgets/delivery_filters_sheet.dart';
import 'package:app_distribuim/features/payments/domain/entities/pagamento.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final entregas = [
    Entrega(
      id: 'entrega-1',
      dataEntrega: '25/11/2026',
      idMotorista: 'motorista-1',
      nomeMotorista: 'Motorista',
      idCliente: 'cliente-1',
      nomeCliente: 'Cliente',
      cidadeCliente: 'Santos',
      quantidadeSacos: 2,
      precoUnitario: 80,
      valorPago: 100,
      valorPendente: 60,
      formaPagamento: 'Pix',
      pago: false,
      entregue: true,
      observacao: '',
    ),
    Entrega(
      id: 'entrega-2',
      dataEntrega: '27/11/2026',
      idMotorista: 'motorista-1',
      nomeMotorista: 'Motorista',
      idCliente: 'cliente-3',
      nomeCliente: 'Cliente',
      cidadeCliente: 'Santos',
      quantidadeSacos: 1,
      precoUnitario: 80,
      valorPago: 80,
      valorPendente: 0,
      formaPagamento: 'Pix',
      pago: true,
      entregue: true,
      observacao: '',
    ),
  ];
  final pagamentos = [
    Pagamento(
      id: 'pagamento-1',
      data: '26/11/2026',
      idMotorista: 'motorista-2',
      nomeMotorista: 'Outro Motorista',
      idCliente: 'cliente-2',
      nomeCliente: 'Outro Cliente',
      cidadeCliente: 'Guarujá',
      valor: 35,
      formaPagamento: 'Dinheiro',
    ),
  ];
  final clientes = {
    'cliente-1': Cliente(
      id: 'cliente-1',
      nome: 'Cliente',
      telefone: '11999990001',
      endereco: Endereco(rua: '', complemento: '', cidade: 'Santos'),
      saldoPendente: 0,
      idMotoristaResp: 'motorista-1',
      nomeMotoristaResp: 'Motorista',
    ),
    'cliente-2': Cliente(
      id: 'cliente-2',
      nome: 'Outro Cliente',
      telefone: '11999990002',
      endereco: Endereco(rua: '', complemento: '', cidade: 'Guarujá'),
      saldoPendente: 0,
      idMotoristaResp: 'motorista-1',
      nomeMotoristaResp: 'Motorista',
    ),
    'cliente-3': Cliente(
      id: 'cliente-3',
      nome: 'Cliente',
      telefone: '11999990003',
      endereco: Endereco(rua: '', complemento: '', cidade: 'Santos'),
      saldoPendente: 0,
      idMotoristaResp: 'motorista-1',
      nomeMotoristaResp: 'Motorista',
    ),
  };

  testWidgets('apresenta todos os critérios de filtro solicitados', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => DeliveryFiltersSheet(
                    entregas: entregas,
                    pagamentos: pagamentos,
                    clientes: clientes,
                    filtrosIniciais: const FiltrosEntrega(),
                    onApply: (_) {},
                  ),
                ),
                child: const Text('Abrir filtros'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir filtros'));
    await tester.pumpAndSettle();

    for (final texto in [
      'Filtros',
      'Data inicial',
      'Data final',
      'Motorista',
      'Cliente',
      'Forma de pagamento',
      'Tipo de formulário',
      'Cidade da entrega',
      'Quantidade de sacos',
      'Valor pago',
      'Limpar',
      'Aplicar',
    ]) {
      await tester.ensureVisible(find.text(texto));
      expect(find.text(texto), findsWidgets);
    }

    final camposTexto = find.byType(DropdownButton<String?>);
    final cliente = camposTexto.at(1);
    await tester.ensureVisible(cliente);
    await tester.tap(cliente);
    await tester.pumpAndSettle();
    expect(find.text('Cliente - Santos (11999990001)'), findsOneWidget);
    expect(find.text('Cliente - Santos (11999990003)'), findsOneWidget);
    await tester.tap(find.text('Cliente - Santos (11999990003)').last);
    await tester.pumpAndSettle();

    final tipoFormulario = find.byType(DropdownButton<TipoFormularioEntrega?>);
    await tester.ensureVisible(tipoFormulario);
    await tester.tap(tipoFormulario);
    await tester.pumpAndSettle();
    expect(find.text('Pagamento'), findsOneWidget);
    await tester.tap(find.text('Pagamento').last);
    await tester.pumpAndSettle();

    final formaPagamento = camposTexto.at(2);
    await tester.tap(formaPagamento);
    await tester.pumpAndSettle();
    expect(find.text('Dinheiro'), findsOneWidget);
    await tester.tap(find.text('Dinheiro').last);
    await tester.pumpAndSettle();

    final cidade = camposTexto.at(3);
    await tester.tap(cidade);
    await tester.pumpAndSettle();
    expect(find.text('Guarujá'), findsOneWidget);
    await tester.tap(find.text('Guarujá').last);
    await tester.pumpAndSettle();
  });
}
