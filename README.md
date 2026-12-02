# Zkouška linky E0 – sekvence snímků

Zkušební stránka pro osobní web Tomáše Lonského. Zástupná scéna (korková podložka na stole) postavená kódem
v Blenderu a vykreslená jako sekvence snímků, které se přehrávají při posunu stránky.

Cíl: změřit, jak rychle se zobrazí první snímek, kolik sada váží, jestli je přehrávání plynulé a jestli běží
v telefonu a v prohlížeči uvnitř aplikace LinkedIn. Nejde o výtvarnou podobu.

- `index.html`, `sekvence.js` – stránka: plátno, okno rozbalených snímků, režim připnutí a režim časem, panel měření.
- `frames/tel`, `frames/pc` – sady snímků (telefon 720 × 1280, počítač 1600 × 900), WebP.
- `blender/scena.py` – scéna a dráha kamery (Blender 5.3, Cycles). `blender/prevod.py` – převod na WebP a manifest.

Parametry adresy: `?rezim=pripnuti|cas`, `?sada=tel|pc`, `?pohyb=1` (přehrát i při omezeném pohybu v systému).
