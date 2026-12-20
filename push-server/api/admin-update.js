// Admin API: read / write Firestore doc config/app_update.
// Env: FIREBASE_SERVICE_ACCOUNT, ADMIN_PASSWORD
const crypto = require('crypto');
const { admin, db } = require('../lib/firebase');

function passwordOk(given) {
  const a = Buffer.from(String(given || ''));
  const b = Buffer.from(String(process.env.ADMIN_PASSWORD || ''));
  return b.length > 0 && a.length === b.length && crypto.timingSafeEqual(a, b);
}

module.exports = async (req, res) => {
  if (!passwordOk(req.headers['x-admin-password'])) {
    return res.status(401).json({ error: 'Wrong password' });
  }
  const ref = db.collection('config').doc('app_update');

  try {
    if (req.method === 'GET') {
      const snap = await ref.get();
      return res.status(200).json(snap.exists ? snap.data() : {});
    }

    if (req.method === 'POST') {
      const b = req.body || {};
      const code = parseInt(b.latestVersionCode, 10);
      const url = String(b.downloadUrl || '').trim();
      if (!Number.isInteger(code) || code < 1) {
        return res.status(400).json({ error: 'Version code must be a number (1,2,3...)' });
      }
      if (!/^https:\/\//i.test(url)) {
        return res.status(400).json({ error: 'Download URL must start with https://' });
      }
      await ref.set({
        latestVersionCode: code,
        latestVersionName: String(b.latestVersionName || '').slice(0, 30),
        downloadUrl: url,
        message: String(b.message || '').slice(0, 500),
        force: b.force === true,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return res.status(200).json({ ok: true });
    }

    return res.status(405).json({ error: 'GET or POST only' });
  } catch (e) {
    console.error(e);
    return res.status(500).json({ error: String(e.message || e) });
  }
};
