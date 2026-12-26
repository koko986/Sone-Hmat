self.addEventListener('push',event=>{
 let data={};try{data=event.data?event.data.json():{}}catch{}
 const url=typeof data.url==='string'&&data.url.startsWith('/#')?data.url:'/#chats';
 event.waitUntil(self.registration.showNotification(data.title||'Sone Hmat',{body:data.body||'You have an update.',icon:'/logo.svg',badge:'/logo.svg',tag:data.tag||'sone-hmat',data:{url}}));
});
self.addEventListener('notificationclick',event=>{
 event.notification.close();const path=event.notification.data?.url||'/#chats';
 const target=new URL(path,self.location.origin).href;
 event.waitUntil(clients.matchAll({type:'window',includeUncontrolled:true}).then(async windows=>{
  const same=windows.find(w=>w.url.startsWith(self.location.origin+'/'));
  if(same){await same.navigate(target);return same.focus()}
  return clients.openWindow(target);
 }));
});
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil(clients.claim()));
