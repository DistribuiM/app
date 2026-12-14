import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/cliente.dart';

class ClientRemoteDataSource {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> registrarCliente({
    required String nome,
    required String rua,
    required String complemento,
    required String cidade,
    required String telefone,
    required String idMotoristaResp,
    required String nomeMotoristaResp,
    bool permiteVendasAPrazo = true,
  }) async {
    await _functions.httpsCallable('registrarCliente').call({
      'nome': nome,
      'rua': rua,
      'complemento': complemento,
      'cidade': cidade,
      'telefone': telefone,
      'idMotoristaResp': idMotoristaResp,
      'nomeMotoristaResp': nomeMotoristaResp,
      'permiteVendasAPrazo': permiteVendasAPrazo,
    });
  }

  Future<void> atualizarCliente({
    required String id,
    required String nome,
    required String rua,
    required String complemento,
    required String cidade,
    required String telefone,
    String? idMotoristaResp,
    String? nomeMotoristaResp,
    bool permiteVendasAPrazo = true,
  }) async {
    final dados = <String, dynamic>{
      'id': id,
      'nome': nome,
      'telefone': telefone,
      'rua': rua,
      'complemento': complemento,
      'cidade': cidade,
      'permiteVendasAPrazo': permiteVendasAPrazo,
    };
    if (idMotoristaResp != null && nomeMotoristaResp != null) {
      dados['idMotoristaResp'] = idMotoristaResp;
    }

    await _functions.httpsCallable('atualizarCliente').call(dados);
  }

  // Retorna a lista com todos os clientes
  Future<List<Cliente>> buscarClientes({String? idMotorista}) async {
    final clientes = _db.collection('clientes');
    final querySnapshot = idMotorista == null
        ? await clientes.get()
        : await clientes
              .where('motoristaResponsavel.id', isEqualTo: idMotorista)
              .get();

    return querySnapshot.docs.map((doc) {
      return Cliente.fromMap(doc.data(), doc.id);
    }).toList();
  }

  Stream<List<Cliente>> ouvirClientes({String? idMotorista}) {
    final clientes = _db.collection('clientes');
    final query = idMotorista == null
        ? clientes
        : clientes.where('motoristaResponsavel.id', isEqualTo: idMotorista);
    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Cliente.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }

  Future<Cliente?> buscarCliente(String id) async {
    final doc = await _db.collection('clientes').doc(id).get();
    if (!doc.exists) return null;

    return Cliente.fromMap(doc.data()!, doc.id);
  }

  Future<void> excluirCliente(String id) async {
    await _functions.httpsCallable('excluirCliente').call({'id': id});
  }

  // Procura por id
  Future<Map<String, dynamic>?> buscarClientePorId(String id) async {
    try {
      final doc = await _db.collection('clientes').doc(id).get();

      if (doc.exists) {
        final dados = doc.data()!;
        dados['id'] = doc.id;
        return dados;
      }
      return null;
    } catch (erro) {
      debugPrint("Erro ao buscar cliente específico: $erro");
      return null;
    }
  }

  Future<Map<String, dynamic>?> buscarClientePorTelefone(
    String telefone,
  ) async {
    final result = await _functions
        .httpsCallable('buscarClientePorTelefone')
        .call<dynamic>({'telefone': telefone});
    final data = result.data;
    if (data == null) return null;
    if (data is! Map) {
      throw const FormatException('Resposta inválida ao buscar o cliente.');
    }
    return Map<String, dynamic>.from(data);
  }
}
