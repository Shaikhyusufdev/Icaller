// Icaller nox push server (Vercel serverless function, free tier).
// Sends high-priority FCM *data* messages so the Flutter app can show
// the call / message notification itself (custom ringtone, full-screen intent).
//
// Env vars (Vercel -> Settings -> Environment Variables):
//   FIREBASE_SERVICE_ACCOUNT  = full service-account JSON (one line)
//   NOTIFY_SECRET             = any long random string (same as AppConfig.pushApiSecret)

const admin = require('firebase-admin');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(
      JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)
    ),
  });
}

const db = admin.firestore();

async function getToken(userId) {
  if (!userId) return null;
  const snap = await db.collection('users').doc(userId).get();
  return snap.exists ? snap.data().fcmToken || null : null;
}

module.exports = async (req, res) => {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'POST only' });
  }
  if (req.headers['x-api-key'] !== process.env.NOTIFY_SECRET) {
    return res.status(401).json({ error: 'unauthorized' });
  }

  try {
    const b = req.body || {};
    let toId = null;
    let data = null;
    let ttlMs = 60000;

    if (b.type === 'call' || b.type === 'call_cancel') {
      // Trust only the Firestore call document, not the request body.
      const callSnap = await db.collection('calls').doc(String(b.callId || '')).get();
      if (!callSnap.exists) return res.status(404).json({ error: 'call not found' });
      const c = callSnap.data();
      toId = c.calleeId;

      if (b.type === 'call') {
        ttlMs = 45000; // ringing only matters for ~45s
        data = {
          type: 'call',
          callId: callSnap.id,
          callerId: String(c.callerId || ''),
          callerUsername: String(c.callerUsername || 'Unknown'),
          isVideo: String(c.isVideo === true),
        };
      } else {
        ttlMs = 30000;
        data = { type: 'call_cancel', callId: callSnap.id };
      }
    } else if (b.type === 'message') {
      toId = String(b.toId || '');
      const fromId = String(b.fromId || '');
      const fromSnap = await db.collection('users').doc(fromId).get();
      if (!fromSnap.exists) return res.status(404).json({ error: 'sender not found' });
      const f = fromSnap.data();
      ttlMs = 24 * 60 * 60 * 1000; // deliver later if phone is off
      data = {
        type: 'message',
        chatId: String(b.chatId || ''),
        fromId,
        fromName: String(f.displayName || f.username || 'New message'),
        text: String(b.text || '').slice(0, 300),
      };
    } else if (b.type === 'request') {
      toId = String(b.toId || '');
      const fromId = String(b.fromId || '');
      const reqSnap = await db
        .collection('users').doc(toId)
        .collection('requests').doc(fromId).get();
      if (!reqSnap.exists) return res.status(404).json({ error: 'request not found' });
      const r = reqSnap.data();
      ttlMs = 24 * 60 * 60 * 1000;
      data = {
        type: 'request',
        fromId,
        fromName: String(r.fromDisplayName || r.fromUsername || 'Someone'),
        reqType: String(r.type || 'save'),
      };
    } else {
      return res.status(400).json({ error: 'bad type' });
    }

    const token = await getToken(toId);
    if (!token) return res.status(200).json({ ok: false, reason: 'no token' });

    try {
      await admin.messaging().send({
        token,
        data,
        android: { priority: 'high', ttl: ttlMs },
      });
      return res.status(200).json({ ok: true });
    } catch (e) {
      if (
        e.code === 'messaging/registration-token-not-registered' ||
        e.code === 'messaging/invalid-registration-token'
      ) {
        await db.collection('users').doc(toId).update({
          fcmToken: admin.firestore.FieldValue.delete(),
        });
        return res.status(200).json({ ok: false, reason: 'stale token removed' });
      }
      throw e;
    }
  } catch (e) {
    console.error(e);
    return res.status(500).json({ error: String(e.message || e) });
  }
};
