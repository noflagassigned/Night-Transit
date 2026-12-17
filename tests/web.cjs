// Optional local smoke test after export. Serve build-v58/web on loopback first.
const {chromium} = require('playwright');
(async () => {
  const browser = await chromium.launch({executablePath:process.env.CHROMIUM,
    args:['--use-gl=angle','--use-angle=gl','--ignore-gpu-blocklist','--enable-gpu']});
  try {
    const page = await browser.newPage({viewport:{width:640,height:360}});
    const problems=[], packs=new Set();
    let mounted=0;
    page.on('response',r=>{
      if(r.ok() && /index\.(music|art)-[\w]+\.pck$/.test(r.url())) packs.add(r.url());
    });
    page.on('console',m=>{
      const s=m.text();
      const match=s.match(/Night Transit mounted (\d+) resource packs/);
      if(match) mounted=Number(match[1]);
      if(m.type()==='error'||s.includes('SCRIPT ERROR')) problems.push(s);
      if(s.length<200)console.log(s);
    });
    page.on('pageerror',e=>problems.push(e.message));
    await page.goto('http://127.0.0.1:4173/');
    await page.waitForSelector('#canvas:visible');
    await page.waitForFunction(()=>!document.querySelector('#status') ||
        getComputedStyle(document.querySelector('#status')).visibility==='hidden',{},{timeout:90000});
    console.log("Loaded"); await page.keyboard.press('h');
    await page.waitForTimeout(9000);
    console.log("Capturing"); await page.screenshot({path:process.env.CAPTURE||'/tmp/web.png',timeout:70000});
    await page.keyboard.press('e');
    await page.waitForTimeout(7000);
    await page.screenshot({path:(process.env.CAPTURE||'/tmp/web.png').replace('.png','-walk.png'),timeout:70000});
    console.log("Standing view captured");
    for (const [key,view] of [['j','panorama'],['m','catalogue'],['Escape','lounge'],['Space','seat']]) {
      await page.keyboard.press(key);
      await page.waitForTimeout(6500);
      await page.screenshot({path:(process.env.CAPTURE||'/tmp/web.png').replace('.png','-'+view+'.png'),timeout:70000});
      console.log('Captured',view);
    }
    if(!mounted || mounted!==packs.size) problems.push('Resource pack preload or mount failed');
    if(problems.length)throw Error(problems.join('\n').slice(0,1500));
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
