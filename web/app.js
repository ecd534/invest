(() => {
  "use strict";

  const COINS = [
    { id: "bitcoin", symbol: "BTC", name: "Bitcoin" },
    { id: "ethereum", symbol: "ETH", name: "Ethereum" },
    { id: "solana", symbol: "SOL", name: "Solana" },
    { id: "binancecoin", symbol: "BNB", name: "BNB" },
    { id: "ripple", symbol: "XRP", name: "XRP" },
    { id: "cardano", symbol: "ADA", name: "Cardano" },
    { id: "dogecoin", symbol: "DOGE", name: "Dogecoin" },
    { id: "tether", symbol: "USDT", name: "Tether" },
  ];
  const RATES = [
    { code: "USD", name: "Dólar Americano" },
    { code: "EUR", name: "Euro" },
    { code: "GBP", name: "Libra Esterlina" },
    { code: "JPY", name: "Iene Japonês" },
    { code: "CHF", name: "Franco Suíço" },
    { code: "CAD", name: "Dólar Canadense" },
    { code: "AUD", name: "Dólar Australiano" },
  ];
  const TABS = [
    { id: "crypto", key: "C", label: "CRYPTO" },
    { id: "exchange", key: "D", label: "EXCHANGE" },
    { id: "gold", key: "O", label: "GOLD" },
  ];
  const DAY = 86400000;
  const HELP_LINES = [
    "C   Crypto tab",
    "D   Exchange tab",
    "O   Gold tab",
    "R   Refresh prices",
    "1–8 Select an item",
    "?   Show or hide shortcuts",
    "Q   Quit",
  ];

  const $ = (selector) => document.querySelector(selector);
  const pad = (n) => String(n).padStart(2, "0");
  const esc = (value) =>
    String(value).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

  const formatters = new Map();
  function fmt(value, decimals) {
    if (!formatters.has(decimals)) {
      formatters.set(decimals, new Intl.NumberFormat(LOCALE, {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals,
      }));
    }
    return formatters.get(decimals).format(value);
  }
  const signed = (value) => `${value >= 0 ? "+" : ""}${fmt(value, 2)}%`;
  const tone = (value) => (value >= 0 ? "up" : "down");
  const clock = (date) => date.toLocaleTimeString(LOCALE, { hour: "2-digit", minute: "2-digit", second: "2-digit", hour12: false });
  const number = (value) => {
    const parsed = typeof value === "string" ? parseFloat(value) : value;
    return Number.isFinite(parsed) ? parsed : 0;
  };

  function placeholderCoins() {
    return COINS.map(() => ({
      symbol: "--",
      name: t("Waiting for market data..."),
      price: 0,
      change: 0,
      change30d: 0,
      change180d: 0,
      change365d: 0,
    }));
  }

  const state = {
    tab: "crypto",
    coin: 0,
    rate: 0,
    coins: placeholderCoins(),
    rates: [],
    gold: null,
    trend: [],
    loading: false,
    error: "",
    updated: null,
  };
  let trendRequest = 0;

  async function getJson(url, invalidMessage) {
    let response;
    try {
      response = await fetch(url, { cache: "no-store" });
    } catch {
      throw new Error(t("Could not reach the service."));
    }
    if (!response.ok) throw new Error(t("The service returned an error (%1).", response.status));
    try {
      return await response.json();
    } catch {
      throw new Error(invalidMessage);
    }
  }

  async function loadCoins() {
    const url = new URL("https://api.coingecko.com/api/v3/coins/markets");
    url.search = new URLSearchParams({
      vs_currency: "brl",
      ids: COINS.map((coin) => coin.id).join(","),
      order: "market_cap_desc",
      per_page: String(COINS.length),
      page: "1",
      sparkline: "false",
      price_change_percentage: "24h,30d,200d,1y",
    });
    const invalid = t("The price service returned invalid data.");
    const data = await getJson(url, invalid);
    if (!Array.isArray(data) || data.length === 0) throw new Error(invalid);

    const coins = placeholderCoins();
    for (const item of data) {
      const index = COINS.findIndex((coin) => coin.id === item.id);
      if (index < 0) continue;
      coins[index] = {
        id: item.id,
        symbol: COINS[index].symbol,
        name: COINS[index].name,
        price: number(item.current_price),
        change: number(item.price_change_percentage_24h_in_currency),
        change30d: number(item.price_change_percentage_30d_in_currency),
        // CoinGecko's long market interval is 200 days, the closest supported to six months.
        change180d: number(item.price_change_percentage_200d_in_currency),
        change365d: number(item.price_change_percentage_1y_in_currency),
      };
    }
    state.coins = coins;
  }

  function quoteValue(symbol, name, quote) {
    return {
      symbol,
      name,
      bid: number(quote.bid),
      ask: number(quote.ask),
      high: number(quote.high),
      low: number(quote.low),
      change: number(quote.pctChange),
      time: String(quote.create_date ?? ""),
    };
  }

  async function loadRates() {
    const invalid = t("The exchange service returned invalid data.");
    const url = `https://economia.awesomeapi.com.br/json/last/${RATES.map((rate) => `${rate.code}-BRL`).join(",")}`;
    const quotes = await getJson(url, invalid);
    if (!quotes || typeof quotes !== "object") throw new Error(invalid);

    const rates = [];
    for (const rate of RATES) {
      const quote = quotes[`${rate.code}BRL`];
      if (quote) rates.push(quoteValue(rate.code, rate.name, quote));
    }
    if (rates.length === 0) throw new Error(t("No exchange rates were returned."));
    state.rates = rates;
  }

  async function loadGold() {
    const invalid = t("The gold service returned invalid data.");
    const data = await getJson("https://economia.awesomeapi.com.br/json/last/XAU-BRL", invalid);
    const quote = data && data.XAUBRL;
    if (!quote || typeof quote !== "object") throw new Error(invalid);
    state.gold = quoteValue("XAU", t("Gold"), quote);
  }

  function setError(reason) {
    if (!state.error) state.error = reason instanceof Error ? reason.message : String(reason);
  }

  function trendPoints(prices, now) {
    const valid = prices.filter((point) => Array.isArray(point) && point.length >= 2);
    if (valid.length === 0) return [];
    const points = [];
    for (let month = 12; month >= 0; month -= 1) {
      const target = now - 30 * month * DAY;
      let closest = valid[0];
      let distance = Infinity;
      for (const point of valid) {
        const gap = Math.abs(Number(point[0]) - target);
        if (gap < distance) {
          closest = point;
          distance = gap;
        }
      }
      const date = new Date(Number(closest[0]));
      points.push({
        label: `${pad(date.getMonth() + 1)}/${pad(date.getFullYear() % 100)}`,
        date: date.toISOString(),
        price: Number(closest[1]),
      });
    }
    return points;
  }

  async function loadTrend(id) {
    const request = ++trendRequest;
    state.trend = [];
    render();
    const invalid = t("The trend service returned invalid data.");
    try {
      const url = `https://api.coingecko.com/api/v3/coins/${encodeURIComponent(id)}/market_chart?vs_currency=brl&days=365&interval=daily`;
      const data = await getJson(url, invalid);
      if (request !== trendRequest) return;
      const points = trendPoints(Array.isArray(data?.prices) ? data.prices : [], Date.now());
      if (points.length === 0) throw new Error(invalid);
      state.trend = points;
    } catch (reason) {
      if (request !== trendRequest) return;
      setError(reason);
    }
    render();
  }

  async function refresh() {
    if (state.loading) return;
    state.loading = true;
    state.error = "";
    state.coins = placeholderCoins();
    render();

    const results = await Promise.allSettled([loadCoins(), loadRates(), loadGold()]);
    for (const result of results) {
      if (result.status === "rejected") setError(result.reason);
    }
    state.loading = false;
    state.updated = new Date();
    render();

    const coin = state.coins[state.coin];
    if (coin && coin.id) loadTrend(coin.id);
  }

  function selectCoin(index) {
    if (index === state.coin) return;
    state.coin = index;
    const coin = state.coins[index];
    if (coin && coin.id) loadTrend(coin.id);
    else render();
  }

  function updatedText() {
    return state.updated ? t("Updated %1", clock(state.updated)) : t("Not updated yet");
  }

  function renderHeader() {
    $("#subtitle").textContent = t("MARKET MONITOR");
    $("#tabs").innerHTML = TABS.map((tab) => `
      <button class="tab" type="button" data-tab="${tab.id}" aria-pressed="${state.tab === tab.id}">${esc(t(tab.label))}</button>`).join("");
    const status = $("#status");
    status.textContent = state.loading ? t("UPDATING...") : t("BRL");
    status.classList.toggle("busy", state.loading);
    const refreshButton = $("#refresh");
    refreshButton.textContent = state.loading ? t("...") : t("REFRESH");
    refreshButton.disabled = state.loading;
    $("#hint").textContent = t("C crypto   D exchange   O gold   R refresh   1–8 select   ? shortcuts   Q quit");
  }

  function header(changes) {
    return `
      <div class="row head" style="--changes:${changes.length}">
        <span>#</span>
        <span>${esc(t("ASSET"))}</span>
        <span class="num">${esc(t("VALUE (BRL)"))}</span>
        ${changes.map((label) => `<span class="num">${esc(label)}</span>`).join("")}
      </div>`;
  }

  function row({ index, asset, name, value, changes, selected, attribute }) {
    return `
      <button class="row${selected ? " selected" : ""}" type="button" ${attribute}="${index}" aria-pressed="${selected}" style="--changes:${changes.length}">
        <span class="muted">${pad(index + 1)}</span>
        <span class="asset">
          <span class="asset-symbol">${esc(asset)}</span>
          <span class="muted small">${esc(name)}</span>
        </span>
        <span class="num">${esc(value)}</span>
        ${changes.map((change) => `<span class="num ${tone(change)}">${signed(change)}</span>`).join("")}
      </button>`;
  }

  function listPanel(title, changes, rows, emptyText) {
    return `
      <section class="panel list">
        <h2 class="accent-text">${esc(title)}</h2>
        <div class="table">
          ${header(changes)}
          <div class="rule"></div>
          ${rows}
          ${emptyText ? `<p class="empty">${esc(emptyText)}</p>` : ""}
        </div>
      </section>`;
  }

  function detail(options) {
    return `
      <aside class="panel detail">
        <h2 class="eyebrow">${esc(options.title)}</h2>
        <div class="symbol">${esc(options.symbol)}</div>
        <p>${esc(options.name)}</p>
        <div class="rule"></div>
        <div class="eyebrow">${esc(options.label)}</div>
        <div class="value ${options.valueTone || ""}">${esc(options.value)}</div>
        ${options.chart || ""}
        ${options.extraLabel ? `
        <div class="eyebrow">${esc(options.extraLabel)}</div>
        <div class="value small">${esc(options.extraValue)}</div>` : ""}
        <div class="spacer"></div>
        <p class="foot">${esc(options.error || options.source)}</p>
        <p class="foot">${esc(updatedText())}</p>
      </aside>`;
  }

  function trendChart() {
    const last = state.trend.length - 1;
    const labels = state.trend
      .filter((point, index) => index % 3 === 0 || index === last)
      .map((point) => `<span>${esc(point.label)}</span>`)
      .join("");
    return `
      <div class="eyebrow">${esc(t("LAST 12 MONTHS"))}</div>
      <canvas id="trend" class="trend"></canvas>
      ${labels ? `<div class="axis">${labels}</div>` : ""}`;
  }

  function cryptoView() {
    const coin = state.coins[state.coin];
    const list = listPanel(
      t("CRYPTOCURRENCIES"),
      [t("24H"), t("1M"), t("6M"), t("1Y")],
      state.coins.map((item, index) => row({
        index,
        asset: item.symbol,
        name: item.name,
        value: fmt(item.price, 2),
        changes: [item.change, item.change30d, item.change180d, item.change365d],
        selected: index === state.coin,
        attribute: "data-coin",
      })).join(""),
    );
    const card = detail({
      title: t("SELECTED CRYPTO"),
      symbol: coin.symbol,
      name: coin.name,
      label: t("CURRENT PRICE"),
      value: `R$ ${fmt(coin.price, 2)}`,
      chart: trendChart(),
      source: t("Data from CoinGecko"),
      error: state.error,
    });
    return `<section class="layout">${list}${card}</section>`;
  }

  function exchangeView() {
    const rate = state.rates[state.rate];
    const list = listPanel(
      t("MAIN CURRENCIES"),
      [t("24H")],
      state.rates.map((item, index) => row({
        index,
        asset: item.symbol,
        name: item.name,
        value: `R$ ${fmt(item.bid, 4)}`,
        changes: [item.change],
        selected: index === state.rate,
        attribute: "data-rate",
      })).join(""),
      state.rates.length === 0 && !state.loading ? state.error || t("Waiting for market data...") : "",
    );
    const card = detail({
      title: t("SELECTED CURRENCY"),
      symbol: rate ? `${rate.symbol}/BRL` : "--",
      name: rate ? rate.name : t("No data"),
      label: t("BUYING RATE"),
      value: rate ? `R$ ${fmt(rate.bid, 4)}` : "--",
      extraLabel: t("SELLING RATE"),
      extraValue: rate ? `R$ ${fmt(rate.ask, 4)}` : "--",
      source: t("Data from AwesomeAPI"),
    });
    return `<section class="layout">${list}${card}</section>`;
  }

  function goldView() {
    const gold = state.gold;
    const hero = `
      <article class="panel gold-hero">
        <h2 class="eyebrow">${esc(t("GOLD TODAY"))}</h2>
        <div class="gold-title">${esc(t("XAU / BRL"))}</div>
        <p>${esc(t("Gold per troy ounce"))}</p>
        <div class="rule"></div>
        <div class="eyebrow">${esc(t("BUYING RATE"))}</div>
        <div class="gold-big">${gold ? `R$ ${fmt(gold.bid, 2)}` : "--"}</div>
        <div class="eyebrow">${esc(t("SELLING RATE"))}</div>
        <div class="gold-medium">${gold ? `R$ ${fmt(gold.ask, 2)}` : "--"}</div>
        <div class="spacer"></div>
        <p class="foot">${esc(gold ? t("Quote updated %1", gold.time) : t("Waiting for gold quote..."))}</p>
      </article>`;
    const card = detail({
      title: t("GOLD PERFORMANCE"),
      symbol: "XAU",
      name: t("Gold"),
      label: t("24H CHANGE"),
      value: gold ? signed(gold.change) : "--",
      valueTone: gold ? tone(gold.change) : "",
      extraLabel: t("DAY RANGE"),
      extraValue: gold ? `R$ ${fmt(gold.low, 2)} — R$ ${fmt(gold.high, 2)}` : "--",
      source: t("Data from AwesomeAPI"),
    });
    return `<section class="layout">${hero}${card}</section>`;
  }

  function renderView() {
    const views = { crypto: cryptoView, exchange: exchangeView, gold: goldView };
    $("#view").innerHTML = views[state.tab]();
  }

  // Draws the 12-month line on a canvas sized to its box, sharp on HiDPI screens.
  function drawTrend() {
    const canvas = document.getElementById("trend");
    if (!canvas) return;
    const ratio = window.devicePixelRatio || 1;
    const { width, height } = canvas.getBoundingClientRect();
    canvas.width = Math.round(width * ratio);
    canvas.height = Math.round(height * ratio);
    const context = canvas.getContext("2d");
    context.setTransform(ratio, 0, 0, ratio, 0, 0);
    context.clearRect(0, 0, width, height);

    const points = state.trend;
    if (points.length < 2) return;
    const prices = points.map((point) => point.price);
    const min = Math.min(...prices);
    const range = Math.max(...prices) - min || 1;

    context.strokeStyle = "#3a3a40";
    context.lineWidth = 1;
    for (let grid = 1; grid < 4; grid += 1) {
      const y = (grid * height) / 4;
      context.beginPath();
      context.moveTo(0, y);
      context.lineTo(width, y);
      context.stroke();
    }

    context.strokeStyle = "#FFD60A";
    context.lineWidth = 2;
    context.beginPath();
    points.forEach((point, index) => {
      const x = (index * width) / (points.length - 1);
      const y = height - ((point.price - min) / range) * (height - 8) - 4;
      if (index === 0) context.moveTo(x, y);
      else context.lineTo(x, y);
    });
    context.stroke();
  }

  function render() {
    renderHeader();
    renderView();
    drawTrend();
  }

  function renderHelp() {
    $("#help").innerHTML = `
      <div class="help">
        <h2 class="accent-text">${esc(t("SHORTCUTS"))}</h2>
        ${HELP_LINES.map((line) => `<p class="help-line">${esc(t(line))}</p>`).join("")}
      </div>`;
  }

  function toggleHelp() {
    const help = $("#help");
    if (help.open) help.close();
    else help.showModal();
  }

  document.addEventListener("click", (event) => {
    const tabButton = event.target.closest("[data-tab]");
    if (tabButton) {
      state.tab = tabButton.dataset.tab;
      render();
      return;
    }
    if (event.target.closest("#refresh")) {
      refresh();
      return;
    }
    const coinRow = event.target.closest("[data-coin]");
    if (coinRow) {
      selectCoin(Number(coinRow.dataset.coin));
      return;
    }
    const rateRow = event.target.closest("[data-rate]");
    if (rateRow) {
      state.rate = Number(rateRow.dataset.rate);
      render();
    }
  });

  $("#help").addEventListener("click", (event) => {
    if (event.target === event.currentTarget) event.currentTarget.close();
  });

  document.addEventListener("keydown", (event) => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.key === "?") {
      event.preventDefault();
      toggleHelp();
      return;
    }
    if ($("#help").open) return;

    const key = event.key.toUpperCase();
    const tab = TABS.find((entry) => entry.key === key);
    if (tab) {
      state.tab = tab.id;
      render();
    } else if (key === "R") {
      refresh();
    } else if (key === "Q") {
      window.close();
    } else if (/^[1-8]$/.test(key)) {
      const index = Number(key) - 1;
      if (state.tab === "crypto" && index < state.coins.length) {
        selectCoin(index);
      } else if (state.tab === "exchange" && index < state.rates.length) {
        state.rate = index;
        render();
      }
    }
  });

  window.addEventListener("resize", drawTrend);

  document.documentElement.lang = LANG;
  document.title = t("Invest");
  renderHelp();
  render();
  refresh();
})();
