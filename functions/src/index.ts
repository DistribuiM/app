import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { setGlobalOptions } from 'firebase-functions';
import { onCall, type CallableRequest, HttpsError } from 'firebase-functions/https';

import * as clients from './client_operations.js';
import * as deliveries from './delivery_operations.js';
import * as payments from './payment_operations.js';

initializeApp();
setGlobalOptions({ region: 'us-central1', maxInstances: 20 });

const db = getFirestore();

function emailFrom(request: CallableRequest<unknown>): string {
  const email = request.auth?.token.email;
  if (typeof email !== 'string' || !email) {
    throw new HttpsError('unauthenticated', 'Faça login novamente.');
  }
  return email;
}

export const registrarCliente = onCall(async (request) => {
  await clients.registrarCliente(db, emailFrom(request), request.data);
  return null;
});

export const atualizarCliente = onCall(async (request) => {
  await clients.atualizarCliente(db, emailFrom(request), request.data);
  return null;
});

export const excluirCliente = onCall(async (request) => {
  await clients.excluirCliente(db, emailFrom(request), request.data);
  return null;
});

export const buscarClientePorTelefone = onCall(async (request) => {
  return clients.buscarClientePorTelefone(
    db,
    emailFrom(request),
    request.data,
  );
});

export const registrarEntrega = onCall(async (request) => {
  await deliveries.registrarEntrega(db, emailFrom(request), request.data);
  return null;
});

export const atualizarEntrega = onCall(async (request) => {
  await deliveries.atualizarEntrega(db, emailFrom(request), request.data);
  return null;
});

export const excluirEntrega = onCall(async (request) => {
  await deliveries.excluirEntrega(db, emailFrom(request), request.data);
  return null;
});

export const registrarPagamento = onCall(async (request) => {
  await payments.registrarPagamento(db, emailFrom(request), request.data);
  return null;
});

export const atualizarPagamento = onCall(async (request) => {
  await payments.atualizarPagamento(db, emailFrom(request), request.data);
  return null;
});

export const excluirPagamento = onCall(async (request) => {
  await payments.excluirPagamento(db, emailFrom(request), request.data);
  return null;
});
