import {
  type Firestore,
  type Transaction,
} from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { normalizePhone, phoneIndexId } from './phone_index.js';
import {
  asPayload,
  type Payload,
  stringField,
  usuarioAutenticado,
} from './shared.js';

const CLIENTES = 'clientes';
const MOTORISTAS = 'motoristas';
const INDICES_TELEFONE = 'telefone_indices';

function phoneHash(phone: string): string {
  try {
    return phoneIndexId(normalizePhone(phone));
  } catch {
    throw new HttpsError(
      'invalid-argument',
      'O telefone deve conter ao menos um dígito.',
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
  const indexId = phoneHash(telefone);
  const idResponsavel = stringField(payload, 'idMotoristaResp');
  const permiteVendasAPrazo = payload.permiteVendasAPrazo;
  if (permiteVendasAPrazo != null && typeof permiteVendasAPrazo !== 'boolean') {
    throw new HttpsError('invalid-argument', 'Dados inválidos.');
  }

  const clienteRef = db.collection(CLIENTES).doc();
  const indexRef = db.collection(INDICES_TELEFONE).doc(indexId);
  await db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const responsavel = await responsavelCliente(
      db,
      transaction,
      usuario,
      idResponsavel,
    );
    const index = await transaction.get(indexRef);
    if (index.exists) {
      throw new HttpsError(
        'already-exists',
        `Já existe um cliente cadastrado com o telefone ${telefone}.`,
      );
    }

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
    transaction.create(indexRef, { clienteId: clienteRef.id });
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
  const newIndexRef = db
    .collection(INDICES_TELEFONE)
    .doc(phoneHash(telefone));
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

    const oldPhone = typeof current.telefone === 'string'
      ? current.telefone
      : '';
    const oldIndexRef = oldPhone
      ? db.collection(INDICES_TELEFONE).doc(phoneHash(oldPhone))
      : undefined;
    const [newIndex, oldIndex] = await Promise.all([
      transaction.get(newIndexRef),
      oldIndexRef && oldIndexRef.path !== newIndexRef.path
        ? transaction.get(oldIndexRef)
        : Promise.resolve(undefined),
    ]);
    if (
      newIndex.exists
      && newIndex.data()?.clienteId !== id
    ) {
      throw new HttpsError(
        'already-exists',
        `Já existe um cliente cadastrado com o telefone ${telefone}.`,
      );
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
    if (!newIndex.exists) {
      transaction.create(newIndexRef, { clienteId: id });
    }
    if (
      oldIndexRef
      && oldIndexRef.path !== newIndexRef.path
      && oldIndex?.exists
      && oldIndex.data()?.clienteId === id
    ) {
      transaction.delete(oldIndexRef);
    }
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
    const dados = cliente.data()!;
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

    const phone = typeof dados.telefone === 'string' ? dados.telefone : '';
    if (phone) {
      const indexRef = db
        .collection(INDICES_TELEFONE)
        .doc(phoneHash(phone));
      const index = await transaction.get(indexRef);
      if (index.exists && index.data()?.clienteId === id) {
        transaction.delete(indexRef);
      }
    }
    transaction.delete(clienteRef);
  });
}

export async function buscarClientePorTelefone(
  db: Firestore,
  email: string,
  value: unknown,
): Promise<Record<string, unknown> | null> {
  const payload: Payload = asPayload(value);
  const telefone = stringField(payload, 'telefone');
  const indexRef = db
    .collection(INDICES_TELEFONE)
    .doc(phoneHash(telefone));

  return db.runTransaction(async (transaction) => {
    const usuario = await usuarioAutenticado(db, transaction, email);
    const index = await transaction.get(indexRef);
    const clienteId = index.data()?.clienteId;
    if (!index.exists || typeof clienteId !== 'string') return null;

    const cliente = await transaction.get(
      db.collection(CLIENTES).doc(clienteId),
    );
    if (!cliente.exists) return null;
    const data = cliente.data()!;
    if (
      !usuario.isAdmin
      && data.motoristaResponsavel?.id !== usuario.email
    ) {
      return null;
    }
    return { ...data, id: cliente.id };
  });
}
