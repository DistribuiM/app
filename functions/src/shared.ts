import {
  type DocumentData,
  type DocumentReference,
  type Firestore,
  type Transaction,
} from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

export type Payload = Record<string, unknown>;

export interface UsuarioAutenticado {
  email: string;
  nome: string;
  isAdmin: boolean;
}

export function asPayload(value: unknown): Payload {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw new HttpsError('invalid-argument', 'Dados inválidos.');
  }
  return value as Payload;
}

export function stringField(
  payload: Payload,
  field: string,
  required = true,
): string {
  const value = payload[field];
  if (typeof value !== 'string') {
    if (!required && value == null) return '';
    throw new HttpsError('invalid-argument', 'Dados inválidos.');
  }
  const trimmed = value.trim();
  if (required && !trimmed) {
    throw new HttpsError('invalid-argument', 'Preencha todos os campos obrigatórios.');
  }
  return trimmed;
}

export function numberField(
  payload: Payload,
  field: string,
  options: { integer?: boolean; min?: number; exclusiveMin?: number } = {},
): number {
  const value = payload[field];
  if (
    typeof value !== 'number'
    || !Number.isFinite(value)
    || (options.integer && !Number.isInteger(value))
    || (options.min !== undefined && value < options.min)
    || (options.exclusiveMin !== undefined && value <= options.exclusiveMin)
  ) {
    throw new HttpsError('invalid-argument', 'Informe valores válidos.');
  }
  return value;
}

export function booleanField(
  payload: Payload,
  field: string,
  fallback: boolean,
): boolean {
  const value = payload[field];
  if (value == null) return fallback;
  if (typeof value !== 'boolean') {
    throw new HttpsError('invalid-argument', 'Dados inválidos.');
  }
  return value;
}

export async function usuarioAutenticado(
  db: Firestore,
  transaction: Transaction,
  email: string,
): Promise<UsuarioAutenticado> {
  const ref = db.collection('motoristas').doc(email);
  const snapshot = await transaction.get(ref);
  if (!snapshot.exists) {
    throw new HttpsError('permission-denied', 'Usuário não cadastrado.');
  }
  const data = snapshot.data()!;
  return {
    email,
    nome: typeof data.nome === 'string' ? data.nome : '',
    isAdmin: data.cargo === 'admin',
  };
}

export async function motoristaSelecionado(
  db: Firestore,
  transaction: Transaction,
  usuario: UsuarioAutenticado,
  idInformado: string,
): Promise<{ id: string; nome: string }> {
  if (!usuario.isAdmin) {
    if (idInformado && idInformado !== usuario.email) {
      throw new HttpsError('permission-denied', 'Acesso não autorizado.');
    }
    return { id: usuario.email, nome: usuario.nome };
  }

  if (!idInformado) {
    throw new HttpsError('invalid-argument', 'Selecione um motorista.');
  }
  if (idInformado === usuario.email) {
    return { id: usuario.email, nome: usuario.nome };
  }

  const ref = db.collection('motoristas').doc(idInformado);
  const snapshot = await transaction.get(ref);
  if (!snapshot.exists || snapshot.data()?.cargo === 'admin') {
    throw new HttpsError('invalid-argument', 'O motorista selecionado é inválido.');
  }
  const data = snapshot.data()!;
  return {
    id: idInformado,
    nome: typeof data.nome === 'string' ? data.nome : '',
  };
}

export async function clienteParaOperacao(
  db: Firestore,
  transaction: Transaction,
  usuario: UsuarioAutenticado,
  idCliente: string,
) {
  const ref = db.collection('clientes').doc(idCliente);
  const snapshot = await transaction.get(ref);
  if (!snapshot.exists) {
    throw new HttpsError('not-found', 'Cliente não encontrado.');
  }
  const data = snapshot.data()!;
  if (
    !usuario.isAdmin
    && data.motoristaResponsavel?.id !== usuario.email
  ) {
    throw new HttpsError('permission-denied', 'Acesso não autorizado.');
  }
  validarSaldo(data);
  return { ref, data };
}

export function validarSaldo(data: DocumentData | undefined): void {
  const financeiro = data?.financeiro;
  const saldo = financeiro?.saldoPendente;
  if (
    saldo !== undefined
    && (typeof saldo !== 'number' || !Number.isFinite(saldo))
  ) {
    throw new HttpsError(
      'failed-precondition',
      'Não foi possível atualizar o saldo porque os dados financeiros do cliente estão inválidos.',
    );
  }
}

export async function documentoExistente(
  transaction: Transaction,
  ref: DocumentReference,
  notFoundMessage: string,
) {
  const snapshot = await transaction.get(ref);
  if (!snapshot.exists) {
    throw new HttpsError('not-found', notFoundMessage);
  }
  return { snapshot, data: snapshot.data()! };
}

export function stringFromRecord(
  value: unknown,
  key: string,
): string | undefined {
  if (value === null || typeof value !== 'object') return undefined;
  const field = (value as Record<string, unknown>)[key];
  return typeof field === 'string' ? field : undefined;
}
