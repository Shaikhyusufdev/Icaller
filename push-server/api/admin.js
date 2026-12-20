// Admin panel page:  https://<your-project>.vercel.app/api/admin
module.exports = (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.status(200).send(PAGE);
};

const PAGE = `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Icaller nox - Admin</title>
<style>
  :root{color-scheme:dark}
  body{margin:0;background:#09090b;color:#fafafa;font-family:system-ui,sans-serif;display:flex;justify-content:center;padding:24px}
  .card{width:100%;max-width:480px;background:#141419;border:1px solid #27272a;border-radius:18px;padding:22px}
  h1{font-size:20px;margin:0 0 4px} p.sub{color:#a1a1aa;margin:0 0 18px;font-size:13px}
  label{display:block;font-size:12px;color:#a1a1aa;margin:14px 0 6px}
  input,textarea{width:100%;box-sizing:border-box;background:#09090b;color:#fff;border:1px solid #27272a;border-radius:10px;padding:11px;font-size:14px}
  textarea{min-height:80px;resize:vertical}
  .row{display:flex;align-items:center;gap:8px;margin-top:14px;font-size:14px}
  .row input{width:auto}
  button{margin-top:18px;width:100%;padding:12px;border:0;border-radius:12px;background:linear-gradient(90deg,#0ea5e9,#6366f1);color:#fff;font-weight:700;font-size:15px;cursor:pointer}
  button.sec{background:#27272a;margin-top:10px}
  #msg{margin-top:14px;font-size:13px;min-height:18px}
  .ok{color:#4ade80}.err{color:#f87171}
</style></head><body>
<div class="card">
  <h1>Icaller nox - Update Panel</h1>
  <p class="sub">Yahan se naya version publish karo. Users ko update popup dikhega.</p>

  <label>Admin password</label>
  <input id="pw" type="password" autocomplete="current-password">
  <button class="sec" onclick="loadCurrent()">Load current settings</button>

  <label>Latest version code (pubspec ka +number, jaise 2)</label>
  <input id="code" type="number" min="1">
  <label>Version name (jaise 1.0.1)</label>
  <input id="name" type="text">
  <label>Download page / APK link (https://...)</label>
  <input id="url" type="url" placeholder="https://yourwebsite.com/icaller">
  <label>Popup message</label>
  <textarea id="message" placeholder="Kya naya hai..."></textarea>
  <div class="row"><input id="force" type="checkbox"><label for="force" style="margin:0;color:#fafafa">Force update (Later button nahi dikhega)</label></div>

  <button onclick="publish()">Publish update</button>
  <div id="msg"></div>
</div>
<script>
  function $(id){return document.getElementById(id)}
  function say(t,ok){var m=$('msg');m.textContent=t;m.className=ok?'ok':'err'}
  function hdr(){return {'Content-Type':'application/json','x-admin-password':$('pw').value}}
  function loadCurrent(){
    fetch('/api/admin-update',{headers:hdr()}).then(function(r){return r.json().then(function(j){return {ok:r.ok,j:j}})})
    .then(function(x){
      if(!x.ok){say(x.j.error||'Error',false);return}
      var d=x.j;
      $('code').value=d.latestVersionCode||'';$('name').value=d.latestVersionName||'';
      $('url').value=d.downloadUrl||'';$('message').value=d.message||'';$('force').checked=!!d.force;
      say('Current settings loaded',true);
    }).catch(function(e){say(String(e),false)});
  }
  function publish(){
    var body={latestVersionCode:$('code').value,latestVersionName:$('name').value,downloadUrl:$('url').value,message:$('message').value,force:$('force').checked};
    fetch('/api/admin-update',{method:'POST',headers:hdr(),body:JSON.stringify(body)})
    .then(function(r){return r.json().then(function(j){return {ok:r.ok,j:j}})})
    .then(function(x){say(x.ok?'Published! Users ko ab popup dikhega.':(x.j.error||'Error'),x.ok)})
    .catch(function(e){say(String(e),false)});
  }
</script></body></html>`;
