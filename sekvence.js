// Zkouška linky E0: sekvence snímků na plátně, okno rozbalených snímků, dva režimy přehrání, měření.
(function () {
  'use strict';

  const parametry = new URLSearchParams(location.search);
  const ua = navigator.userAgent;
  const dotyk = matchMedia('(pointer: coarse)').matches;
  const naVysku = innerHeight > innerWidth;
  let sada = parametry.get('sada') || ((dotyk && naVysku) || innerWidth < 820 ? 'tel' : 'pc');
  const rezim = parametry.get('rezim') || (sada === 'tel' ? 'cas' : 'pripnuti');
  const omezenyPohyb = matchMedia('(prefers-reduced-motion: reduce)').matches && parametry.get('pohyb') !== '1';
  const OKNO = sada === 'tel' ? 17 : 22;
  const vyhlazeni = parametry.get('vyhlazeni') !== '0';
  let zobrazeno = 0, posledniKrok = 0;
  const SOUBEZNE = 6;

  const mereni = {
    sada, rezim, okno: OKNO, omezenyPohyb, vyhlazeni,
    prohlizec: zjistitProhlizec(),
    pametZarizeniGB: navigator.deviceMemory || null,
    dpr: devicePixelRatio, okno_px: innerWidth + '×' + innerHeight,
    navigace: (performance.getEntriesByType('navigation')[0] || {}).type || '?',
    nacteniStranky: sessionStorage ? Number(sessionStorage.getItem('e0-nacteni') || 0) + 1 : null,
    prvniSnimekMs: null, vseStazenoMs: null, stazenoB: 0, stazeno: 0, celkem: 0,
    rozbaleno: 0, rozbalenoMaxMB: 0, chybiSnimek: 0, kreslenoSnimku: 0,
    nejhorsiSnimekMs: 0, prumerSnimekMs: 0, chyby: []
  };
  try { sessionStorage.setItem('e0-nacteni', String(mereni.nacteniStranky)); } catch (e) { /* soukromý režim */ }

  function zjistitProhlizec() {
    if (/LinkedInApp/i.test(ua)) return 'LinkedIn (v aplikaci)';
    if (/Instagram/i.test(ua)) return 'Instagram (v aplikaci)';
    if (/FBAN|FBAV/i.test(ua)) return 'Facebook (v aplikaci)';
    if (/; wv\)/.test(ua)) return 'Android WebView (v aplikaci)';
    if (/CriOS|Chrome/i.test(ua)) return 'Chrome';
    if (/Safari/i.test(ua)) return 'Safari';
    if (/Firefox/i.test(ua)) return 'Firefox';
    return 'jiný';
  }

  // Přepínač režimů a sad
  const prepinac = document.getElementById('prepinac');
  [['pripnuti', 'Režim připnutí'], ['cas', 'Režim časem']].forEach(([r, text]) => {
    const a = document.createElement('a');
    const p = new URLSearchParams(location.search); p.set('rezim', r);
    a.href = '?' + p.toString(); a.textContent = text;
    if (r === rezim) a.className = 'aktivni';
    prepinac.appendChild(a);
  });
  {
    const a = document.createElement('a');
    const p = new URLSearchParams(location.search); p.set('vyhlazeni', vyhlazeni ? '0' : '1');
    a.href = '?' + p.toString(); a.textContent = vyhlazeni ? 'Vyhlazení: zapnuto' : 'Vyhlazení: vypnuto';
    if (vyhlazeni) a.className = 'aktivni';
    prepinac.appendChild(a);
  }
  [['tel', 'Sada telefon'], ['pc', 'Sada počítač']].forEach(([s, text]) => {
    const a = document.createElement('a');
    const p = new URLSearchParams(location.search); p.set('sada', s);
    a.href = '?' + p.toString(); a.textContent = text;
    if (s === sada) a.className = 'aktivni';
    prepinac.appendChild(a);
  });

  const zaber = document.getElementById('zaber');
  const platno = document.getElementById('platno');
  const ctx = platno.getContext('2d', { alpha: false });
  const znovu = document.getElementById('znovu');
  const start = performance.now();

  let manifest = null;
  let bloby = [];        // zabalené snímky (Blob)
  const rozbalene = new Map(); // index → ImageBitmap
  const rozbaluje = new Set();
  let aktualni = 0;
  let nakresleny = -1;
  let rozmerSnimku = { w: 0, h: 0 };

  if (rezim === 'pripnuti' && !omezenyPohyb) {
    zaber.style.height = (sada === 'tel' ? 220 : 250) + 'vh';
  } else {
    zaber.style.height = '100vh';
    zaber.querySelector('.lepidlo').style.position = 'relative';
  }

  function velikostPlatna() {
    const r = platno.getBoundingClientRect();
    const k = Math.min(devicePixelRatio || 1, 2);
    const w = Math.round(r.width * k), h = Math.round(r.height * k);
    if (platno.width !== w || platno.height !== h) { platno.width = w; platno.height = h; nakresleny = -1; }
  }

  function kreslit(bmp) {
    const cw = platno.width, ch = platno.height;
    const m = Math.max(cw / bmp.width, ch / bmp.height);
    const w = bmp.width * m, h = bmp.height * m;
    ctx.drawImage(bmp, (cw - w) / 2, (ch - h) / 2, w, h);
  }

  function nejblizsiRozbaleny(i) {
    if (rozbalene.has(i)) return i;
    for (let d = 1; d < manifest.pocet; d++) {
      if (rozbalene.has(i - d)) return i - d;
      if (rozbalene.has(i + d)) return i + d;
    }
    return -1;
  }

  async function rozbalit(i) {
    if (rozbalene.has(i) || rozbaluje.has(i) || !bloby[i]) return;
    rozbaluje.add(i);
    try {
      const bmp = await createImageBitmap(bloby[i]);
      rozbalene.set(i, bmp);
      if (!rozmerSnimku.w) rozmerSnimku = { w: bmp.width, h: bmp.height };
    } catch (e) {
      mereni.chyby.push('rozbalení ' + i + ': ' + e.message);
    } finally {
      rozbaluje.delete(i);
    }
    uklidit();
  }

  function uklidit() {
    const pul = Math.floor(OKNO / 2);
    for (const [i, bmp] of rozbalene) {
      if (Math.abs(i - aktualni) > pul) { bmp.close && bmp.close(); rozbalene.delete(i); }
    }
    mereni.rozbaleno = rozbalene.size;
    const mb = rozbalene.size * rozmerSnimku.w * rozmerSnimku.h * 4 / 1048576;
    mereni.rozbalenoMaxMB = Math.max(mereni.rozbalenoMaxMB, Math.round(mb));
  }

  function pripravitOkno() {
    const pul = Math.floor(OKNO / 2);
    const poradi = [aktualni];
    for (let d = 1; d <= pul; d++) { poradi.push(aktualni + d, aktualni - d); }
    let bezi = 0;
    for (const i of poradi) {
      if (i < 0 || i >= manifest.pocet) continue;
      if (!rozbalene.has(i) && bloby[i] && bezi < 4) { bezi++; rozbalit(i); }
    }
  }

  // Měření plynulosti: čas mezi snímky prohlížeče, když se něco děje
  let posledniRaf = 0, soucet = 0, pocet = 0, aktivniDo = 0;
  function smycka(t) {
    if (posledniRaf && t < aktivniDo) {
      const dt = t - posledniRaf;
      soucet += dt; pocet++;
      if (pocet > 5) mereni.nejhorsiSnimekMs = Math.max(mereni.nejhorsiSnimekMs, Math.round(dt));
      mereni.prumerSnimekMs = Math.round(soucet / pocet * 10) / 10;
    }
    posledniRaf = t;
    if (manifest) {
      velikostPlatna();
      if (rezim === 'pripnuti' && !omezenyPohyb) {
        const r = zaber.getBoundingClientRect();
        const draha = zaber.offsetHeight - innerHeight;
        const p = Math.min(1, Math.max(0, -r.top / draha));
        const cil = p * (manifest.pocet - 1);
        if (vyhlazeni) {
          // Zobrazená pozice dobíhá k cíli (setrvačnost) – nezávisle na obnovovací frekvenci displeje
          const dt = posledniKrok ? Math.min(100, t - posledniKrok) : 16;
          zobrazeno += (cil - zobrazeno) * (1 - Math.exp(-dt / 90));
          if (Math.abs(cil - zobrazeno) > 0.01) aktivniDo = Math.max(aktivniDo, t + 50);
          else zobrazeno = cil;
        } else {
          zobrazeno = cil;
        }
        aktualni = Math.round(zobrazeno);
      } else {
        zobrazeno = aktualni;
      }
      posledniKrok = t;
      pripravitOkno();
      const k = nejblizsiRozbaleny(aktualni);
      if (k !== aktualni && k >= 0 && t < aktivniDo) mereni.chybiSnimek++;
      // Prolínání: dva sousední snímky přes sebe podle zlomku pozice
      const a = Math.floor(zobrazeno), b = Math.min(manifest.pocet - 1, a + 1), zlomek = zobrazeno - a;
      const prolnout = vyhlazeni && zlomek > 0.02 && zlomek < 0.98 && rozbalene.has(a) && rozbalene.has(b);
      const stav = prolnout ? a + zlomek : k;
      if (k >= 0 && stav !== nakresleny) {
        if (prolnout) {
          kreslit(rozbalene.get(a)); ctx.globalAlpha = zlomek; kreslit(rozbalene.get(b)); ctx.globalAlpha = 1;
        } else {
          kreslit(rozbalene.get(k));
        }
        nakresleny = stav; mereni.kreslenoSnimku++;
        if (mereni.prvniSnimekMs === null) mereni.prvniSnimekMs = Math.round(performance.now() - start);
      }
    }
    requestAnimationFrame(smycka);
  }
  addEventListener('scroll', () => { aktivniDo = performance.now() + 300; }, { passive: true });
  addEventListener('resize', () => { nakresleny = -1; });

  async function stahnout(i) {
    const url = 'frames/' + sada + '/' + manifest.soubory[i];
    const odpoved = await fetch(url);
    if (!odpoved.ok) throw new Error('HTTP ' + odpoved.status + ' ' + url);
    const blob = await odpoved.blob();
    bloby[i] = blob;
    mereni.stazenoB += blob.size; mereni.stazeno++;
  }

  // Pořadí stahování: první snímek, pak hrubě po celé dráze, pak zjemnit
  function poradiStahovani(n) {
    const videno = new Set([0]); const out = [0];
    for (const krok of [16, 8, 4, 2, 1]) {
      for (let i = 0; i < n; i += krok) if (!videno.has(i)) { videno.add(i); out.push(i); }
    }
    if (!videno.has(n - 1)) out.push(n - 1);
    return out;
  }

  async function nacist() {
    try {
      let odp = await fetch('frames/' + sada + '/manifest.json');
      if (!odp.ok && sada === 'pc') {
        // Sada pro počítač ještě není nahraná – dočasně použít telefonní
        sada = 'tel'; mereni.sada = 'tel (náhradní)';
        odp = await fetch('frames/tel/manifest.json');
      }
      manifest = await odp.json();
      mereni.celkem = manifest.pocet;
      bloby = new Array(manifest.pocet);
      if (omezenyPohyb) {
        // Klidná verze: jen jeden snímek (poslední), nic se nepřehrává
        const i = manifest.pocet - 1; await stahnout(i); aktualni = i; await rozbalit(i);
        mereni.vseStazenoMs = Math.round(performance.now() - start);
        return;
      }
      await stahnout(0); await rozbalit(0);
      const fronta = poradiStahovani(manifest.pocet).slice(1);
      await Promise.all(Array.from({ length: SOUBEZNE }, async () => {
        while (fronta.length) { const i = fronta.shift(); try { await stahnout(i); } catch (e) { mereni.chyby.push(e.message); } }
      }));
      mereni.vseStazenoMs = Math.round(performance.now() - start);
      if (rezim === 'cas') prehratCasem();
    } catch (e) {
      mereni.chyby.push('načtení: ' + e.message);
    }
  }

  function prehratCasem() {
    znovu.style.display = 'none';
    const fps = 30, zacatek = performance.now();
    aktualni = 0;
    function krok(t) {
      aktivniDo = t + 100;
      const i = Math.floor((t - zacatek) / 1000 * fps);
      if (i >= manifest.pocet) { aktualni = manifest.pocet - 1; znovu.style.display = 'block'; return; }
      aktualni = i;
      requestAnimationFrame(krok);
    }
    requestAnimationFrame(krok);
  }
  znovu.addEventListener('click', prehratCasem);

  // Panel s měřením
  const obsah = document.getElementById('mereniObsah');
  const panel = document.getElementById('mereni');
  document.getElementById('sbalit').addEventListener('click', (e) => {
    panel.classList.toggle('zavreno');
    e.target.textContent = panel.classList.contains('zavreno') ? 'Rozbalit' : 'Sbalit';
  });
  document.getElementById('kopie').addEventListener('click', async (e) => {
    const text = 'E0 ' + JSON.stringify(Object.assign({ ua }, mereni));
    try { await navigator.clipboard.writeText(text); e.target.textContent = 'Zkopírováno'; }
    catch (err) { prompt('Zkopíruj ručně:', text); }
  });
  function trida(dobre) { return dobre ? 'dobre' : 'spatne'; }
  setInterval(() => {
    const mb = (mereni.stazenoB / 1048576).toFixed(2);
    obsah.innerHTML =
      'sada ' + sada + ' · režim ' + (omezenyPohyb ? 'klidná verze' : rezim + (vyhlazeni && rezim === 'pripnuti' ? ' + vyhlazení' : '')) + ' · ' + mereni.prohlizec + '<br>' +
      'první snímek: <span class="' + trida(mereni.prvniSnimekMs !== null && mereni.prvniSnimekMs < 2000) + '">' + (mereni.prvniSnimekMs ?? '…') + ' ms</span>' +
      ' · vše: ' + (mereni.vseStazenoMs ?? '…') + ' ms<br>' +
      'staženo: ' + mereni.stazeno + '/' + mereni.celkem + ' · ' + mb + ' MB<br>' +
      'rozbaleno: ' + mereni.rozbaleno + ' (max ' + mereni.rozbalenoMaxMB + ' MB)<br>' +
      'snímek prohlížeče: průměr ' + mereni.prumerSnimekMs + ' ms · nejhorší <span class="' + trida(mereni.nejhorsiSnimekMs < 50) + '">' + mereni.nejhorsiSnimekMs + ' ms</span><br>' +
      'chybějící snímek při pohybu: ' + mereni.chybiSnimek + ' · načtení stránky: ' + mereni.nacteniStranky +
      (mereni.chyby.length ? '<br><span class="spatne">chyby: ' + mereni.chyby.length + '</span>' : '');
  }, 500);

  requestAnimationFrame(smycka);
  nacist();
})();
