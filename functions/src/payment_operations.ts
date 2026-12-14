import {
  FieldValue,
  type Firestore,
} from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import {
  asPayload,
  clienteParaOperacao,
  numberField,
  stringField,
  stringFromRecord,
  usuarioAutenticado,
  motoristaSelecionado,
  validarSaldo,
} from './shared.js';

const PAGAMENTOS = 'pagamentos';
const CLIENTES = 'clientes';

function dadosPagamento(payload: Record<string, unknown>) {
  return {
    data: stringField(payload, 'data'),
    idMotorista: stringField(payload, 'idMotorista'),
    idCliente: stringField(payload, 'idCliente', false),
    valor: numberField(payload, 'valor', { exclusiveMin: 0 }),
    formaPagamento: stringField(payload, 'formaPagamento'),
  };
}

function idClienteDoPagamento(data: Record<string, unknown>): string {
  const id = stringFromRecord(data.cliente, 'id');
  if (!id) {
    throw new HttpsError(
      'failed-precondition',
      'Não foi possível atualizar o saldo porque os dados financeiros estão inválidos.',
    );
  }
  return id;
}

function valorAnteriorDoPagamento(data: Record<string, unknown>): number {
  const valor = data.valor;
  if (typeof valor !== 'number' || !Number.isFinite(valor) || valor <= 0) {
    throw new HttpsError(
      'failed-precondition',
      'Não foi possível atualizar o saldo porque os dados financeiros estão inválidos.',
    );
  }
  return valor;
}

export async function registrarPagamento(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const fields = dadosPagamento(payload);
  if (!fields.idCliente) {
    throw new HttpsError('invalid-argument', 'Selecione um cliente.');
  }
  const pagamentoRef = db.collection(PAGAMENTOS).doc();

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const motorista = await motoristaSelecionado(
      db,
      transaction,
      usuario,
      fields.idMotorista,
    );
    const cliente = await clienteParaOperacao(
      db,
      transaction,
      usuario,
      fields.idCliente,
    );
    const nomeCliente = stringFromRecord(cliente.data, 'nome') ?? '';
    const cidadeCliente = stringFromRecord(cliente.data.endereco, 'cidade') ?? '';

    transaction.create(pagamentoRef, {
      id: pagamentoRef.id,
      data: fields.data,
      motorista,
      cliente: {
        id: fields.idCliente,
        nome: nomeCliente,
        cidade: cidadeCliente,
      },
      valor: fields.valor,
      formaPagamento: fields.formaPagamento,
    });
    transaction.update(cliente.ref, {
      'financeiro.saldoPendente': FieldValue.increment(-fields.valor),
    });
  });
}

export async function atualizarPagamento(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const fields = dadosPagamento(payload);
  const pagamentoRef = db.collection(PAGAMENTOS).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const pagamento = await transaction.get(pagamentoRef);
    if (!pagamento.exists) {
      throw new HttpsError(
        'not-found',
        'Este pagamento não foi encontrado. Ele pode ter sido removido.',
      );
    }
    const dados = pagamento.data()!;
    if (
      !usuario.isAdmin
      && stringFromRecord(dados.motorista, 'id') !== usuario.email
    ) {
      throw new HttpsError('permission-denied', 'Acesso não autorizado.');
    }
    const motorista = await motoristaSelecionado(
      db,
      transaction,
      usuario,
      fields.idMotorista,
    );
    const idCliente = idClienteDoPagamento(dados);
    const clienteRef = db.collection(CLIENTES).doc(idCliente);
    const cliente = await transaction.get(clienteRef);
    if (!cliente.exists) {
      throw new HttpsError(
        'not-found',
        'Não foi possível editar o pagamento porque o cliente não foi encontrado.',
      );
    }
    validarSaldo(cliente.data());
    const valorAnterior = valorAnteriorDoPagamento(dados);
    const diferenca = valorAnterior - fields.valor;

    transaction.update(pagamentoRef, {
      data: fields.data,
      'motorista.id': motorista.id,
      'motorista.nome': motorista.nome,
      valor: fields.valor,
      formaPagamento: fields.formaPagamento,
    });
    if (diferenca !== 0) {
      transaction.update(clienteRef, {
        'financeiro.saldoPendente': FieldValue.increment(diferenca),
      });
    }
  });
}

export async function excluirPagamento(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const pagamentoRef = db.collection(PAGAMENTOS).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    if (!usuario.isAdmin) {
      throw new HttpsError(
        'permission-denied',
        'Somente administradores podem excluir pagamentos.',
      );
    }
    const pagamento = await transaction.get(pagamentoRef);
    if (!pagamento.exists) {
      throw new HttpsError('not-found', 'Pagamento não encontrado.');
    }
    const dados = pagamento.data()!;
    const idCliente = idClienteDoPagamento(dados);
    const valor = valorAnteriorDoPagamento(dados);
    const clienteRef = db.collection(CLIENTES).doc(idCliente);
    const cliente = await transaction.get(clienteRef);
    if (!cliente.exists) {
      throw new HttpsError(
        'not-found',
        'Não foi possível excluir o pagamento porque o cliente não foi encontrado.',
      );
    }
    validarSaldo(cliente.data());

    transaction.update(clienteRef, {
      'financeiro.saldoPendente': FieldValue.increment(valor),
    });
    transaction.delete(pagamentoRef);
  });
}
