# Build DebtFlow from GitHub

DebtFlow has a GitHub Actions workflow at `.github/workflows/build.yml`. It builds the Flutter website and Android APK in GitHub's cloud runners, so a laptop is not required.

## One-time setup

1. Open the repository's **Settings** on GitHub.
2. Open **Secrets and variables → Actions**.
3. Add these two repository secrets:
   - `SUPABASE_URL` = `https://badmmmvykuumbuomnwxa.supabase.co`
   - `SUPABASE_ANON_KEY` = your Supabase publishable key (or legacy anon key).
4. Never add a Supabase service-role key or database password.

## Run a build

1. Open the repository's **Actions** tab.
2. Choose **Build DebtFlow**.
3. Tap **Run workflow** and confirm.
4. Wait for the workflow to finish.
5. Open the successful run and download the `debtflow-builds` artifact.

The artifact contains the web build folder and Android APK.

## Important

- A successful cloud build does not by itself mean the app is production-ready.
- Test sign-up, sign-in, business setup, customer creation, debt creation, and payment recording with test data first.
- The Android APK is currently an unsigned/unconfigured release build. Before public distribution, configure Android app signing and store details.
- The website files still need to be deployed to a hosting provider.
- Keep Supabase Row Level Security enabled. The publishable key is intended for client apps; the service-role key is never safe to put in an app.
