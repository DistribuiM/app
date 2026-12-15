import 'package:app_distribuim/core/di/injection_container.dart';
import 'package:app_distribuim/features/auth/domain/entities/usuario.dart';
import 'package:app_distribuim/features/auth/presentation/cubit/session_cubit.dart';
import 'package:app_distribuim/features/auth/presentation/cubit/session_state.dart';
import 'package:app_distribuim/features/clients/domain/entities/cliente.dart';
import 'package:app_distribuim/features/clients/domain/entities/endereco.dart';
import 'package:app_distribuim/features/clients/presentation/cubit/client_delete_cubit.dart';
import 'package:app_distribuim/features/clients/presentation/cubit/client_delete_state.dart';
import 'package:app_distribuim/features/clients/presentation/pages/client_details.dart';
import 'package:app_distribuim/features/deliveries/presentation/cubit/client_deliveries_cubit.dart';
import 'package:app_distribuim/features/deliveries/presentation/cubit/delivery_list_state.dart';
import 'package:app_distribuim/features/deliveries/domain/entities/entrega.dart';
import 'package:app_distribuim/features/payments/domain/entities/pagamento.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockClientDeleteCubit extends MockCubit<ClientDeleteState>
    implements ClientDeleteCubit {}

class MockClientDeliveriesCubit extends MockCubit<DeliveryListState>
    implements ClientDeliveriesCubit {}

class MockSessionCubit extends MockCubit<SessionState>
    implements SessionCubit {}

void main() {
  setUp(() async {
    await getIt.reset();
  });

  tearDown(() async {
    await getIt.reset();
  });

  final cliente = Cliente(
    id: 'cliente-1',
    nome: 'Cliente',
    telefone: '11999999999',
    endereco: Endereco(rua: 'Rua A', complemento: '', cidade: 'Cidade'),
    saldoPendente: 0,
    idMotoristaResp: 'motorista-1',
    nomeMotoristaResp: 'Motorista',
  );

  Usuario usuario(CargoUsuario cargo) => Usuario(
    id: 'usuario@example.com',
    nome: 'Usuario',
    email: 'usuario@example.com',
    cargo: cargo,
  );

  Future<void> renderPage(
    WidgetTester tester, {
    required CargoUsuario cargo,
    Cliente? clienteExibido,
    List<Entrega> entregas = const [],
    List<Pagamento> pagamentos = const [],
  }) async {
    final sessionCubit = MockSessionCubit();
    whenListen(
      sessionCubit,
      const Stream<SessionState>.empty(),
      initialState: SessionAuthenticated(usuario(cargo)),
    );

    final deleteCubit = MockClientDeleteCubit();
    whenListen(
      deleteCubit,
      const Stream<ClientDeleteState>.empty(),
      initialState: ClientDeleteInitial(),
    );
    getIt.registerFactory<ClientDeleteCubit>(() => deleteCubit);

    final deliveriesCubit = MockClientDeliveriesCubit();
    when(
      () => deliveriesCubit.ouvirEntregasDoCliente('cliente-1'),
    ).thenReturn(null);
    whenListen(
      deliveriesCubit,
      const Stream<DeliveryListState>.empty(),
      initialState: DeliveryListLoaded(
        entregas,
        pagamentos: pagamentos,
      ),
    );
    getIt.registerFactory<ClientDeliveriesCubit>(() => deliveriesCubit);

    await tester.pumpWidget(
      BlocProvider<SessionCubit>.value(
        value: sessionCubit,
        child: MaterialApp(
          home: ClientePage(cliente: clienteExibido ?? cliente),
        ),
      ),
    );
  }

  testWidgets('exibe opção de exclusão para admin', (tester) async {
    await renderPage(tester, cargo: CargoUsuario.admin);

    expect(find.byTooltip('Opções do cliente'), findsOneWidget);
    expect(find.byTooltip('Sair'), findsOneWidget);
  });

  testWidgets('admin precisa confirmar a exclusão do cliente', (tester) async {
    await renderPage(tester, cargo: CargoUsuario.admin);

    await tester.tap(find.byTooltip('Opções do cliente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir cliente'));
    await tester.pumpAndSettle();

    expect(find.text('Excluir cliente?'), findsOneWidget);
  });

  testWidgets('oculta opção de exclusão para motorista', (tester) async {
    await renderPage(tester, cargo: CargoUsuario.motorista);

    expect(find.byTooltip('Opções do cliente'), findsNothing);
    expect(find.byTooltip('Sair'), findsOneWidget);
  });

  testWidgets('mostra vendas a prazo permitidas com título e ícone', (
    tester,
  ) async {
    await renderPage(tester, cargo: CargoUsuario.motorista);

    expect(find.text('Vendas a prazo'), findsOneWidget);
    expect(find.text('Permitidas'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('mostra vendas a prazo proibidas com título e ícone', (
    tester,
  ) async {
    final clienteSemPrazo = Cliente(
      id: cliente.id,
      nome: cliente.nome,
      telefone: cliente.telefone,
      endereco: cliente.endereco,
      saldoPendente: cliente.saldoPendente,
      idMotoristaResp: cliente.idMotoristaResp,
      nomeMotoristaResp: cliente.nomeMotoristaResp,
      permiteVendasAPrazo: false,
    );
    await renderPage(
      tester,
      cargo: CargoUsuario.motorista,
      clienteExibido: clienteSemPrazo,
    );

    expect(find.text('Vendas a prazo'), findsOneWidget);
    expect(find.text('Não permitidas'), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
  });

  testWidgets('exibe pagamentos avulsos do cliente na tabela de Entregas', (
    tester,
  ) async {
    final pagamento = Pagamento(
      id: 'pagamento-1',
      data: '24/11/2026',
      idMotorista: 'motorista-1',
      nomeMotorista: 'Motorista',
      idCliente: cliente.id,
      nomeCliente: cliente.nome,
      cidadeCliente: cliente.endereco.cidade,
      valor: 35,
      formaPagamento: 'Dinheiro',
    );
    await renderPage(
      tester,
      cargo: CargoUsuario.motorista,
      pagamentos: [pagamento],
    );

    expect(find.text('Entregas'), findsOneWidget);
    expect(find.text('Pagamento'), findsOneWidget);
    expect(find.text(pagamento.data), findsOneWidget);
    expect(find.text('R\$35.00'), findsOneWidget);
    expect(find.text('Dinheiro'), findsOneWidget);
  });

  testWidgets('exibe valor pago zero com a cor padrão do texto', (
    tester,
  ) async {
    final entregaSemPagamento = Entrega(
      id: 'entrega-1',
      dataEntrega: '24/11/2026',
      idMotorista: 'motorista-1',
      nomeMotorista: 'Motorista',
      idCliente: cliente.id,
      nomeCliente: cliente.nome,
      cidadeCliente: cliente.endereco.cidade,
      quantidadeSacos: 3,
      precoUnitario: 90,
      valorPago: 0,
      valorPendente: 270,
      formaPagamento: 'Nenhum',
      pago: false,
      entregue: true,
      observacao: '',
    );
    await renderPage(
      tester,
      cargo: CargoUsuario.motorista,
      entregas: [entregaSemPagamento],
    );

    expect(
      tester
          .widgetList<Text>(find.text('R\$0.00'))
          .any((text) => text.style?.color == null),
      isTrue,
    );
  });
}
