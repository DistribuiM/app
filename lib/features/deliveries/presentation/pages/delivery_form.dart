import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/widgets/seletor_imagem.dart';
import '../../../../core/widgets/custom_appbar.dart';
import '../../../../core/widgets/dropdown.dart';
import '../../../../core/widgets/input.dart';
import '../../../../core/widgets/segment.dart';
import '../../../../core/widgets/segmented_button.dart';
import '../../../../core/widgets/date_textfield.dart';
import '../../../auth/domain/entities/usuario.dart';
import '../../../auth/presentation/cubit/session_cubit.dart';
import '../../../auth/presentation/cubit/session_state.dart';
import '../../../clients/domain/entities/cliente.dart';
import '../../domain/entities/entrega.dart';
import '../../../payments/domain/entities/pagamento.dart';
import '../cubit/delivery_form_cubit.dart';
import '../cubit/delivery_form_state.dart';

class DeliveryForm extends StatefulWidget {
  const DeliveryForm({super.key, this.entrega, this.pagamento, this.cliente});

  final Entrega? entrega;
  final Pagamento? pagamento;
  final Cliente? cliente;

  @override
  State<DeliveryForm> createState() => _DeliveryFormState();
}

class _DeliveryFormState extends State<DeliveryForm> {
  int _tipo = 0;
  bool get _ehPagamento =>
      widget.pagamento != null || (widget.entrega == null && _tipo == 1);

  final List<Segment> segments = const [
    Segment(value: 0, label: 'Entrega de Milho', icon: Icons.local_shipping),
    Segment(value: 1, label: 'Pagamento', icon: Icons.attach_money),
  ];

  // Controllers
  final _quantidadeController = TextEditingController();
  final _valorPagoController = TextEditingController();
  final _observacaoController = TextEditingController();

  // Campos
  String? _dataEntrega;
  Usuario? _motoristaSelecionado;
  Cliente? _clienteSelecionado;
  int _precoUnitario = 80;
  bool _clientePagou = false;
  int _formaPagamento = 0; // 0=Dinheiro, 1=Pix, 2=Cartão
  bool _motoristaInicializado = false;
  XFile? _comprovante;
  List<Usuario> _motoristasCarregados = [];
  List<Cliente> _clientesCarregados = [];

  @override
  void initState() {
    super.initState();
    final entrega = widget.entrega;
    final pagamento = widget.pagamento;
    final dataInicial = entrega?.dataEntrega ?? pagamento?.data;
    _dataEntrega = dataInicial == null || dataInicial.isEmpty
        ? DateFormat('dd/MM/yyyy').format(DateTime.now())
        : dataInicial;
    if (entrega != null) {
      _quantidadeController.text = entrega.quantidadeSacos.toString();
      _clientePagou = entrega.formaPagamento != 'Nenhum';
      if (_clientePagou) {
        final valorPago = entrega.valorPago;
        _valorPagoController.text = valorPago % 1 == 0
            ? valorPago.toInt().toString()
            : valorPago.toString();
      }
      _observacaoController.text = entrega.observacao;
      _precoUnitario = entrega.precoUnitario.toInt();
      const formasPagamento = ['Dinheiro', 'Pix', 'Cartão'];
      final indiceForma = formasPagamento.indexOf(entrega.formaPagamento);
      _formaPagamento = indiceForma < 0 ? 0 : indiceForma;
    } else if (pagamento != null) {
      final valor = pagamento.valor;
      _valorPagoController.text = valor % 1 == 0
          ? valor.toInt().toString()
          : valor.toString();
      const formasPagamento = ['Dinheiro', 'Pix', 'Cartão'];
      final indiceForma = formasPagamento.indexOf(pagamento.formaPagamento);
      _formaPagamento = indiceForma < 0 ? 0 : indiceForma;
    }
  }

