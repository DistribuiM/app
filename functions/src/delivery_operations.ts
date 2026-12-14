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

const ENTREGAS = 'entregas';
const CLIENTES = 'clientes';
const COMPROVANTES = 'comprovantes';
const TAMANHO_MAX_COMPROVANTE = 900 * 1024;

function comprovanteBytes(payload: Record<string, unknown>): Buffer | null {
  const encoded = payload.comprovanteBase64;
  if (encoded == null) return null;
  if (typeof encoded !== 'string') {
    throw new HttpsError('invalid-argument', 'Comprovante inválido.');
  }
  const bytes = Buffer.from(encoded, 'base64');
  if (
    bytes.length === 0
    || bytes.length > TAMANHO_MAX_COMPROVANTE
    || bytes.toString('base64') !== encoded
  ) {
    throw new HttpsError(
      'invalid-argument',
      'O comprovante é muito grande ou inválido.',
    );
  }
  return bytes;
}

function dadosEntrega(
  payload: Record<string, unknown>,
  requerCliente = true,
) {
  const dataEntrega = stringField(payload, 'dataEntrega');
  const idMotorista = stringField(payload, 'idMotorista');
  const idCliente = stringField(payload, 'idCliente', requerCliente);
  const quantidadeSacos = numberField(payload, 'quantidadeSacos', {
    integer: true,
    min: 1,
  });
  const precoUnitario = numberField(payload, 'precoUnitario', {
    exclusiveMin: 0,
  });
  const valorPago = numberField(payload, 'valorPago', { min: 0 });
  const formaPagamento = stringField(payload, 'formaPagamento');
  const observacao = stringField(payload, 'observacao', false);
  const valorTotal = quantidadeSacos * precoUnitario;
  const valorPendente = valorTotal - valorPago;
  if (!Number.isFinite(valorTotal) || !Number.isFinite(valorPendente)) {
    throw new HttpsError('invalid-argument', 'Informe valores válidos.');
  }
  return {
    dataEntrega,
    idMotorista,
    idCliente,
    quantidadeSacos,
    precoUnitario,
    valorPago,
    formaPagamento,
    observacao,
    valorTotal,
    valorPendente,
  };
}

function clienteDaEntrega(data: Record<string, unknown>): string {
  const id = stringFromRecord(data.cliente, 'id');
  if (!id) {
    throw new HttpsError(
      'failed-precondition',
      'Não foi possível atualizar o saldo porque os dados financeiros estão inválidos.',
    );
  }
  return id;
}

function valorPendenteAnterior(data: Record<string, unknown>): number {
  const financeiro = data.financeiro;
  const amount = typeof financeiro === 'object' && financeiro !== null
    ? (financeiro as Record<string, unknown>).valorPendente
    : undefined;
  if (typeof amount !== 'number' || !Number.isFinite(amount)) {
    throw new HttpsError(
      'failed-precondition',
      'Não foi possível atualizar o saldo porque os dados financeiros estão inválidos.',
    );
  }
  return amount;
}

export async function registrarEntrega(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const fields = dadosEntrega(payload);
  const comprovante = comprovanteBytes(payload);
  const entregaRef = db.collection(ENTREGAS).doc();
  const comprovanteRef = db.collection(COMPROVANTES).doc(entregaRef.id);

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
    const endereco = cliente.data.endereco;
    const cidadeCliente = stringFromRecord(endereco, 'cidade') ?? '';

    transaction.create(entregaRef, {
      id: entregaRef.id,
      dataEntrega: fields.dataEntrega,
      motorista,
      cliente: {
        id: fields.idCliente,
        nome: nomeCliente,
        cidade: cidadeCliente,
      },
      quantidadeSacos: fields.quantidadeSacos,
      financeiro: {
        precoUnitario: fields.precoUnitario,
        valorTotal: fields.valorTotal,
        valorPago: fields.valorPago,
        valorPendente: fields.valorPendente,
      },
      formaPagamento: fields.formaPagamento,
      status: { pago: fields.valorPendente <= 0, entregue: true },
      observacao: fields.observacao,
      temComprovante: comprovante !== null,
    });
    transaction.update(cliente.ref, {
      'financeiro.saldoPendente': FieldValue.increment(fields.valorPendente),
    });
    if (comprovante) {
      transaction.create(comprovanteRef, {
        imagem: comprovante,
        criadoEm: FieldValue.serverTimestamp(),
      });
    }
  });
}

export async function atualizarEntrega(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const fields = dadosEntrega(payload, false);
  const entregaRef = db.collection(ENTREGAS).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const entregaSnapshot = await transaction.get(entregaRef);
    if (!entregaSnapshot.exists) {
      throw new HttpsError(
        'not-found',
        'Esta entrega não foi encontrada. Ela pode ter sido removida.',
      );
    }
    const dados = entregaSnapshot.data()!;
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
    const idCliente = clienteDaEntrega(dados);
    const clienteRef = db.collection(CLIENTES).doc(idCliente);
    const clienteSnapshot = await transaction.get(clienteRef);
    if (!clienteSnapshot.exists) {
      throw new HttpsError(
        'not-found',
        'Não foi possível atualizar o saldo porque o cliente não foi encontrado.',
      );
    }
    validarSaldo(clienteSnapshot.data());
    const antigoPendente = valorPendenteAnterior(dados);
    const diferenca = fields.valorPendente - antigoPendente;

    transaction.update(entregaRef, {
      dataEntrega: fields.dataEntrega,
      'motorista.id': motorista.id,
      'motorista.nome': motorista.nome,
      quantidadeSacos: fields.quantidadeSacos,
      'financeiro.precoUnitario': fields.precoUnitario,
      'financeiro.valorTotal': fields.valorTotal,
      'financeiro.valorPago': fields.valorPago,
      'financeiro.valorPendente': fields.valorPendente,
      formaPagamento: fields.formaPagamento,
      'status.pago': fields.valorPendente <= 0,
      observacao: fields.observacao,
    });
    if (diferenca !== 0) {
      transaction.update(clienteRef, {
        'financeiro.saldoPendente': FieldValue.increment(diferenca),
      });
    }
  });
}

export async function excluirEntrega(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const entregaRef = db.collection(ENTREGAS).doc(id);
  const comprovanteRef = db.collection(COMPROVANTES).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    if (!usuario.isAdmin) {
      throw new HttpsError(
        'permission-denied',
        'Somente administradores podem excluir entregas.',
      );
    }
    const entrega = await transaction.get(entregaRef);
    if (!entrega.exists) {
      throw new HttpsError('not-found', 'Entrega não encontrada.');
    }
    const dados = entrega.data()!;
    const idCliente = clienteDaEntrega(dados);
    const valorPendente = valorPendenteAnterior(dados);
    const clienteRef = db.collection(CLIENTES).doc(idCliente);
    const cliente = await transaction.get(clienteRef);
    if (!cliente.exists) {
      throw new HttpsError(
        'not-found',
        'Não foi possível excluir a entrega porque o cliente não foi encontrado.',
      );
    }
    validarSaldo(cliente.data());

    transaction.update(clienteRef, {
      'financeiro.saldoPendente': FieldValue.increment(-valorPendente),
    });
    transaction.delete(entregaRef);
    transaction.delete(comprovanteRef);
  });
}
