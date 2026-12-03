// Bridge for in-game updates: the page sends commands, the main process answers through a callback.
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('tnUpd',{send:c=>ipcRenderer.send('upd',String(c)),on:cb=>ipcRenderer.on('upd',(e,m)=>cb(m))});
