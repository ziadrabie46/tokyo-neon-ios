// Tokyo Neon desktop wrapper: serves the game folder over a local port (fixed, so saves persist) and opens it in a window.
const {app,BrowserWindow,Menu,ipcMain}=require('electron');const http=require('http'),fs=require('fs'),path=require('path');
// uncapped frame rate (up to the monitor / GPU: 144, 240 Hz...)
app.commandLine.appendSwitch('disable-frame-rate-limit');app.commandLine.appendSwitch('disable-gpu-vsync');app.commandLine.appendSwitch('ignore-gpu-blocklist');app.commandLine.appendSwitch('enable-gpu-rasterization');
const root=path.join(__dirname,'game');
const UPD=require('./updater.js')(app.getPath('userData'),root);UPD.boot();
const T={'.html':'text/html; charset=utf-8','.js':'text/javascript','.glb':'model/gltf-binary','.woff2':'font/woff2','.png':'image/png','.jpg':'image/jpeg','.json':'application/json','.txt':'text/plain','.css':'text/css','.webp':'image/webp','.wav':'audio/wav','.mp3':'audio/mpeg'};
const srv=http.createServer((q,r)=>{let u=decodeURIComponent(q.url.split('?')[0]);if(u==='/')u='/index.html';const f=UPD.resolve(u.slice(1))||path.join(root,path.normalize(u));
  if(!f.startsWith(root)&&!f.startsWith(app.getPath('userData'))){r.writeHead(403);return r.end()}fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);return r.end()}r.writeHead(200,{'Content-Type':T[path.extname(f).toLowerCase()]||'application/octet-stream'});r.end(d)})});
function open(port){const w=new BrowserWindow({width:1280,height:720,minWidth:800,minHeight:450,backgroundColor:'#07050f',autoHideMenuBar:true,title:'Tokyo Neon · طوكيو نيون',icon:path.join(__dirname,'icon.ico'),webPreferences:{contextIsolation:true,backgroundThrottling:false,preload:path.join(__dirname,'preload.js')}});
  Menu.setApplicationMenu(null);const url='http://127.0.0.1:'+port+'/index.html';w.loadURL(url);
  ipcMain.removeAllListeners('upd');ipcMain.on('upd',(e,c)=>{const send=m=>{if(!e.sender.isDestroyed())e.sender.send('upd',m)};
    if(c==='check')UPD.check(send);else if(c==='start')UPD.start(send);else if(c==='ok')UPD.ok();else if(c==='apply')w.webContents.session.clearCache().then(()=>w.loadURL(url))});
  w.webContents.on('before-input-event',(e,i)=>{if(i.type==='keyDown'&&(i.key==='F11'||(i.alt&&i.key==='Enter'))){w.setFullScreen(!w.isFullScreen());e.preventDefault()}})}
app.whenReady().then(()=>{srv.once('error',()=>srv.listen(0,'127.0.0.1',()=>open(srv.address().port)));srv.listen(47831,'127.0.0.1',()=>open(47831))});
app.on('window-all-closed',()=>app.quit());
