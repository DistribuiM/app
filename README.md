# Aplicativo web/mobile DistribuiM

Aplicativo de gerenciamento de entregas para uma empresa de distribuição de milho verde e derivados.

## Firestore Security

Firestore reads are restricted by [`firestore.rules`](./firestore.rules).
Client, delivery, and payment writes go through authenticated Cloud Functions;
direct Firestore writes from the app are denied. Reports and unfiltered user
listings are available only to admins. Function authorization uses the
`motoristas/{email}` profile; documents without `cargo` are treated as drivers.
Create and update admin profiles through a trusted administrative process, not
from the app.

Client phone numbers are ordinary fields and may be shared by multiple
clients. The app and Cloud Functions validate Brazilian numbers with DDD
(10 or 11 digits), optionally prefixed by `+55`.

The old private phone index is no longer used. To inspect and optionally
delete its existing documents:

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\secure\service-account.json'
$env:GCLOUD_PROJECT = 'distribuim-80438'
Set-Location functions
npm install
npm run cleanup:phone-index
npm run cleanup:phone-index -- --apply
```

The cleanup command is a dry run unless `--apply` is passed. It deletes only
documents in `telefone_indices`, never client records. Keep the service-account
file outside the repository and never commit it.

Run the Firestore Rules and backend tests from `functions/` with
`npm test` (requires the Firebase CLI emulator and a supported Java runtime).
Deploy Cloud Functions before releasing the updated app. Deploy the Rules only
after the updated app is available, because older app versions still attempt
direct writes and those will be rejected. Cloud Functions deployment requires
the Firebase project to have billing enabled.