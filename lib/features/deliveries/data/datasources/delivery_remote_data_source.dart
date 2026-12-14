import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

import '../../domain/entities/entrega.dart';

class DeliveryRemoteDataSource {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> registrarEntrega({
    required String dataEntrega,
    required String idMotorista,
    required String nomeMotorista,
    required String idCliente,
    required String nomeCliente,
    required String cidadeCliente,
    required int quantidadeSacos,
    required double precoUnitario,
    required double valorPago,
    required double valorPendente,
    required String formaPagamento,
    required bool pago,
    required bool entregue,
    required String observacao,
    Uint8List? comprovanteBytes,
  }) async {
    await _functions.httpsCallable('registrarEntrega').call({
      'dataEntrega': dataEntrega,
      'idMotorista': idMotorista,
      'nomeMotorista': nomeMotorista,
      'idCliente': idCliente,
      'nomeCliente': nomeCliente,
      'cidadeCliente': cidadeCliente,
      'quantidadeSacos': quantidadeSacos,
      'precoUnitario': precoUnitario,
      'valorPago': valorPago,
      'valorPendente': valorPendente,
      'formaPagamento': formaPagamento,
      'pago': pago,
      'entregue': entregue,
      'observacao': observacao,
      if (comprovanteBytes != null)
        'comprovanteBase64': base64Encode(comprovanteBytes),
    });
  }

  Future<void> atualizarEntrega({
    required String id,
    required String dataEntrega,
    required String idMotorista,
    required String nomeMotorista,
    required int quantidadeSacos,
    required double precoUnitario,
    required double valorPago,
    required double valorPendente,
    required String formaPagamento,
    required bool pago,
    required String observacao,
  }) async {
    await _functions.httpsCallable('atualizarEntrega').call({
      'id': id,
      'dataEntrega': dataEntrega,
      'idMotorista': idMotorista,
      'nomeMotorista': nomeMotorista,
      'quantidadeSacos': quantidadeSacos,
      'precoUnitario': precoUnitario,
      'valorPago': valorPago,
      'valorPendente': valorPendente,
      'formaPagamento': formaPagamento,
      'pago': pago,
      'observacao': observacao,
    });
  }

  Future<void> excluirEntrega(String id) async {
    await _functions.httpsCallable('excluirEntrega').call({'id': id});
  }

  // Ouve todas as entregas em tempo real
  Stream<List<Entrega>> ouvirEntregas({String? idMotorista}) {
    final entregas = _db.collection('entregas');
    final query = idMotorista == null
        ? entregas
        : entregas.where('motorista.id', isEqualTo: idMotorista);
    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Entrega.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }

  Stream<Entrega?> ouvirEntrega(String idEntrega) {
    return _db.collection('entregas').doc(idEntrega).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }
      return Entrega.fromMap(doc.data()!, doc.id);
    });
  }

  // Procura por id
  Future<Map<String, dynamic>?> buscarEntregaPorId(String idEntrega) async {
    try {
      final docSnap = await _db.collection('entregas').doc(idEntrega).get();

      if (docSnap.exists) {
        final dados = docSnap.data()!;
        dados['id'] = docSnap.id;
        return dados;
      }
      return null;
    } catch (erro) {
      debugPrint("Erro ao buscar a entrega: $erro");
      return null;
    }
  }

  // Ouve as entregas de um cliente em tempo real
  Stream<List<Entrega>> ouvirEntregasDoCliente(String idCliente) {
    return _db
        .collection('entregas')
        .where('cliente.id', isEqualTo: idCliente)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return Entrega.fromMap(doc.data(), doc.id);
          }).toList();
        });
  }

  Future<Uint8List?> buscarComprovante(String idEntrega) async {
    final doc = await _db.collection('comprovantes').doc(idEntrega).get();
    if (!doc.exists) return null;
    final imagem = doc.data()!['imagem'];
    if (imagem is Blob) return imagem.bytes;
    if (imagem is Uint8List) return imagem;
    if (imagem is String) return base64Decode(imagem);
    throw const FormatException('O comprovante salvo tem um formato inválido.');
  }
}
