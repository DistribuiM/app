import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

const EXPECTED_PROJECT_ID = 'distribuim-80438';
const INDICES_TELEFONE = 'telefone_indices';
const BATCH_SIZE = 400;

async function main(): Promise<void> {
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    throw new Error(
      'Defina GOOGLE_APPLICATION_CREDENTIALS para o arquivo de credenciais local.',
    );
  }
  if (process.env.GCLOUD_PROJECT !== EXPECTED_PROJECT_ID) {
    throw new Error(
      `Defina GCLOUD_PROJECT=${EXPECTED_PROJECT_ID} antes da limpeza.`,
    );
  }

  initializeApp({
    credential: applicationDefault(),
    projectId: EXPECTED_PROJECT_ID,
  });
  const db = getFirestore();
  const collection = db.collection(INDICES_TELEFONE);

  if (!process.argv.includes('--apply')) {
    const snapshot = await collection.get();
    console.log(
      `Dry-run: ${snapshot.size} documentos em ${INDICES_TELEFONE}. Use -- --apply para excluí-los.`,
    );
    return;
  }

  let deleted = 0;
  while (true) {
    const snapshot = await collection.limit(BATCH_SIZE).get();
    if (snapshot.empty) break;

    const batch = db.batch();
    snapshot.docs.forEach((document) => batch.delete(document.ref));
    await batch.commit();
    deleted += snapshot.size;
  }

  console.log(`Documentos excluídos de ${INDICES_TELEFONE}: ${deleted}.`);
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});
