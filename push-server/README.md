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

## Admin panel (app update popup)
- Extra env var in Vercel: `ADMIN_PASSWORD` (your admin password), then redeploy.
- Open `https://<your-project>.vercel.app/api/admin`, enter password, fill version code / name /
  download link / message, press Publish.
- Release flow: bump `version: 1.0.1+2` in pubspec.yaml -> build APK -> upload APK on your website ->
  in admin panel set Latest version code = 2 and the website link.
