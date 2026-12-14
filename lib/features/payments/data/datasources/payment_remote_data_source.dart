import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../domain/entities/pagamento.dart';

class PaymentRemoteDataSource {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Stream<List<Pagamento>> ouvirPagamentos({String? idMotorista}) {
    final pagamentos = _db.collection('pagamentos');
    final query = idMotorista == null
        ? pagamentos
        : pagamentos.where('motorista.id', isEqualTo: idMotorista);

    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => Pagamento.fromMap(doc.data(), doc.id))
          .toList(),
    );
  }

  Stream<List<Pagamento>> ouvirPagamentosDoCliente(String idCliente) {
    return _db
        .collection('pagamentos')
        .where('cliente.id', isEqualTo: idCliente)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Pagamento.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<Pagamento?> ouvirPagamento(String idPagamento) {
    return _db
        .collection('pagamentos')
        .doc(idPagamento)
        .snapshots()
        .map(
          (snapshot) => snapshot.exists
              ? Pagamento.fromMap(snapshot.data()!, snapshot.id)
              : null,
        );
  }

  Future<void> registrarPagamento({
    required String data,
    required String idMotorista,
    required String nomeMotorista,
    required String idCliente,
    required String nomeCliente,
    required String cidadeCliente,
    required double valor,
    required String formaPagamento,
  }) async {
    await _functions.httpsCallable('registrarPagamento').call({
      'data': data,
      'idMotorista': idMotorista,
      'nomeMotorista': nomeMotorista,
      'idCliente': idCliente,
      'nomeCliente': nomeCliente,
      'cidadeCliente': cidadeCliente,
      'valor': valor,
      'formaPagamento': formaPagamento,
    });
  }

  Future<void> atualizarPagamento({
    required String id,
    required String data,
    required String idMotorista,
    required String nomeMotorista,
    required double valor,
    required String formaPagamento,
  }) async {
    await _functions.httpsCallable('atualizarPagamento').call({
      'id': id,
      'data': data,
      'idMotorista': idMotorista,
      'nomeMotorista': nomeMotorista,
      'valor': valor,
      'formaPagamento': formaPagamento,
    });
  }

  Future<void> excluirPagamento(String id) async {
    await _functions.httpsCallable('excluirPagamento').call({'id': id});
  }
}
