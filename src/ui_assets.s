.intel_syntax noprefix
.section .rodata
.global ui_login_html
.global ui_login_html_len
.global ui_dash_html
.global ui_dash_html_len
ui_login_html:
    .ascii "<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>ngdtin979-server | Auth</title><style>"
    .ascii "body{margin:0;background:#0b1116;color:#e5edf3;font-family:monospace;display:flex;align-items:center;justify-content:center;min-height:100vh}"
    .ascii ".card{width:340px;background:#121b22;border:1px solid #263645;padding:24px;box-sizing:border-box}"
    .ascii "h1{margin:0 0 8px 0;font-size:18px;color:#7cc4fa}p{margin:0 0 16px 0;font-size:12px;color:#93a4b3}"
    .ascii "input{width:100%;box-sizing:border-box;padding:12px;font-size:22px;letter-spacing:6px;text-align:center;background:#090e12;color:#ffffff;border:1px solid #334759;margin-bottom:12px}"
    .ascii "button{width:100%;padding:10px;background:#1f6feb;color:#ffffff;border:0;font-family:monospace;font-size:14px;cursor:pointer}"
    .ascii ".msg{margin-top:10px;font-size:12px;color:#f87171;min-height:16px}"
    .ascii "</style></head><body><div class=\"card\"><h1>ngdtin979-server</h1><p>Enter 6-digit Google Authenticator code</p>"
    .ascii "<form id=\"f\"><input id=\"c\" maxlength=\"6\" inputmode=\"numeric\" autocomplete=\"one-time-code\" autofocus placeholder=\"000000\">"
    .ascii "<button type=\"submit\">Verify TOTP</button></form><div class=\"msg\" id=\"m\"></div></div><script>"
    .ascii "document.getElementById('f').onsubmit=async(e)=>{e.preventDefault();const c=document.getElementById('c').value.trim();"
    .ascii "const r=await fetch('/api/login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({code:c})});"
    .ascii "if(r.ok){location.reload();}else{const d=await r.json().catch(()=>({}));document.getElementById('m').textContent=d.error||('HTTP '+r.status);}};"
    .ascii "</script></body></html>"
ui_login_html_end:
ui_login_html_len:
    .quad ui_login_html_end - ui_login_html
ui_dash_html:
    .ascii "<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>ngdtin979-server | Root Dashboard</title><style>"
    .ascii "body{margin:0;background:#0b1116;color:#e5edf3;font-family:monospace;font-size:13px}"
    .ascii "header{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;padding:10px 16px;background:#121b22;border-bottom:1px solid #263645}"
    .ascii "nav{display:flex;flex-wrap:wrap;gap:6px;padding:10px 16px;background:#0f161c;border-bottom:1px solid #263645}"
    .ascii "button{background:#1c2935;color:#e5edf3;border:1px solid #334759;padding:6px 12px;font-family:monospace;cursor:pointer}"
    .ascii "button.act{background:#1f6feb;border-color:#1f6feb}button.dng{background:#9e2a2b;border-color:#9e2a2b}"
    .ascii "main{padding:16px}pre{background:#121b22;border:1px solid #263645;padding:12px;overflow:auto;white-space:pre-wrap;max-height:62vh}"
    .ascii "input,textarea{background:#090e12;color:#e5edf3;border:1px solid #334759;padding:6px;font-family:monospace;width:100%;box-sizing:border-box}"
    .ascii ".row{display:flex;gap:8px;margin-bottom:10px}"
    .ascii "</style></head><body><header><strong>ngdtin979-server | x86_64 ASM Root Panel (:5556)</strong>"
    .ascii "<div><button onclick=\"logout()\">Logout</button> <button class=\"dng\" onclick=\"shutdownSrv()\">Stop &amp; Rotate Key</button></div></header>"
    .ascii "<nav><button class=\"act\" onclick=\"tab('ov',this)\">Overview</button><button onclick=\"tab('pr',this)\">Processes</button>"
    .ascii "<button onclick=\"tab('sv',this)\">Services &amp; Logs</button><button onclick=\"tab('nw',this)\">Network &amp; UFW</button>"
    .ascii "<button onclick=\"tab('fs',this)\">Files &amp; Console</button></nav><main id=\"v\"></main><script>"
    .ascii "let CSRF='';const v=document.getElementById('v');"
    .ascii "async function api(u,o){o=o||{};o.headers=o.headers||{};if(CSRF)o.headers['X-CSRF-Token']=CSRF;const r=await fetch(u,o);if(r.status===401)location.reload();return r.json();}"
    .ascii "function tab(t,b){document.querySelectorAll('nav button').forEach(x=>x.classList.remove('act'));if(b)b.classList.add('act');"
    .ascii "if(t==='ov')loadOv();else if(t==='pr')loadPr();else if(t==='sv')loadSv();else if(t==='nw')loadNw();else loadFs();}"
    .ascii "async function loadOv(){const d=await api('/api/overview');v.innerHTML='<pre>'+JSON.stringify(d,null,2)+'</pre>';}"
    .ascii "async function loadPr(){const d=await api('/api/procs');v.innerHTML='<div class=\"row\"><input id=\"kp\" placeholder=\"PID to SIGTERM\"><button onclick=\"killPid()\">Send SIGTERM</button></div><pre>'+JSON.stringify(d.procs,null,2)+'</pre>';}"
    .ascii "async function killPid(){const p=document.getElementById('kp').value.trim();await api('/api/proc/signal',{method:'POST',body:JSON.stringify({pid:p})});loadPr();}"
    .ascii "async function loadSv(){const s=await api('/api/services');const l=await api('/api/logs');v.innerHTML='<h3>Systemd Services</h3><pre>'+s.output+'</pre><h3>Journal Logs</h3><pre>'+l.output+'</pre>';}"
    .ascii "async function loadNw(){const n=await api('/api/network');v.innerHTML='<h3>Listening Sockets</h3><pre>'+n.sockets+'</pre><h3>UFW Firewall</h3><pre>'+n.ufw+'</pre>';}"
    .ascii "function loadFs(){v.innerHTML='<div class=\"row\"><input id=\"cmd\" placeholder=\"Root shell command (e.g. uname -a)\"><button onclick=\"runCmd()\">Run</button></div><div class=\"row\"><input id=\"fp\" placeholder=\"Read file path (e.g. /etc/os-release)\"><button onclick=\"readFp()\">Read</button></div><pre id=\"out\"></pre>';}"
    .ascii "async function runCmd(){const c=document.getElementById('cmd').value;const d=await api('/api/exec',{method:'POST',body:JSON.stringify({cmd:c})});document.getElementById('out').textContent=d.output;}"
    .ascii "async function readFp(){const p=document.getElementById('fp').value;const d=await api('/api/fs/read',{method:'POST',body:JSON.stringify({path:p})});document.getElementById('out').textContent=d.output;}"
    .ascii "async function logout(){await api('/api/logout',{method:'POST',body:'{}'});location.reload();}"
    .ascii "async function shutdownSrv(){if(confirm('Stop daemon and wipe RAM TOTP key?')){await api('/api/shutdown',{method:'POST',body:'{}'});v.innerHTML='<pre>Stopped.</pre>';}}"
    .ascii "api('/api/session').then(s=>{if(s&&s.csrf)CSRF=s.csrf;loadOv();});</script></body></html>"
ui_dash_html_end:
ui_dash_html_len:
    .quad ui_dash_html_end - ui_dash_html