  @override
  void dispose() {
    _quantidadeController.dispose();
    _valorPagoController.dispose();
    _observacaoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessionState = context.watch<SessionCubit>().state;
    if (sessionState is! SessionAuthenticated) {
      return const SizedBox.shrink();
    }

    final usuario = sessionState.usuario;
    if (!usuario.isAdmin) {
      _motoristaSelecionado ??= usuario;
    }

    return BlocProvider<DeliveryFormCubit>(
      create: (_) =>
          getIt<DeliveryFormCubit>()
            ..carregarDados(usuario, incluirClientes: widget.pagamento == null),
      child: BlocConsumer<DeliveryFormCubit, DeliveryFormState>(
        listener: (context, state) {
          if (state is DeliveryFormLoaded) {
            _motoristasCarregados = state.motoristas;
            _clientesCarregados = state.clientes;
            if (widget.cliente != null) {
              for (final cliente in state.clientes) {
                if (cliente.id == widget.cliente!.id) {
                  _clienteSelecionado = cliente;
                  break;
                }
              }
            }
            if (!_motoristaInicializado) {
              Usuario? motoristaInicial;
              if (usuario.isAdmin) {
                final idMotoristaAtual =
                    widget.entrega?.idMotorista ??
                    widget.pagamento?.idMotorista;
                if (idMotoristaAtual == null) {
                  motoristaInicial = usuario;
                } else {
                  for (final motorista in state.motoristas) {
                    if (motorista.id == idMotoristaAtual) {
                      motoristaInicial = motorista;
                      break;
                    }
                  }
                }
              } else {
                motoristaInicial = usuario;
              }
              setState(() {
                _motoristaSelecionado = motoristaInicial;
                _motoristaInicializado = true;
              });
            }
          } else if (state is DeliveryFormSuccess) {
            context.pop();
          } else if (state is DeliveryFormError) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        builder: (context, state) {
          final carregando = state is DeliveryFormLoading;
          final motoristas = state is DeliveryFormLoaded
              ? state.motoristas
              : state is DeliveryFormSubmitting
              ? state.motoristas
              : state is DeliveryFormError
              ? _motoristasCarregados
              : <Usuario>[];
          final clientes = state is DeliveryFormLoaded
              ? state.clientes
              : state is DeliveryFormSubmitting
              ? state.clientes
              : state is DeliveryFormError
              ? _clientesCarregados
              : <Cliente>[];
          final salvando = state is DeliveryFormSubmitting;
          final motoristasPorRotulo = _mapearMotoristas(motoristas);
          final clientesPorRotulo = _mapearClientes(clientes);

          return Scaffold(
            appBar: CustomAppBar(
              title: widget.entrega != null
                  ? 'Editar Entrega'
                  : widget.pagamento != null
                  ? 'Editar Pagamento'
                  : _ehPagamento
                  ? 'Cadastro de Pagamento'
                  : 'Cadastro de Entrega',
              leading: true,
            ),
            backgroundColor: const Color(0xFFF7F8F5),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(36),
                child: Column(
                  children: [
                    if (widget.entrega == null && widget.pagamento == null) ...[
                      CustomSegmentedButton(
                        segments: segments,
                        initialValue: _tipo,
                        onSelectionChanged: (valor) =>
                            setState(() => _tipo = valor),
                      ),
                      const SizedBox(height: 20),
                    ],

                    DateTextField(
                      initialDate: _dataEntrega,
                      onDateChanged: (data) => setState(() {
                        _dataEntrega = data;
                      }),
                    ),
                    const SizedBox(height: 20),

                    if (carregando)
                      const Center(
                        child: CircularProgressIndicator(color: Colors.green),
                      )
                    else if (state is DeliveryFormLoadError)
                      Column(
                        children: [
                          Text(
                            state.message,
                            style: const TextStyle(color: Colors.red),
                          ),
                          TextButton(
                            onPressed: () {
                              context.read<DeliveryFormCubit>().carregarDados(
                                usuario,
                                incluirClientes: widget.pagamento == null,
                              );
                            },
                            child: const Text('Tentar novamente'),
                          ),
                        ],
                      )
                    else if (usuario.isAdmin)
                      Dropdown(
                        options: motoristasPorRotulo.keys.toList(),
                        hintText: "Motorista*",
                        initialSelection: _rotuloDoMotoristaSelecionado(
                          motoristasPorRotulo,
                          _motoristaSelecionado,
                        ),
                        onChanged: (rotulo) => setState(
                          () => _motoristaSelecionado =
                              motoristasPorRotulo[rotulo],
                        ),
                      ),
                    if (carregando ||
                        state is DeliveryFormLoadError ||
                        usuario.isAdmin)
                      const SizedBox(height: 20),

                    if (!carregando && state is! DeliveryFormLoadError)
                      widget.entrega != null
                          ? _campoCliente(
                              widget.entrega!.nomeCliente,
                              widget.entrega!.cidadeCliente,
                              entrega: widget.entrega,
                            )
                          : widget.pagamento != null
                          ? _campoCliente(
                              widget.pagamento!.nomeCliente,
                              widget.pagamento!.cidadeCliente,
                            )
                          : clientes.isEmpty
                          ? const Center(
                              child: Text('Nenhum cliente cadastrado'),
                            )
                          : Dropdown(
                              options: clientesPorRotulo.keys.toList(),
                              hintText: "Cliente*",
                              initialSelection: _rotuloDoClienteSelecionado(
                                clientesPorRotulo,
                                _clienteSelecionado,
                              ),
                              onChanged: (rotulo) => setState(
                                () => _clienteSelecionado =
                                    clientesPorRotulo[rotulo],
                              ),
                            ),
                    const SizedBox(height: 20),

                    if (!_ehPagamento) ...[
                      const Dropdown(
                        options: ["Endereço do cliente", "Galpão", "Feira"],
                        hintText: "Local da Entrega*",
                      ),
                      const SizedBox(height: 20),

                      Input(
                        label: 'Quantidade de Milho*',
                        hintText: '',
                        numberInput: true,
                        controller: _quantidadeController,
                      ),
                      const SizedBox(height: 20),

                      Container(
                        padding: const EdgeInsets.only(bottom: 8),
                        alignment: Alignment.centerLeft,
                        child: const Text("Preço do Milho*"),
                      ),

                      CustomSegmentedButton(
                        initialValue: _precoUnitario,
                        segments: const [
                          Segment(value: 80, label: '80,00'),
                          Segment(value: 90, label: '90,00'),
                        ],
                        onSelectionChanged: (valor) =>
                            setState(() => _precoUnitario = valor),
                      ),
                      const SizedBox(height: 20),

                      Container(
                        padding: const EdgeInsets.only(bottom: 8),
                        alignment: Alignment.centerLeft,
                        child: const Text("Cliente fez algum pagamento?*"),
                      ),

                      CustomSegmentedButton(
                        initialValue: _clientePagou ? 1 : 0,
                        segments: const [
                          Segment(value: 0, label: 'Não'),
                          Segment(value: 1, label: 'Sim'),
                        ],
                        onSelectionChanged: (valor) =>
                            setState(() => _clientePagou = valor == 1),
                      ),
                      const SizedBox(height: 20),
                    ],

                    Visibility(
                      visible: _ehPagamento || _clientePagou,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.only(bottom: 8),
                            alignment: Alignment.centerLeft,
                            child: const Text("Forma de pagamento*"),
                          ),
                          CustomSegmentedButton(
                            initialValue: _formaPagamento,
                            segments: const [
                              Segment(value: 0, label: 'Dinheiro'),
                              Segment(value: 1, label: 'Pix'),
                              Segment(value: 2, label: 'Cartão'),
                            ],
                            onSelectionChanged: (valor) => setState(() {
                              _formaPagamento = valor;
                            }),
                          ),
                          const SizedBox(height: 20),

                          Input(
                            label: 'Valor pago*',
                            hintText: '',
                            numberInput: true,
                            controller: _valorPagoController,
                          ),
                          const SizedBox(height: 20),

                          if (!_ehPagamento)
                            SeletorImagem(
                              onImageSelected: (imagem) =>
                                  _comprovante = imagem,
                              onImageRemoved: () =>
                                  setState(() => _comprovante = null),
                            ),
                          if (!_ehPagamento) const SizedBox(height: 20),
                        ],
                      ),
                    ),
                    if (!_ehPagamento)
                      Input(
                        label: 'Observação',
                        hintText: '',
                        controller: _observacaoController,
                      ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    backgroundColor: const Color(0xFF4D7C42),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: salvando
                      ? null
                      : () async {
                          final motorista = usuario.isAdmin
                              ? _motoristaSelecionado
                              : usuario;

                          if (_ehPagamento) {
                            if (_dataEntrega == null ||
                                motorista == null ||
                                (widget.pagamento == null &&
                                    _clienteSelecionado == null)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    "Preencha todos os campos obrigatórios!",
                                  ),
                                ),
                              );
                              return;
                            }

                            final valor = _lerValor(_valorPagoController.text);
                            if (valor == null ||
                                !valor.isFinite ||
                                valor <= 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Informe um valor de pagamento maior que zero.',
                                  ),
                                ),
                              );
                              return;
                            }

                            if (widget.pagamento case final pagamento?) {
                              await context
                                  .read<DeliveryFormCubit>()
                                  .atualizarPagamento(
                                    id: pagamento.id,
                                    data: _dataEntrega!,
                                    idMotorista: motorista.id,
                                    nomeMotorista: motorista.nome,
                                    valor: valor,
                                    formaPagamento: const [
                                      'Dinheiro',
                                      'Pix',
                                      'Cartão',
                                    ][_formaPagamento],
                                  );
                              return;
                            }

                            final cliente = _clienteSelecionado!;
                            await context
                                .read<DeliveryFormCubit>()
                                .registrarPagamento(
                                  data: _dataEntrega!,
                                  idMotorista: motorista.id,
                                  nomeMotorista: motorista.nome,
                                  idCliente: cliente.id,
                                  nomeCliente: cliente.nome,
                                  cidadeCliente: cliente.endereco.cidade,
                                  valor: valor,
                                  formaPagamento: const [
                                    'Dinheiro',
                                    'Pix',
                                    'Cartão',
                                  ][_formaPagamento],
                                );
                            return;
                          }

                          if (_dataEntrega == null ||
                              motorista == null ||
                              (widget.entrega == null &&
                                  _clienteSelecionado == null) ||
                              _quantidadeController.text.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Preencha todos os campos obrigatórios!",
                                ),
                              ),
                            );
                            return;
                          }
                          final quantidade =
                              int.tryParse(_quantidadeController.text) ?? 0;
                          final valorPago = _clientePagou
                              ? (_lerValor(_valorPagoController.text) ?? 0.0)
                              : 0.0;
                          final valorTotal =
                              quantidade * _precoUnitario.toDouble();
                          final valorPendente = valorTotal - valorPago;
                          final formasPagamento = ['Dinheiro', 'Pix', 'Cartão'];

                          final cubit = context.read<DeliveryFormCubit>();
                          if (widget.entrega case final entrega?) {
                            await cubit.atualizarEntrega(
                              id: entrega.id,
                              idCliente: entrega.idCliente,
                              dataEntrega: _dataEntrega!,
                              idMotorista: motorista.id,
                              nomeMotorista: motorista.nome,
                              quantidadeSacos: quantidade,
                              precoUnitario: _precoUnitario.toDouble(),
                              valorPago: valorPago,
                              valorPendente: valorPendente,
                              formaPagamento: _clientePagou
                                  ? formasPagamento[_formaPagamento]
                                  : 'Nenhum',
                              pago: valorPendente <= 0,
                              observacao: _observacaoController.text,
                            );
                          } else {
                            final cliente = _clienteSelecionado!;
                            await cubit.registrarEntrega(
                              dataEntrega: _dataEntrega!,
                              idMotorista: motorista.id,
                              nomeMotorista: motorista.nome,
                              idCliente: cliente.id,
                              nomeCliente: cliente.nome,
                              cidadeCliente: cliente.endereco.cidade,
                              quantidadeSacos: quantidade,
                              precoUnitario: _precoUnitario.toDouble(),
                              valorPago: valorPago,
                              valorPendente: valorPendente,
                              formaPagamento: _clientePagou
                                  ? formasPagamento[_formaPagamento]
                                  : 'Nenhum',
                              pago: valorPendente <= 0,
                              entregue: true,
                              observacao: _observacaoController.text,
                              comprovanteBytes: _clientePagou
                                  ? await _comprovante?.readAsBytes()
                                  : null,
                            );
                          }
                        },

                  child: salvando
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Salvar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double? _lerValor(String texto) {
    return double.tryParse(texto.trim().replaceAll(',', '.'));
  }

  String _rotuloCliente(Entrega entrega) {
    final encontrados = _clientesCarregados.where(
      (cliente) => cliente.id == entrega.idCliente,
    );
    if (encontrados.isEmpty) {
      // Cliente não encontrado na lista: usa o nome e a cidade salvos na entrega
      return '${entrega.nomeCliente} - ${entrega.cidadeCliente}';
    }
    final cliente = encontrados.first;
    return '${cliente.nome} - ${cliente.endereco.cidade}';
  }

  Widget _campoCliente(String nome, String cidade, {Entrega? entrega}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Cliente',
          labelStyle: TextStyle(color: Colors.grey[600]),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 25,
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            entrega == null ? '$nome - $cidade' : _rotuloCliente(entrega),
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ),
    );
  }
}

