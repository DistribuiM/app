import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/widgets/custom_appbar.dart';
import '../../../auth/presentation/cubit/session_cubit.dart';
import '../../../auth/presentation/cubit/session_state.dart';
import '../../domain/entities/entrega.dart';
import '../cubit/delivery_delete_cubit.dart';
import '../cubit/delivery_delete_state.dart';
import '../cubit/delivery_details_cubit.dart';
import '../cubit/delivery_details_state.dart';

class EntregaPage extends StatelessWidget {
  const EntregaPage({super.key, required this.entrega});

  final Entrega entrega;

  @override
  Widget build(BuildContext context) {
    final sessionState = context.watch<SessionCubit>().state;
    final usuario = sessionState is SessionAuthenticated
        ? sessionState.usuario
        : null;

    return BlocProvider<DeliveryDeleteCubit>(
      create: (_) => getIt<DeliveryDeleteCubit>(),
      child: BlocListener<DeliveryDeleteCubit, DeliveryDeleteState>(
        listener: (context, state) {
          if (state is DeliveryDeleteSuccess) {
            context.pop();
          } else if (state is DeliveryDeleteError) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        child: BlocProvider(
          create: (_) => getIt<DeliveryDetailsCubit>()..ouvirEntrega(entrega),
          child: BlocBuilder<DeliveryDetailsCubit, DeliveryDetailsState>(
            builder: (context, state) {
              final entregaAtual = state is DeliveryDetailsLoaded
                  ? state.entrega
                  : null;
              final podeEditar =
                  entregaAtual != null &&
                  usuario != null &&
                  (usuario.isAdmin || entregaAtual.idMotorista == usuario.id);

              return Scaffold(
                backgroundColor: const Color(0xFFF7F8F5),
                appBar: CustomAppBar(
                  title: 'Detalhe da Entrega',
                  leading: true,
                  actions: [
                    if (entregaAtual != null && usuario?.isAdmin == true)
                      BlocBuilder<DeliveryDeleteCubit, DeliveryDeleteState>(
                        builder: (context, deleteState) {
                          if (deleteState is DeliveryDeleteLoading) {
                            return const IconButton(
                              onPressed: null,
                              tooltip: 'Excluindo entrega',
                              icon: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                            );
                          }

                          return PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.white,
                            ),
                            tooltip: 'Opções da entrega',
                            onSelected: (opcao) async {
                              if (opcao != 'excluir') return;
                              final confirmar = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Excluir entrega?'),
                                  content: const Text(
                                    'Esta ação não pode ser desfeita.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => dialogContext.pop(false),
                                      child: const Text('Cancelar'),
                                    ),
                                    TextButton(
                                      onPressed: () => dialogContext.pop(true),
                                      child: const Text(
                                        'Excluir',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmar != true || !context.mounted) {
                                return;
                              }
                              final atual = context.read<SessionCubit>().state;
                              if (atual is SessionAuthenticated) {
                                context
                                    .read<DeliveryDeleteCubit>()
                                    .excluirEntrega(
                                      atual.usuario,
                                      entregaAtual.id,
                                    );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'excluir',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Excluir entrega',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
                body: SafeArea(
                  child: switch (state) {
                    DeliveryDetailsLoaded loaded => _buildEntregaContent(
                      loaded.entrega,
                      loaded,
                    ),
                    DeliveryDetailsNotFound() => const Center(
                      child: Text('Entrega não encontrada'),
                    ),
                    DeliveryDetailsError(:final message) => Center(
                      child: Text(
                        message,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                    DeliveryDetailsInitial() => const SizedBox.shrink(),
                  },
                ),
                floatingActionButton: podeEditar
                    ? FloatingActionButton(
                        backgroundColor: Colors.green[700],
                        foregroundColor: Colors.white,
                        tooltip: 'Editar entrega',
                        onPressed: () => context.push(
                          '/deliveries/${entregaAtual.id}/edit',
                          extra: entregaAtual,
                        ),
                        child: const Icon(Icons.edit),
                      )
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEntregaContent(Entrega entrega, DeliveryDetailsLoaded estado) {
    final corPagamento = entrega.pago ? Colors.green[700] : Colors.red[700];
    final corValorPago = entrega.valorPago == 0 ? null : corPagamento;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Label(text: 'Cliente'),
          Row(
            children: [
              Icon(Icons.person, color: Colors.green[700], size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  estado.cliente?.nome ?? entrega.nomeCliente,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Cidade'),
          Text(
            estado.cliente?.endereco.cidade ?? entrega.cidadeCliente,
            style: const TextStyle(fontSize: 16),
          ),
          const Divider(),
          const SizedBox(height: 12),
          const _Label(text: 'Data da Entrega'),
          Text(entrega.dataEntrega, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 20),
          const _Label(text: 'Motorista'),
          Row(
            children: [
              Icon(Icons.local_shipping, color: Colors.green[700]),
              const SizedBox(width: 8),
              Text(
                entrega.nomeMotorista,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Quantidade de Sacos'),
          Text(
            '${entrega.quantidadeSacos}',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Preço Unitário'),
          Text(
            'R\$${entrega.precoUnitario.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Valor Total'),
          Text(
            'R\$${entrega.valorTotal.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const Divider(),
          const SizedBox(height: 12),
          const _Label(text: 'Forma de Pagamento'),
          Text(entrega.formaPagamento, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 20),
          const _Label(text: 'Valor Pago'),
          Text(
            'R\$${entrega.valorPago.toStringAsFixed(2)}',
            style: TextStyle(fontSize: 16, color: corValorPago),
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Valor Pendente'),
          Text(
            'R\$${entrega.valorPendente.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: corPagamento,
            ),
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Situação do Pagamento'),
          Text(
            entrega.pago ? 'Pago' : 'Pendente',
            style: TextStyle(fontSize: 16, color: corPagamento),
          ),
          const SizedBox(height: 20),
          const _Label(text: 'Situação da Entrega'),
          Text(
            entrega.entregue ? 'Entregue' : 'Não entregue',
            style: const TextStyle(fontSize: 16),
          ),
          if (entrega.temComprovante) ...[
            const Divider(),
            const SizedBox(height: 12),
            const _Label(text: 'Comprovante'),
            if (estado.comprovanteBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  estado.comprovanteBytes!,
                  fit: BoxFit.contain,
                ),
              )
            else if (estado.comprovanteErro != null)
              Text(
                estado.comprovanteErro!,
                style: const TextStyle(color: Colors.red),
              )
            else
              const Text(
                'Carregando comprovante...',
                style: TextStyle(color: Colors.grey),
              ),
            const SizedBox(height: 20),
          ],
          if (entrega.observacao.trim().isNotEmpty) ...[
            const Divider(),
            const SizedBox(height: 12),
            const _Label(text: 'Observação'),
            Text(entrega.observacao, style: const TextStyle(fontSize: 16)),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
      ),
    );
  }
}
