import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

import {
  atualizarCliente,
  excluirCliente,
  registrarCliente,
} from '../lib/client_operations.js';
import {
  atualizarEntrega,
  excluirEntrega,
  registrarEntrega,
} from '../lib/delivery_operations.js';
import {
  excluirPagamento,
  registrarPagamento,
  atualizarPagamento,
} from '../lib/payment_operations.js';
import { normalizePhone, phoneIndexId } from '../lib/phone_index.js';

const projectId = 'demo-distribuim';
const app = initializeApp({ projectId }, `operations-${process.pid}`);
const db = getFirestore(app);
const collections = [
  'motoristas',
  'clientes',
  'entregas',
  'pagamentos',
  'comprovantes',
  'telefone_indices',
];

async function clearCollections() {
  for (const collectionName of collections) {
    const snapshot = await db.collection(collectionName).get();
    if (snapshot.empty) continue;
    const batch = db.batch();
    snapshot.docs.forEach((document) => batch.delete(document.ref));
    await batch.commit();
  }
}

async function seedProfiles() {
  await Promise.all([
    db.collection('motoristas').doc('driver@example.com').set({
      nome: 'Motorista',
    }),
    db.collection('motoristas').doc('other@example.com').set({
      nome: 'Outro motorista',
      cargo: 'motorista',
    }),
    db.collection('motoristas').doc('admin@example.com').set({
      nome: 'Admin',
      cargo: 'admin',
    }),
  ]);
}

async function seedClient(id, overrides = {}) {
  const data = {
    id,
    nome: 'Cliente',
    telefone: '11999999999',
    endereco: { rua: 'Rua A', complemento: '', cidade: 'Santos' },
    motoristaResponsavel: {
      id: 'driver@example.com',
      nome: 'Motorista',
    },
    permiteVendasAPrazo: true,
    financeiro: {
      saldoPendente: 50,
      totalComprado: 0,
      ultimaEntrega: '',
    },
    ultimasEntregas: [],
    ...overrides,
  };
  await db.collection('clientes').doc(id).set(data);
  const normalizedPhone = normalizePhone(data.telefone);
  await db.collection('telefone_indices').doc(phoneIndexId(normalizedPhone))
    .set({ clienteId: id });
  return data;
}

before(async () => {
  await clearCollections();
  await seedProfiles();
});

beforeEach(async () => {
  await clearCollections();
  await seedProfiles();
});

after(async () => {
  await deleteApp(app);
});

test('phone normalization and index ids are stable and do not expose phone digits', () => {
  assert.equal(normalizePhone('+55 (11) 99999-9999'), '5511999999999');
  assert.equal(
    phoneIndexId('5511999999999'),
    phoneIndexId('5511999999999'),
  );
  assert.notEqual(phoneIndexId('5511999999999'), '5511999999999');
  assert.throws(() => normalizePhone('---'));
});

test('client creation reserves the normalized phone in the same transaction', async () => {
  await registrarCliente(db, 'driver@example.com', {
    nome: 'Novo cliente',
    rua: 'Rua B',
    complemento: '',
    cidade: 'Santos',
    telefone: '(11) 99999-8888',
    idMotoristaResp: 'driver@example.com',
    permiteVendasAPrazo: true,
  });

  const clients = await db.collection('clientes').get();
  assert.equal(clients.size, 1);
  const client = clients.docs[0];
  assert.equal(client.data().motoristaResponsavel.id, 'driver@example.com');
  const index = await db.collection('telefone_indices')
    .doc(phoneIndexId('11999998888'))
    .get();
  assert.equal(index.data().clienteId, client.id);
});

test('client creation rejects normalized duplicates and forces driver assignment', async () => {
  await seedClient('existing-client');

  await assert.rejects(
    registrarCliente(db, 'driver@example.com', {
      nome: 'Duplicado',
      rua: 'Rua B',
      complemento: '',
      cidade: 'Santos',
      telefone: '(11) 99999-9999',
      idMotoristaResp: 'driver@example.com',
    }),
    (error) => error.code === 'already-exists',
  );
  await registrarCliente(db, 'driver@example.com', {
    nome: 'Outro',
    rua: 'Rua B',
    complemento: '',
    cidade: 'Santos',
    telefone: '11999998888',
    idMotoristaResp: 'other@example.com',
  });
  const clients = await db.collection('clientes').get();
  assert.equal(clients.size, 2);
  assert.equal(
    clients.docs.find((client) => client.data().nome === 'Outro')
      .data().motoristaResponsavel.id,
    'driver@example.com',
  );
});

test('client update changes only profile fields and safely replaces its phone index', async () => {
  await seedClient('client-1');

  await atualizarCliente(db, 'driver@example.com', {
    id: 'client-1',
    nome: 'Nome atualizado',
    rua: 'Rua nova',
    complemento: 'Fundos',
    cidade: 'Guarujá',
    telefone: '11988887777',
    permiteVendasAPrazo: false,
  });

  const client = await db.collection('clientes').doc('client-1').get();
  assert.equal(client.data().nome, 'Nome atualizado');
  assert.equal(client.data().endereco.cidade, 'Guarujá');
  assert.equal(client.data().permiteVendasAPrazo, true);
  assert.equal(client.data().financeiro.saldoPendente, 50);
  assert.equal(client.data().ultimasEntregas.length, 0);
  assert.equal(
    (await db.collection('telefone_indices')
      .doc(phoneIndexId('11988887777'))
      .get()).data().clienteId,
    'client-1',
  );
  assert.equal(
    (await db.collection('telefone_indices')
      .doc(phoneIndexId('11999999999'))
      .get()).exists,
    false,
  );
});

