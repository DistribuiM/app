import 'package:app_distribuim/features/auth/domain/entities/usuario.dart';
import 'package:app_distribuim/features/auth/presentation/cubit/session_cubit.dart';
import 'package:app_distribuim/features/auth/presentation/cubit/session_state.dart';
import 'package:app_distribuim/features/home/presentation/widgets/app_drawer.dart';
import 'package:app_distribuim/core/widgets/custom_appbar.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class MockSessionCubit extends MockCubit<SessionState>
    implements SessionCubit {}

void main() {
  final usuario = Usuario(
    id: 'motorista@example.com',
    nome: 'Motorista',
    email: 'motorista@example.com',
    cargo: CargoUsuario.motorista,
  );

  testWidgets('exibe dados da sessão e confirma antes de sair', (tester) async {
    final sessionCubit = MockSessionCubit();
    whenListen(
      sessionCubit,
      const Stream<SessionState>.empty(),
      initialState: SessionAuthenticated(usuario),
    );
    when(() => sessionCubit.signOut()).thenAnswer((_) async {});

    final scaffoldKey = GlobalKey<ScaffoldState>();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            key: scaffoldKey,
            appBar: CustomAppBar(
              title: 'Clientes',
              onMenuPressed: () => scaffoldKey.currentState?.openDrawer(),
            ),
            drawer: AppDrawer(usuario: usuario),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<SessionCubit>.value(
        value: sessionCubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    expect(find.byTooltip('Sair'), findsNothing);
    await tester.tap(find.byTooltip('Abrir menu'));
    await tester.pumpAndSettle();
    expect(find.text(usuario.nome), findsOneWidget);
    expect(find.text(usuario.email), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/images/logo.png')),
      findsOneWidget,
    );
    expect(find.byType(CircleAvatar), findsNothing);
    expect(
      tester.widget<Drawer>(find.byType(Drawer)).shape,
      const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    );

    await tester.tap(find.byKey(const ValueKey('drawer-logout')));
    await tester.pumpAndSettle();
    expect(find.text('Deseja realmente sair da sua conta?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    verifyNever(() => sessionCubit.signOut());

    await tester.tap(find.byKey(const ValueKey('drawer-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair').last);
    await tester.pumpAndSettle();
    verify(() => sessionCubit.signOut()).called(1);
  });
}
