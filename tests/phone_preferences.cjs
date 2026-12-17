// Run the actual embedded reader script with a minimal offline DOM.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const source = fs.readFileSync(__dirname+'/../game/phone_pair.gd','utf8');
const js = source.split('<script>')[1].split('</script>')[0].replaceAll('\\\\','\\');
const token='c'.repeat(32);
const origin='http://192.168.1.1:8737';
const state={shared:true,position:2,title:'test shelf',page:'private text',page_translation:'雨',chapter:'test chapter'};
let stored='';
const preferences={
  getItem:()=>stored,
  setItem:(k,v)=>{assert.equal(k,'night-reading-appearance-v1');stored=v;}
};
function reader(storage,path=''){
  const items={}, handlers={};
  const modes=['both','zh','en'].map(view=>({dataset:{view},setAttribute(k,v){this[k]=v;}}));
  const listen=(k,f)=>{handlers[k]=f};
  let active, tick, now=100;
  const document={
    hidden:false,body:{style:{}},addEventListener:listen,querySelectorAll:()=>modes,
    getElementById:id=>items[id]??={appendChild:f=>{active=f}},
    createElement:()=>({contentWindow:{},remove(){active=null}})
  };
  const window={addEventListener:listen,scrollTo(){}};
  vm.runInNewContext(js,{window,document,localStorage:storage,location:{origin,pathname:'/pair/'+token+path},
    Date:{now:()=>now},clearTimeout(){},setTimeout(){},setInterval:f=>{tick=f}});
  const respond=(payload=state,from=origin)=>handlers.message({
    origin:from,source:active.contentWindow,
    data:{kind:'night-reading',sequence:Number(active.src.split('?n=')[1]),state:payload}
  });
  return {items,handlers,modes,document,tick,respond,advance:ms=>{now+=ms;tick()}};
}
const a=reader(preferences);
a.respond(state,'http://example.invalid');
assert.equal(a.items.original,undefined);
a.respond();
assert.equal(a.items.original.textContent,state.page);
a.modes[1].onclick();
a.items.larger.onclick();
assert.deepEqual(JSON.parse(stored),{size:20,view:'zh'});
assert.equal(a.items.english.hidden,true);
a.advance(1000);
a.advance(5000);
assert.equal(a.items.translation.textContent,'');
a.respond();
assert.equal(a.items.translation.textContent,'雨');
a.handlers.pagehide();
assert.equal(a.items.translation.textContent,'');
const b=reader(preferences);
b.respond();
assert.equal(b.items.english.hidden,true);
assert.equal(b.document.body.style.fontSize,'20px');
assert(b.items.fallback.href.endsWith('/plain/zh'));
const c=reader(preferences,'/read/en');
c.respond();
assert.equal(c.items.chinese.hidden,true);
const d=reader({getItem(){throw Error()},setItem(){throw Error()}});
d.respond();
d.items.smaller.onclick();
assert.equal(d.document.body.style.fontSize,'16px');
console.log('PASS appearance only, explicit links, storage denied, foreign frames, stale text and page hide');