test('delivery creation recalculates pending balance and stores proof as binary', async () => {
  await seedClient('client-1');
  const comprovanteBase64 = Buffer.from([1, 2, 3]).toString('base64');

  await registrarEntrega(db, 'driver@example.com', {
    dataEntrega: '11/10/2026',
    idMotorista: 'driver@example.com',
    nomeMotorista: 'forged name',
    idCliente: 'client-1',
    nomeCliente: 'forged client',
    cidadeCliente: 'forged city',
    quantidadeSacos: 2,
    precoUnitario: 80,
    valorPago: 50,
    valorPendente: 9999,
    formaPagamento: 'Pix',
    pago: true,
    entregue: false,
    observacao: 'Teste',
    comprovanteBase64,
  });

  const deliveries = await db.collection('entregas').get();
  assert.equal(deliveries.size, 1);
  const delivery = deliveries.docs[0];
  assert.equal(delivery.data().cliente.nome, 'Cliente');
  assert.equal(delivery.data().cliente.cidade, 'Santos');
  assert.equal(delivery.data().financeiro.valorTotal, 160);
  assert.equal(delivery.data().financeiro.valorPendente, 110);
  assert.equal(delivery.data().status.pago, false);
  assert.equal(delivery.data().status.entregue, true);
  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    160,
  );
  const proof = await db.collection('comprovantes').doc(delivery.id).get();
  assert.deepEqual([...proof.data().imagem], [1, 2, 3]);
});

test('delivery edit preserves client and delivered status while applying the balance delta', async () => {
  await seedClient('client-1');
  await db.collection('entregas').doc('delivery-1').set({
    motorista: { id: 'driver@example.com', nome: 'Motorista' },
    cliente: { id: 'client-1', nome: 'Cliente', cidade: 'Santos' },
    quantidadeSacos: 1,
    financeiro: {
      precoUnitario: 80,
      valorTotal: 80,
      valorPago: 0,
      valorPendente: 80,
    },
    status: { pago: false, entregue: false },
  });

  await atualizarEntrega(db, 'driver@example.com', {
    id: 'delivery-1',
    dataEntrega: '12/10/2026',
    idMotorista: 'driver@example.com',
    quantidadeSacos: 2,
    precoUnitario: 90,
    valorPago: 50,
    valorPendente: -500,
    formaPagamento: 'Pix',
    pago: true,
    observacao: 'Atualizada',
  });

  const delivery = await db.collection('entregas').doc('delivery-1').get();
  assert.equal(delivery.data().cliente.id, 'client-1');
  assert.equal(delivery.data().financeiro.valorPendente, 130);
  assert.equal(delivery.data().status.pago, false);
  assert.equal(delivery.data().status.entregue, false);
  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    100,
  );
});

test('payment create, update and admin delete apply only the corresponding balance deltas', async () => {
  await seedClient('client-1');
  await registrarPagamento(db, 'driver@example.com', {
    data: '11/10/2026',
    idMotorista: 'driver@example.com',
    idCliente: 'client-1',
    valor: 20,
    formaPagamento: 'Pix',
  });
  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    30,
  );

  const payment = (await db.collection('pagamentos').get()).docs[0];
  await atualizarPagamento(db, 'driver@example.com', {
    id: payment.id,
    data: '12/10/2026',
    idMotorista: 'driver@example.com',
    valor: 35,
    formaPagamento: 'Dinheiro',
  });
  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    15,
  );

  await assert.rejects(
    excluirPagamento(db, 'driver@example.com', { id: payment.id }),
    (error) => error.code === 'permission-denied',
  );
  await excluirPagamento(db, 'admin@example.com', { id: payment.id });
  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    50,
  );
  assert.equal((await db.collection('pagamentos').doc(payment.id).get()).exists, false);
});

test('deleting a client with delivery history is rejected', async () => {
  await seedClient('client-1');
  await db.collection('entregas').doc('delivery-1').set({
    cliente: { id: 'client-1' },
  });

  await assert.rejects(
    excluirCliente(db, 'admin@example.com', { id: 'client-1' }),
    (error) => error.code === 'failed-precondition',
  );
  assert.equal((await db.collection('clientes').doc('client-1').get()).exists, true);
});

test('delivery deletion reverts the pending amount and removes its proof', async () => {
  await seedClient('client-1');
  await db.collection('entregas').doc('delivery-1').set({
    motorista: { id: 'driver@example.com' },
    cliente: { id: 'client-1' },
    financeiro: { valorPendente: 20 },
  });
  await db.collection('comprovantes').doc('delivery-1').set({
    imagem: Buffer.from([1]),
  });
  await db.collection('clientes').doc('client-1').update({
    'financeiro.saldoPendente': FieldValue.increment(20),
  });

  await excluirEntrega(db, 'admin@example.com', { id: 'delivery-1' });

  assert.equal(
    (await db.collection('clientes').doc('client-1').get())
      .data().financeiro.saldoPendente,
    50,
  );
  assert.equal((await db.collection('entregas').doc('delivery-1').get()).exists, false);
  assert.equal((await db.collection('comprovantes').doc('delivery-1').get()).exists, false);
});