Map<String, Usuario> _mapearMotoristas(List<Usuario> motoristas) {
  final contagensPorNome = <String, int>{};
  for (final motorista in motoristas) {
    contagensPorNome.update(
      motorista.nome,
      (contagem) => contagem + 1,
      ifAbsent: () => 1,
    );
  }

  final motoristasPorRotulo = <String, Usuario>{};
  for (final motorista in motoristas) {
    final rotulo = contagensPorNome[motorista.nome]! > 1
        ? '${motorista.nome} (${motorista.email})'
        : motorista.nome;
    motoristasPorRotulo[rotulo] = motorista;
  }
  return motoristasPorRotulo;
}

Map<String, Cliente> _mapearClientes(List<Cliente> clientes) {
  final contagensPorRotulo = <String, int>{};
  for (final cliente in clientes) {
    final rotulo = '${cliente.nome} - ${cliente.endereco.cidade}';
    contagensPorRotulo.update(
      rotulo,
      (contagem) => contagem + 1,
      ifAbsent: () => 1,
    );
  }

  final rotulosComTelefone = <Cliente, String>{};
  final contagensComTelefone = <String, int>{};
  for (final cliente in clientes) {
    final rotulo = '${cliente.nome} - ${cliente.endereco.cidade}';
    final rotuloComTelefone = contagensPorRotulo[rotulo]! > 1
        ? '$rotulo (${cliente.telefone})'
        : rotulo;
    rotulosComTelefone[cliente] = rotuloComTelefone;
    contagensComTelefone.update(
      rotuloComTelefone,
      (contagem) => contagem + 1,
      ifAbsent: () => 1,
    );
  }

  final clientesPorRotulo = <String, Cliente>{};
  for (final cliente in clientes) {
    var rotulo = rotulosComTelefone[cliente]!;
    if (contagensComTelefone[rotulo]! > 1) {
      rotulo = '$rotulo #${cliente.id}';
    }
    clientesPorRotulo[rotulo] = cliente;
  }
  return clientesPorRotulo;
}

String? _rotuloDoMotoristaSelecionado(
  Map<String, Usuario> motoristasPorRotulo,
  Usuario? selecionado,
) {
  for (final entry in motoristasPorRotulo.entries) {
    if (identical(entry.value, selecionado)) {
      return entry.key;
    }
  }
  return null;
}

String? _rotuloDoClienteSelecionado(
  Map<String, Cliente> clientesPorRotulo,
  Cliente? selecionado,
) {
  for (final entry in clientesPorRotulo.entries) {
    if (identical(entry.value, selecionado)) {
      return entry.key;
    }
  }
  return null;
}
