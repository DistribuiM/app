import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firebase_callable_failure.dart';
import '../../domain/entities/cliente.dart';
import '../../domain/repositories/client_repository.dart';
import '../datasources/client_remote_data_source.dart';

class ClientRepositoryImpl implements ClientRepository {
  ClientRepositoryImpl(this._clientRemoteDataSource);

  final ClientRemoteDataSource _clientRemoteDataSource;

  @override
  Future<Cliente?> buscarCliente(String id) async {
    try {
      return await _clientRemoteDataSource.buscarCliente(id);
    } on Failure {
      rethrow;
    } catch (e) {
      debugPrint('Erro ao carregar cliente: $e');
      throw ServerFailure(
        'Não foi possível carregar o cliente. Tente novamente.',
      );
    }
  }

  @override
  Future<List<Cliente>> buscarClientes({String? idMotorista}) async {
    try {
      return await _clientRemoteDataSource.buscarClientes(
        idMotorista: idMotorista,
      );
    } on Failure {
      rethrow;
    } catch (e) {
      debugPrint('Erro ao carregar clientes: $e');
      throw ServerFailure(
        'Não foi possível carregar os clientes. Tente novamente.',
      );
    }
  }

  @override
  Stream<List<Cliente>> ouvirClientes({String? idMotorista}) async* {
    try {
      await for (final clientes in _clientRemoteDataSource.ouvirClientes(
        idMotorista: idMotorista,
      )) {
        yield clientes;
      }
    } on Failure {
      rethrow;
    } catch (e) {
      debugPrint('Erro ao carregar clientes: $e');
      throw ServerFailure(
        'Não foi possível carregar os clientes. Tente novamente.',
      );
    }
  }

  @override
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
    try {
      await _clientRemoteDataSource.registrarCliente(
        nome: nome,
        rua: rua,
        complemento: complemento,
        cidade: cidade,
        telefone: telefone,
        idMotoristaResp: idMotoristaResp,
        nomeMotoristaResp: nomeMotoristaResp,
        permiteVendasAPrazo: permiteVendasAPrazo,
      );
    } on Failure {
      rethrow;
    } catch (e) {
      throw firebaseCallableFailure(
        e,
        fallbackMessage: 'Não foi possível salvar o cliente. Tente novamente.',
      );
    }
  }

  @override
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
    try {
      await _clientRemoteDataSource.atualizarCliente(
        id: id,
        nome: nome,
        rua: rua,
        complemento: complemento,
        cidade: cidade,
        telefone: telefone,
        idMotoristaResp: idMotoristaResp,
        nomeMotoristaResp: nomeMotoristaResp,
        permiteVendasAPrazo: permiteVendasAPrazo,
      );
    } on Failure {
      rethrow;
    } catch (e) {
      throw firebaseCallableFailure(
        e,
        fallbackMessage:
            'Não foi possível atualizar o cliente. Tente novamente.',
      );
    }
  }

  @override
  Future<void> excluirCliente(String id) async {
    try {
      await _clientRemoteDataSource.excluirCliente(id);
    } on Failure {
      rethrow;
    } catch (e) {
      throw firebaseCallableFailure(
        e,
        fallbackMessage: 'Não foi possível excluir o cliente. Tente novamente.',
      );
    }
  }
}
