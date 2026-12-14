import {
  type Firestore,
  type Transaction,
} from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { telefoneValido } from './phone_validation.js';
import {
  asPayload,
  stringField,
  usuarioAutenticado,
} from './shared.js';

const CLIENTES = 'clientes';
const MOTORISTAS = 'motoristas';

function validarTelefone(telefone: string): void {
  if (!telefoneValido(telefone)) {
    throw new HttpsError(
      'invalid-argument',
      'Informe um telefone válido com DDD (10 ou 11 dígitos, com +55 opcional).',
    );
  }
}

async function responsavelCliente(
  db: Firestore,
  transaction: Transaction,
  usuario: { email: string; nome: string; isAdmin: boolean },
  idInformado: string,
) {
  if (!usuario.isAdmin) return { id: usuario.email, nome: usuario.nome };
  if (!idInformado) {
    throw new HttpsError('invalid-argument', 'Selecione um motorista responsável.');
  }
  const ref = db.collection(MOTORISTAS).doc(idInformado);
  const snapshot = await transaction.get(ref);
  if (!snapshot.exists || snapshot.data()?.cargo === 'admin') {
    throw new HttpsError(
      'invalid-argument',
      'O motorista responsável selecionado é inválido.',
    );
  }
  return {
    id: idInformado,
    nome: typeof snapshot.data()?.nome === 'string' ? snapshot.data()!.nome : '',
  };
}

export async function registrarCliente(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const nome = stringField(payload, 'nome');
  const rua = stringField(payload, 'rua');
  const complemento = stringField(payload, 'complemento', false);
  const cidade = stringField(payload, 'cidade');
  const telefone = stringField(payload, 'telefone');
  validarTelefone(telefone);
  const idResponsavel = stringField(payload, 'idMotoristaResp');
  const permiteVendasAPrazo = payload.permiteVendasAPrazo;
  if (permiteVendasAPrazo != null && typeof permiteVendasAPrazo !== 'boolean') {
    throw new HttpsError('invalid-argument', 'Dados inválidos.');
  }

  const clienteRef = db.collection(CLIENTES).doc();
  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const responsavel = await responsavelCliente(
      db,
      transaction,
      usuario,
      idResponsavel,
    );

    transaction.create(clienteRef, {
      id: clienteRef.id,
      nome,
      endereco: { rua, complemento, cidade },
      telefone,
      motoristaResponsavel: responsavel,
      permiteVendasAPrazo: permiteVendasAPrazo ?? true,
      financeiro: {
        saldoPendente: 0.0,
        totalComprado: 0.0,
        ultimaEntrega: '',
      },
      ultimasEntregas: [],
    });
  });
}

export async function atualizarCliente(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const nome = stringField(payload, 'nome');
  const rua = stringField(payload, 'rua');
  const complemento = stringField(payload, 'complemento', false);
  const cidade = stringField(payload, 'cidade');
  const telefone = stringField(payload, 'telefone');
  validarTelefone(telefone);
  const clienteRef = db.collection(CLIENTES).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const cliente = await transaction.get(clienteRef);
    if (!cliente.exists) {
      throw new HttpsError('not-found', 'Cliente não encontrado.');
    }
    const current = cliente.data()!;
    if (
      !usuario.isAdmin
      && current.motoristaResponsavel?.id !== usuario.email
    ) {
      throw new HttpsError('permission-denied', 'Acesso não autorizado.');
    }

    let responsavel = current.motoristaResponsavel;
    if (usuario.isAdmin && payload.idMotoristaResp != null) {
      const idResponsavel = stringField(payload, 'idMotoristaResp');
      responsavel = await responsavelCliente(
        db,
        transaction,
        usuario,
        idResponsavel,
      );
    }

    transaction.update(clienteRef, {
      nome,
      telefone,
      'endereco.rua': rua,
      'endereco.complemento': complemento,
      'endereco.cidade': cidade,
      ...(responsavel ? { motoristaResponsavel: responsavel } : {}),
    });
  });
}

export async function excluirCliente(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<void> {
  const payload = asPayload(value);
  const id = stringField(payload, 'id');
  const clienteRef = db.collection(CLIENTES).doc(id);

  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    if (!usuario.isAdmin) {
      throw new HttpsError(
        'permission-denied',
        'Somente administradores podem excluir clientes.',
      );
    }
    const cliente = await transaction.get(clienteRef);
    if (!cliente.exists) {
      throw new HttpsError('not-found', 'Cliente não encontrado.');
    }
    const [entregas, pagamentos] = await Promise.all([
      transaction.get(
        db.collection('entregas').where('cliente.id', '==', id).limit(1),
      ),
      transaction.get(
        db.collection('pagamentos').where('cliente.id', '==', id).limit(1),
      ),
    ]);
    if (!entregas.empty || !pagamentos.empty) {
      throw new HttpsError(
        'failed-precondition',
        'Não é possível excluir um cliente com entregas ou pagamentos registrados.',
      );
    }

    transaction.delete(clienteRef);
  });
}
