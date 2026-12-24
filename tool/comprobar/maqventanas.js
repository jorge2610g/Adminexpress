// Ventanas de la maqueta. uso: node maqventanas.js <index.html> <salida> <Computadora|Teléfono> <alto> 'nombre=R5;dg:con:1;#Documentos' ...
// Cada paso separado por ; : código de pantalla, acción de la maqueta (dg:…) o #texto de un botón de la ventana. Crea v_<nombre>.png
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
(async()=>{const[,,html,out,vista,alto,...cs]=process.argv;fs.mkdirSync(out,{recursive:true});
 const f=path.join(out,'maqueta.html');fs.writeFileSync(f,fs.readFileSync(html,'utf8').replace('let tm;const haz=','let tm;const haz=window.haz=').replace('w:[1280,820,',`w:[1280,${alto},`).replace('t:[390,800,',`t:[390,${alto},`));
 const b=await chromium.launch();
 await Promise.all([0,1,2].map(async k=>{const p=await b.newPage({viewport:{width:1900,height:+alto+500}});
  for(const c of cs.filter((_,i)=>i%3===k)){const[n,ps]=[c.slice(0,c.indexOf('=')),c.slice(c.indexOf('=')+1).split(';')];await p.goto('file://'+path.resolve(f));await p.waitForTimeout(400);await p.getByText(new RegExp('^'+vista+'$')).first().click();
   for(const s of ps){if(/^R\d+$/.test(s))await p.getByText(new RegExp('^'+s+'$')).first().click();
    else if(s[0]==='#'){const ok=await p.evaluate(t=>{const x=[...document.querySelectorAll('.m button')].filter(e=>e.textContent.includes(t)||(e.getAttribute('aria-label')||'').includes(t)).pop();x?.click();return !!x},s.slice(1));if(!ok)console.log('NO ESTÁ',n,s)}
    else await p.evaluate(a=>haz(a),s).catch(e=>console.log(n,s,e.message.slice(0,200)));await p.waitForTimeout(250)}
   await(await p.$('.m')).screenshot({path:`${out}/v_${n}.png`})}}));await b.close()})()
