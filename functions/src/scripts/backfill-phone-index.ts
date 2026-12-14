import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

import { normalizePhone, phoneIndexId } from '../phone_index.js';

const EXPECTED_PROJECT_ID = 'distribuim-80438';
const CLIENTES = 'clientes';
const INDICES = 'telefone_indices';
const BATCH_SIZE = 400;

interface PhoneRecord {
  clientId: string;
  normalizedPhone: string;
  indexId: string;
}

function maskPhone(phone: string): string {
  return `****${phone.slice(-4)}`;
}

async function main(): Promise<void> {
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    throw new Error(
      'Defina GOOGLE_APPLICATION_CREDENTIALS para o arquivo de credenciais local.',
    );
  }
  if (process.env.GCLOUD_PROJECT !== EXPECTED_PROJECT_ID) {
    throw new Error(
      `Defina GCLOUD_PROJECT=${EXPECTED_PROJECT_ID} antes de executar a migração.`,
    );
  }

  initializeApp({
    credential: applicationDefault(),
    projectId: EXPECTED_PROJECT_ID,
  });
  const db = getFirestore();
  const clients = await db.collection(CLIENTES).get();
  const records: PhoneRecord[] = [];
  const phoneGroups = new Map<string, string[]>();
  const invalidClients: string[] = [];

  for (const client of clients.docs) {
    const rawPhone = client.data().telefone;
    if (typeof rawPhone !== 'string') {
      invalidClients.push(client.id);
      continue;
    }
    try {
      const normalizedPhone = normalizePhone(rawPhone);
      const ids = phoneGroups.get(normalizedPhone) ?? [];
      ids.push(client.id);
      phoneGroups.set(normalizedPhone, ids);
      records.push({
        clientId: client.id,
        normalizedPhone,
        indexId: phoneIndexId(normalizedPhone),
      });
    } catch {
      invalidClients.push(client.id);
    }
  }

  const duplicates = [...phoneGroups.entries()].filter(
    ([, clientIds]) => clientIds.length > 1,
  );
  if (invalidClients.length || duplicates.length) {
    if (invalidClients.length) {
      console.error(`Telefones inválidos nos clientes: ${invalidClients.join(', ')}`);
    }
    for (const [phone, clientIds] of duplicates) {
      console.error(
        `Colisão ${maskPhone(phone)} nos clientes: ${clientIds.join(', ')}`,
      );
    }
    throw new Error(
      'Resolva os registros listados e execute novamente; nenhum índice foi gravado.',
    );
  }

  const existing = new Map<string, string>();
  for (let offset = 0; offset < records.length; offset += BATCH_SIZE) {
    const chunk = records.slice(offset, offset + BATCH_SIZE);
    const snapshots = await db.getAll(
      ...chunk.map((record) => db.collection(INDICES).doc(record.indexId)),
    );
    snapshots.forEach((snapshot, index) => {
      if (snapshot.exists) {
        const clientId = snapshot.data()?.clienteId;
        existing.set(
          chunk[index].indexId,
          typeof clientId === 'string' ? clientId : '',
        );
      }
    });
  }

  const conflicts = records.filter((record) => {
    const existingClientId = existing.get(record.indexId);
    return existingClientId !== undefined
      && existingClientId !== record.clientId;
  });
  if (conflicts.length) {
    for (const record of conflicts) {
      console.error(
        `Índice em conflito para ${maskPhone(record.normalizedPhone)}: cliente ${record.clientId}.`,
      );
    }
    throw new Error(
      'Resolva os índices em conflito; nenhum índice novo foi gravado.',
    );
  }

  const pending = records.filter(
    (record) => !existing.has(record.indexId),
  );
  console.log(
    `Clientes válidos: ${records.length}. Índices novos: ${pending.length}.`,
  );
  if (!process.argv.includes('--apply')) {
    console.log('Dry-run: use -- --apply para gravar os índices.');
    return;
  }

  for (let offset = 0; offset < pending.length; offset += BATCH_SIZE) {
    const batch = db.batch();
    for (const record of pending.slice(offset, offset + BATCH_SIZE)) {
      batch.create(db.collection(INDICES).doc(record.indexId), {
        clienteId: record.clientId,
        criadoEm: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
  console.log('Migração do índice de telefones concluída.');
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});
