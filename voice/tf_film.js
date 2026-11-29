// 28.11 jury film: injected into TeleFeed by tfproxy.py (only for the film, the real app is untouched).
//  · English text (the jury is international)   · the gift's full info appears at once, when it is fully drawn
//  · on the film's command it scrolls down through everything (postMessage {tfScroll: ms})
;(() => {
  // 28.11 the film's self-check: TeleFeed is opened before the film starts; its live stream (new lots every second) kept it
  // busy in the background and made the film jerk — in the film it gets a silent stream (the gift window works by itself)
  // its periodic refreshes (status every 5 s, collections, profile…) also jerked the film — once the gift window is complete
  // they are all stopped (filmQuiet below); nothing else is needed for the film
  const realSI = window.setInterval.bind(window), slow = new Set()
  let filmQuiet = false
  window.setInterval = (f, ms, ...a) => { if (filmQuiet && ms >= 1000) return 0; const id = realSI(f, ms, ...a); if (ms >= 1000) slow.add(id); return id }
  window.__filmQuiet = () => { filmQuiet = true; slow.forEach((id) => clearInterval(id)); slow.clear() }
  window.EventSource = class { constructor() { this.readyState = 1 } close() {} addEventListener() {} removeEventListener() {} }
  const DICT = [
    // 29.11 the live feed page (screenshots for the jury)
    [/Мои подарки/g, 'My gifts'], [/^Мои$/, 'My gifts'], [/^Сделки$/, 'Deals'], [/^Глобальный$/, 'Global'], [/^Кошел[её]к$/, 'Wallet'], [/Подарки/g, 'Gifts'], [/(Дата|Date)[\s\u00a0]*трейдинг/gi, 'Data trading'], [/трейдинг/gi, 'trading'], [/^Дата $/, 'Data '], [/^т$/, 't'], [/^рейдинг\s*$/, 'rading '], [/Прибыльные сделки/g, 'Profitable deals'],
    [/Живой поток/g, 'Live feed'], [/Глобальный поиск/g, 'Global search'], [/^История$/g, 'History'], [/Все коллекции/g, 'All collections'],
    [/Номер, напр\. /g, 'Number, e.g. '], [/^от \$$/g, 'from $'], [/^до \$$/g, 'to $'], [/^от ×/g, 'from ×'], [/Свернуть фильтры/g, 'Hide filters'],
    [/Фильтры/g, 'Filters'], [/Маркеты: все/g, 'Markets: all'], [/Подключить кошел[её]к/g, 'Connect wallet'], [/переподключение…|подключение…|запуск…/g, 'live'],
    [/TeleFeed создан при поддержке ИИ — Claude/g, 'TeleFeed is built with AI — Claude'],
    [/Неофициальное приложение\. Не связано с Telegram\. · История продаж —/g, 'Unofficial app. Not affiliated with Telegram. · Sales history —'],
    [/^пн,/i, 'Mon,'], [/^вт,/i, 'Tue,'], [/^ср,/i, 'Wed,'], [/^чт,/i, 'Thu,'], [/^пт,/i, 'Fri,'], [/^сб,/i, 'Sat,'], [/^вс,/i, 'Sun,'], [/ нояб\.?$/i, ' Nov'], [/ дек\.?$/i, ' Dec'],
    [/Полная информация о подарке/g, 'Full gift info'],
    [/История продаж: /g, 'Sales history: '],
    [/Найти на всех маркетах/g, 'Find on all marketplaces'],
    [/Сейчас на продаже/g, 'On sale now'],
    [/Купить в /g, 'Buy on '], [/Открыть в /g, 'Open in '], [/Купить/g, 'Buy'], [/Открыть/g, 'Open'],
    [/Этот — самый дешёвый/g, 'This one is the cheapest'],
    [/Дешевле: ([\d+]+) (лотов|лота|лот)/g, (m, n) => `Cheaper: ${n} ${n === '1' ? 'lot' : 'lots'}`],
    [/Конкурентов нет — такой же больше никто не продаёт/g, 'No competitors — nobody else sells this one'],
    [/коллекция ↓ /g, 'collection ↓ '],
    [/максимум за звёзды · /g, 'top for stars · '],
    [/Недавний: продаж не было/g, 'Recent: no sales'], [/Недавний: /g, 'Recent: '],
    [/Сначала дорогие/g, 'Highest first'], [/Сначала дешёвые/g, 'Lowest first'], [/По дате/g, 'By date'], [/По модели/g, 'By model'],
    [/Показать все продажи/g, 'Show all sales'], [/Показать все/g, 'Show all'],
    [/Подарок ▾/g, 'Gift ▾'], [/Подарок/g, 'Gift'],
    [/Максимум/g, 'Highest'], [/Медиана/g, 'Median'], [/Минимум/g, 'Lowest'], [/Продаж/g, 'Sales'],
    [/Модель/g, 'Model'], [/Фон/g, 'Backdrop'], [/Узор/g, 'Symbol'], [/Маркет/g, 'Market'], [/Дата/g, 'Date'], [/Цена/g, 'Price'],
    [/Все маркеты/g, 'All markets'], [/^Все$/g, 'All'], [/^Всё$/g, 'All'],
    [/Смотрю, кто ещё продаёт такие же…/g, 'Looking for the same gifts on sale…'],
    [/Загружаю историю…/g, 'Loading the history…'], [/Ещё смотрю: /g, 'Still checking: '],
    [/начало/g, 'launch'], [/ончейн/g, 'on-chain'], [/Ончейн/g, 'On-chain'],
    [/ шт\./g, ' pcs'], [/(\d) дн\./g, '$1d'], [/(\d) ч(?![а-яё])/g, '$1h'], [/(\d) мин(?![а-яё])/g, '$1m'], [/ — от /g, ' — from '], [/ от /g, ' from '],
    [/только за GRAM/gi, 'GRAM only'], [/В избранное/g, 'Favorite'], [/В избранном/g, 'Favorite'],
    [/ВСЁ В ОДНОМ МЕСТЕ/g, 'ALL IN ONE PLACE'], [/[Бб]локчейн TON/g, 'TON blockchain'], [/ · ?$/g, ''],
  ]
  const num = (s) => s.replace(/(\d),(\d)/g, '$1.$2').replace(/(\d)[   ](\d{3})(?!\d)/g, '$1,$2').replace(/(\d)[   ](\d{3})(?!\d)/g, '$1,$2')
  const RU = /\?ru/.test((document.currentScript || {}).src || '')
  function tr(s) {
    if (RU || !s || !/[А-Яа-яЁё]|\d[,   ]\d/.test(s)) return s
    for (const [a, b] of DICT) s = s.replace(a, b)
    return num(s)
  }
  function fixNode(n) {
    if (n.nodeType === 3) { const t = tr(n.nodeValue); if (t !== n.nodeValue) n.nodeValue = t; return }
    if (n.nodeType !== 1) return
    if (n.title) n.title = tr(n.title)
    for (const e of [n, ...(n.querySelectorAll ? n.querySelectorAll('[placeholder]') : [])]) if (e.placeholder) e.placeholder = tr(e.placeholder)
    const w = document.createTreeWalker(n, NodeFilter.SHOW_TEXT)
    for (let x = w.nextNode(); x; x = w.nextNode()) { const t = tr(x.nodeValue); if (t !== x.nodeValue) x.nodeValue = t }
  }
  new MutationObserver((ms) => {
    for (const m of ms) {
      if (m.type === 'characterData') fixNode(m.target)
      else m.addedNodes.forEach(fixNode)
    }
  }).observe(document, { subtree: true, childList: true, characterData: true })
  document.addEventListener('DOMContentLoaded', () => fixNode(document.body))

  // the gift window stays invisible until everything in it is drawn — then it appears at once
  const st = document.createElement('style')
  // the film: no feed behind, ever (28.11: it flashed for a frame while the window faded in); after the splash the film page
  // holds the splash's last picture over the phone until the gift window is ready
  const GIFT = /[?&]gift=/.test(location.search)   // 29.11: a page without a gift (screenshots of the feed) — nothing to hide
  st.textContent = (GIFT ? 'body>*:not(.dt-overlay):not(#splash):not(script):not(style){visibility:hidden!important}html:not(.film-ready) .dt-overlay{opacity:0!important}' : '') + '.dt-overlay{transition:opacity .45s ease}' +
    '*::-webkit-scrollbar{display:none}*{scrollbar-width:none}#intro,#introShow,.paywall,#notice{display:none!important}'
  document.documentElement.appendChild(st)
  // tell the film page when our splash is gone — it then keeps the same picture on screen until the window is ready
  new MutationObserver(() => { if (!document.getElementById('splash') && !window.__splashGone) { window.__splashGone = 1; parent.postMessage({ tfSplashGone: true }, '*') } })
    .observe(document.documentElement, { subtree: true, childList: true })
  const BUSY = /Looking for|Still checking|Loading|Смотрю|Ещё смотрю|Загружаю|…\s*$/
  let seenAt = 0, calm = 0
  const tick = setInterval(() => {
    const ov = document.querySelector('.dt-overlay')
    if (!ov) return
    if (!seenAt) seenAt = Date.now()
    const txt = ov.innerText || ''
    const rows = ov.querySelectorAll('.dt-table-wrap tr, .dt-table tr').length
    const sim = ov.querySelectorAll('.dt-sim-item, .dt-sim-row').length
    const ok = !BUSY.test(txt) && rows > 2 && sim > 0
    calm = ok ? calm + 1 : 0
    if (calm >= 4 || Date.now() - seenAt > 15000) {
      clearInterval(tick)
      document.documentElement.classList.add('film-ready')
      setTimeout(() => window.__filmQuiet(), 1500)   // after the last pictures have come in
      parent.postMessage({ tfReady: true }, '*')
    }
  }, 200)

  // scroll down through everything: the window's own scroller (the biggest one inside the overlay)
  addEventListener('message', (e) => {
    const ms = e.data && e.data.tfScroll
    if (e.data && e.data.tfTop) { const ov = document.querySelector('.dt-overlay'); if (ov) [ov, ...ov.querySelectorAll('*')].forEach((x) => { if (x.scrollTop) x.scrollTop = 0 }); return }
    if (!ms) return
    const ov = document.querySelector('.dt-overlay')
    if (!ov) return
    let best = null
    for (const x of [ov, ...ov.querySelectorAll('*')]) {
      const cs = getComputedStyle(x)
      if (/(auto|scroll)/.test(cs.overflowY) && x.scrollHeight > x.clientHeight + 20 && (!best || x.clientHeight > best.clientHeight)) best = x
    }
    if (!best) return
    const max = best.scrollHeight - best.clientHeight, t0 = performance.now()
    const ease = (u) => (u < 0.5 ? 2 * u * u : 1 - (-2 * u + 2) ** 2 / 2)
    const step = (now) => {
      const u = Math.min(1, (now - t0) / ms)
      best.scrollTop = max * ease(u)
      if (u < 1) requestAnimationFrame(step)
    }
    requestAnimationFrame(step)
  })
})()
