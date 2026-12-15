import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/filter_dropdown.dart';
import '../../../../core/widgets/filter_sheet_components.dart';
import '../models/cliente_filtro.dart';

class FiltroClientesSheet extends StatefulWidget {
  const FiltroClientesSheet({
    super.key,
    required this.filtroAtual,
    required this.cidades,
    required this.motoristas,
  });

  final ClienteFiltro filtroAtual;
  final List<String> cidades;
  // id do motorista -> nome. Vazio para quem não é admin, para esconder o campo
  final Map<String, String> motoristas;

  @override
  State<FiltroClientesSheet> createState() => _FiltroClientesSheetState();
}

class _FiltroClientesSheetState extends State<FiltroClientesSheet> {
  String? _cidade;
  String? _idMotorista;
  bool? _permiteVendasAPrazo;

  @override
  void initState() {
    super.initState();
    _cidade = widget.filtroAtual.cidade;
    _idMotorista = widget.filtroAtual.idMotorista;
    _permiteVendasAPrazo = widget.filtroAtual.permiteVendasAPrazo;
  }

  Map<String, String?> get _opcoesCidades {
    final opcoes = <String, String?>{'Todas': null};
    for (final cidade in widget.cidades) {
      if (!opcoes.containsKey(cidade)) opcoes[cidade] = cidade;
    }
    return opcoes;
  }

  Map<String, String?> get _opcoesMotoristas {
    final contagensPorNome = <String, int>{};
    for (final nome in widget.motoristas.values) {
      final chave = nome.toLowerCase();
      contagensPorNome.update(
        chave,
        (contagem) => contagem + 1,
        ifAbsent: () => 1,
      );
    }

    final opcoes = <String, String?>{'Todos': null};
    for (final entry in widget.motoristas.entries) {
      final nome = entry.value;
      var rotulo = contagensPorNome[nome.toLowerCase()]! > 1
          ? '$nome (${entry.key})'
          : nome;
      if (opcoes.containsKey(rotulo)) rotulo = '$rotulo #${entry.key}';
      opcoes[rotulo] = entry.key;
    }
    return opcoes;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilterSheetHeader(title: 'Filtros', onClose: () => context.pop()),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilterDropdown<String>(
                      label: 'Cidade',
                      options: _opcoesCidades,
                      value: _cidade,
                      onChanged: (valor) => setState(() => _cidade = valor),
                    ),
                    if (widget.motoristas.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      FilterDropdown<String>(
                        label: 'Motorista responsável',
                        options: _opcoesMotoristas,
                        value: _idMotorista,
                        onChanged: (valor) =>
                            setState(() => _idMotorista = valor),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilterDropdown<bool>(
                      label: 'Venda a prazo',
                      options: const {
                        'Todos': null,
                        'Permite': true,
                        'Não permite': false,
                      },
                      value: _permiteVendasAPrazo,
                      onChanged: (valor) =>
                          setState(() => _permiteVendasAPrazo = valor),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilterSheetActions(
              clearLabel: 'Limpar',
              applyLabel: 'Aplicar',
              onClear: () => Navigator.pop(context, const ClienteFiltro()),
              onApply: () => Navigator.pop(
                context,
                ClienteFiltro(
                  cidade: _cidade,
                  idMotorista: _idMotorista,
                  permiteVendasAPrazo: _permiteVendasAPrazo,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
