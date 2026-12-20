# Icaller push server (Vercel, free)

1. `cd push-server`
2. `npm i -g vercel` then `vercel login`
3. `vercel --prod`  (project name e.g. icaller-push)
4. Vercel dashboard -> project -> Settings -> Environment Variables:
   - FIREBASE_SERVICE_ACCOUNT = contents of the service-account JSON (Firebase Console ->
     Project settings -> Service accounts -> Generate new private key). Never commit this file.
   - NOTIFY_SECRET = any long random string
5. `vercel --prod` again (so env vars apply)
6. In the app: lib/config/app_config.dart ->
   pushApiUrl = 'https://<your-project>.vercel.app/api/notify'
   pushApiSecret = same value as NOTIFY_SECRET
