import { readFile } from 'node:fs/promises';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  Bytes,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

const projectId = 'demo-distribuim';
let environment;

const seed = async () => {
  await environment.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await Promise.all([
      setDoc(doc(db, 'motoristas', 'driver@example.com'), {
        nome: 'Motorista',
      }),
      setDoc(doc(db, 'motoristas', 'other@example.com'), {
        nome: 'Outro motorista',
        cargo: 'motorista',
      }),
      setDoc(doc(db, 'motoristas', 'admin@example.com'), {
        nome: 'Admin',
        cargo: 'admin',
      }),
      setDoc(doc(db, 'clientes', 'owned-client'), {
        motoristaResponsavel: { id: 'driver@example.com' },
      }),
      setDoc(doc(db, 'clientes', 'other-client'), {
        motoristaResponsavel: { id: 'other@example.com' },
      }),
      setDoc(doc(db, 'entregas', 'own-delivery'), {
        motorista: { id: 'driver@example.com' },
        cliente: { id: 'other-client' },
      }),
      setDoc(doc(db, 'entregas', 'owned-client-delivery'), {
        motorista: { id: 'other@example.com' },
        cliente: { id: 'owned-client' },
      }),
      setDoc(doc(db, 'entregas', 'foreign-delivery'), {
        motorista: { id: 'other@example.com' },
        cliente: { id: 'other-client' },
      }),
      setDoc(doc(db, 'pagamentos', 'owned-client-payment'), {
        motorista: { id: 'other@example.com' },
        cliente: { id: 'owned-client' },
      }),
      setDoc(doc(db, 'pagamentos', 'foreign-payment'), {
        motorista: { id: 'other@example.com' },
        cliente: { id: 'other-client' },
      }),
      setDoc(doc(db, 'comprovantes', 'own-delivery'), {
        imagem: Bytes.fromUint8Array(new Uint8Array([1])),
      }),
      setDoc(doc(db, 'comprovantes', 'owned-client-delivery'), {
        imagem: Bytes.fromUint8Array(new Uint8Array([2])),
      }),
      setDoc(doc(db, 'comprovantes', 'foreign-delivery'), {
        imagem: Bytes.fromUint8Array(new Uint8Array([3])),
      }),
      setDoc(doc(db, 'telefone_indices', 'private-index'), {
        clienteId: 'owned-client',
      }),
    ]);
  });
};

before(async () => {
  environment = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  await seed();
});

after(async () => {
  await environment?.cleanup();
});

test('unauthenticated requests cannot read application collections', async () => {
  const db = environment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'clientes', 'owned-client')));
  await assertFails(getDocs(collection(db, 'entregas')));
});

test('motoristas can read their profile and assigned clients only', async () => {
  const db = environment
    .authenticatedContext('driver-uid', { email: 'driver@example.com' })
    .firestore();

  await assertSucceeds(getDoc(doc(db, 'motoristas', 'driver@example.com')));
  await assertFails(getDoc(doc(db, 'motoristas', 'other@example.com')));
  await assertFails(getDocs(collection(db, 'motoristas')));
  await assertSucceeds(getDoc(doc(db, 'clientes', 'owned-client')));
  await assertFails(getDoc(doc(db, 'clientes', 'other-client')));
  await assertSucceeds(
    getDocs(query(
      collection(db, 'clientes'),
      where('motoristaResponsavel.id', '==', 'driver@example.com'),
    )),
  );
});

test('motoristas can read their deliveries and all history for assigned clients', async () => {
  const db = environment
    .authenticatedContext('driver-uid', { email: 'driver@example.com' })
    .firestore();

  await assertSucceeds(getDoc(doc(db, 'entregas', 'own-delivery')));
  await assertSucceeds(getDoc(doc(db, 'entregas', 'owned-client-delivery')));
  await assertFails(getDoc(doc(db, 'entregas', 'foreign-delivery')));
  await assertSucceeds(
    getDocs(query(
      collection(db, 'entregas'),
      where('motorista.id', '==', 'driver@example.com'),
    )),
  );
  await assertSucceeds(
    getDocs(query(
      collection(db, 'entregas'),
      where('cliente.id', '==', 'owned-client'),
    )),
  );
  await assertFails(getDocs(collection(db, 'entregas')));
});

test('motoristas can read payments only for their own work or assigned clients', async () => {
  const db = environment
    .authenticatedContext('driver-uid', { email: 'driver@example.com' })
    .firestore();

  await assertSucceeds(getDoc(doc(db, 'pagamentos', 'owned-client-payment')));
  await assertFails(getDoc(doc(db, 'pagamentos', 'foreign-payment')));
  await assertSucceeds(
    getDocs(query(
      collection(db, 'pagamentos'),
      where('cliente.id', '==', 'owned-client'),
    )),
  );
  await assertFails(getDocs(collection(db, 'pagamentos')));
});

test('comprovantes follow the delivery and assigned-client access policy', async () => {
  const db = environment
    .authenticatedContext('driver-uid', { email: 'driver@example.com' })
    .firestore();

  await assertSucceeds(getDoc(doc(db, 'comprovantes', 'own-delivery')));
  await assertSucceeds(
    getDoc(doc(db, 'comprovantes', 'owned-client-delivery')),
  );
  await assertFails(getDoc(doc(db, 'comprovantes', 'foreign-delivery')));
});

test('admins can read reports and users but cannot write protected data directly', async () => {
  const db = environment
    .authenticatedContext('admin-uid', { email: 'admin@example.com' })
    .firestore();

  await assertSucceeds(getDocs(collection(db, 'clientes')));
  await assertSucceeds(getDocs(collection(db, 'entregas')));
  await assertSucceeds(getDocs(collection(db, 'pagamentos')));
  await assertSucceeds(getDocs(collection(db, 'motoristas')));
  await assertFails(setDoc(doc(db, 'clientes', 'new-client'), {}));
  await assertFails(updateDoc(doc(db, 'clientes', 'owned-client'), {
    'financeiro.saldoPendente': 100,
  }));
  await assertFails(deleteDoc(doc(db, 'entregas', 'own-delivery')));
  await assertFails(setDoc(doc(db, 'telefone_indices', 'new-index'), {}));
});
