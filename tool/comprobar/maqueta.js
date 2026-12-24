// Captura la maqueta. uso: node maqueta.js <index.html> <salida> <Computadora|Teléfono> <alto> R1 R3_1 ...
// R3 = pantalla; R3_1 = la misma con su segunda pestaña abierta. Crea m_<código>.png
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
(async()=>{const[,,html,out,vista,alto,...cs]=process.argv;fs.mkdirSync(out,{recursive:true});
 // copia con el alto pedido, para comparar con una captura del panel del mismo tamaño
 const f=path.join(out,'maqueta.html'),t=fs.readFileSync(html,'utf8');
 const n=t.replace('w:[1280,820,',`w:[1280,${alto},`).replace('t:[390,800,',`t:[390,${alto},`);if(n===t)console.log('AVISO: no se cambió el alto');fs.writeFileSync(f,n);
 const b=await chromium.launch();
 await Promise.all([0,1,2].map(async k=>{const p=await b.newPage({viewport:{width:1900,height:+alto+500}});
  for(const c of cs.filter((_,i)=>i%3===k)){const[r,i]=c.split('_');await p.goto('file://'+path.resolve(f));await p.waitForTimeout(400);
   await p.getByText(new RegExp('^'+vista+'$')).first().click();await p.getByText(new RegExp('^'+r+'$')).first().click();await p.waitForTimeout(250);
   if(i){const ok=await p.evaluate(i=>{const x=document.querySelector('.m .pag .tabs, .m .pag .des')?.querySelectorAll('button')[i];x?.click();return !!x},+i);if(!ok)console.log('NO ESTÁ la pestaña',c);await p.waitForTimeout(250)}
   await(await p.$('.m')).screenshot({path:`${out}/m_${c}.png`})}}));await b.close()})()
