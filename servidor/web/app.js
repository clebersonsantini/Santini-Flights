(() => {
  const LS_URL = "santini_server_url";
  const LS_TOKEN = "santini_app_token";

  const state = {
    url: localStorage.getItem(LS_URL) || window.location.origin,
    token: localStorage.getItem(LS_TOKEN) || "",
    rotas: [],
    alertas: [],
    rotaAtual: null,
    editingId: null,
    datasForm: [],
  };

  const $ = (id) => document.getElementById(id);
  const money = (v) =>
    v == null
      ? "—"
      : Number(v).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

  const fmtDate = (iso) => {
    if (!iso) return "";
    const [y, m, d] = iso.slice(0, 10).split("-");
    return d && m && y ? `${d}/${m}/${y}` : iso;
  };

  const esc = (s) =>
    String(s ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");

  function showError(msg) {
    const el = $("banner-erro");
    if (!msg) {
      el.classList.add("hidden");
      el.textContent = "";
    } else {
      el.textContent = msg;
      el.classList.remove("hidden");
    }
  }

  async function api(path, method = "GET", body = null) {
    const base = state.url.replace(/\/+$/, "");
    const headers = { "Content-Type": "application/json" };
    if (state.token) headers["x-token"] = state.token;
    const resp = await fetch(`${base}${path}`, {
      method,
      headers,
      body: body ? JSON.stringify(body) : null,
    });
    if (!resp.ok) {
      let detail = `Erro HTTP ${resp.status}`;
      try {
        const j = await resp.json();
        if (typeof j.detail === "string") detail = j.detail;
        else if (Array.isArray(j.detail) && j.detail[0]?.msg) detail = j.detail[0].msg;
      } catch (_) {}
      const err = new Error(detail);
      err.status = resp.status;
      throw err;
    }
    const text = await resp.text();
    return text ? JSON.parse(text) : null;
  }

  function switchTab(tab) {
    document.querySelectorAll(".view").forEach((v) => v.classList.remove("active"));
    document.querySelectorAll(".tab").forEach((t) => t.classList.remove("active"));
    $(`view-${tab}`).classList.add("active");
    const tabBtn = document.querySelector(`.tab[data-tab="${tab}"]`);
    if (tabBtn) tabBtn.classList.add("active");
    if (tab === "rotas") loadRotas();
    if (tab === "alertas") loadAlertas();
    if (tab === "config") {
      $("cfg-url").value = state.url;
      $("cfg-token").value = state.token;
    }
  }

  async function checkHealth() {
    try {
      const h = await api("/health");
      $("status-subtitle").textContent = h.demo
        ? "Modo demonstração ativo"
        : `Conectado • fuso ${h.fuso}`;
      $("banner-demo").classList.toggle("hidden", !h.demo);
    } catch (_) {
      $("status-subtitle").textContent = "Sem conexão com o servidor";
    }
  }

  async function loadRotas() {
    showError("");
    if (!state.token) {
      showError("Informe o APP_TOKEN na aba Ajustes para conectar ao servidor.");
      state.rotas = [];
      renderRotas();
      return;
    }
    try {
      state.rotas = await api("/rotas");
      renderRotas();
      updateBadge();
    } catch (e) {
      if (e.status === 401) {
        showError("Token não configurado ou inválido. Abra a aba Ajustes para informar o APP_TOKEN.");
      } else {
        showError(e.message || "Falha ao carregar rotas.");
      }
      state.rotas = [];
      renderRotas();
    }
  }

  function updateBadge() {
    const unread = state.rotas.reduce((acc, r) => acc + (r.alertas_nao_lidos || 0), 0);
    const badge = $("badge-alertas");
    badge.textContent = unread;
    badge.classList.toggle("hidden", unread === 0);
  }

  function renderRotas() {
    const list = $("rotas-list");
    const empty = $("rotas-empty");
    if (!state.rotas.length) {
      list.innerHTML = "";
      empty.classList.remove("hidden");
      return;
    }
    empty.classList.add("hidden");
    list.innerHTML = state.rotas
      .map((r) => {
        const tipo = r.data_volta ? `Ida e volta (${fmtDate(r.data_volta)})` : "Só ida";
        const pills = [`<span class="pill">${esc(tipo)}</span>`];
        if (r.alertas_nao_lidos > 0) {
          pills.push(`<span class="pill pill-alert">${r.alertas_nao_lidos} alerta(s)</span>`);
        }
        if (r.coletando) pills.push(`<span class="pill pill-warn">Coletando...</span>`);
        if (r.ultimo_erro) pills.push(`<span class="pill pill-warn">Aviso na coleta</span>`);
        return `
          <article class="card route-card" data-id="${r.id}">
            <div class="route-top">
              <div>
                <div class="route-code">${esc(r.origem)} → ${esc(r.destino)}</div>
                <div class="route-meta">${r.datas.map(fmtDate).join(", ")}</div>
              </div>
              <div>
                <div class="price-big">${money(r.menor_preco)}</div>
                <div class="price-sub">${esc(r.menor_companhia || (r.coletando ? "Buscando" : "Sem dados"))}</div>
              </div>
            </div>
            <div>${pills.join("")}</div>
          </article>
        `;
      })
      .join("");

    list.querySelectorAll(".route-card").forEach((el) => {
      el.addEventListener("click", () => openDetalhe(Number(el.dataset.id)));
    });
  }

  function buildSvgChart(historico) {
    if (!historico || historico.length < 2) {
      return `<p class="muted">Colete pelo menos 2 vezes para ver o gráfico de evolução.</p>`;
    }
    const vals = historico.map((p) => p.preco);
    const min = Math.min(...vals);
    const max = Math.max(...vals);
    const span = max - min || 1;
    const W = 600, H = 150, P = 14;
    const pts = historico.map((p, i) => {
      const x = P + (i / (historico.length - 1)) * (W - P * 2);
      const y = H - P - ((p.preco - min) / span) * (H - P * 2);
      return `${x.toFixed(1)},${y.toFixed(1)}`;
    });
    return `
      <div class="chart-wrap">
        <svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none">
          <polyline fill="none" stroke="#22d3a6" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" points="${pts.join(" ")}" />
        </svg>
        <div class="list-row" style="padding:4px 0 0;border:none;">
          <span class="sub">Mín: ${money(min)}</span>
          <span class="sub">Máx: ${money(max)}</span>
        </div>
      </div>`;
  }

  async function openDetalhe(rid) {
    const rota = state.rotas.find((r) => r.id === rid) || (await api(`/rotas/${rid}`));
    state.rotaAtual = rota;
    document.querySelectorAll(".view").forEach((v) => v.classList.remove("active"));
    $("view-detalhe").classList.add("active");
    $("detalhe-conteudo").innerHTML = `<div class="card"><p class="muted">Carregando relatório...</p></div>`;

    try {
      const rel = await api(`/relatorio/${rid}`);
      let shows = [];
      if (rota.artista) {
        try {
          shows = await api(`/shows?artista=${encodeURIComponent(rota.artista)}&pais=${encodeURIComponent(rota.pais || "BR")}`);
        } catch (_) {}
      }
      const st = rel.estatisticas || {};
      const varTxt =
        st.variacao_percentual == null
          ? "—"
          : `${st.variacao_percentual > 0 ? "+" : ""}${st.variacao_percentual}%`;

      $("detalhe-conteudo").innerHTML = `
        <div class="card">
          <h2 style="font-size:1.3rem;margin-bottom:4px;">${esc(rota.origem)} → ${esc(rota.destino)}</h2>
          <p class="muted" style="margin-bottom:0;">
            ${rota.data_volta ? `Ida e volta (${fmtDate(rota.data_volta)})` : "Só ida"}
            ${rota.preco_alvo ? ` • Alvo: ${money(rota.preco_alvo)}` : ""}
            ${st.ultima_coleta ? ` • Última coleta: ${esc(st.ultima_coleta.replace("T", " ").slice(0, 16))}` : ""}
          </p>
          ${st.ultimo_erro ? `<p class="feedback error">${esc(st.ultimo_erro)}</p>` : ""}
          <a class="btn-link" href="${esc(rel.google_voos_url)}" target="_blank" rel="noopener">Abrir esta rota no Google Voos ↗</a>
        </div>

        <div class="stats-grid">
          <div class="stat-box"><div class="stat-label">Menor preço</div><div class="stat-val accent">${money(st.menor_preco)}</div></div>
          <div class="stat-box"><div class="stat-label">Média</div><div class="stat-val">${money(st.preco_medio)}</div></div>
          <div class="stat-box"><div class="stat-label">Maior</div><div class="stat-val">${money(st.maior_preco)}</div></div>
          <div class="stat-box"><div class="stat-label">Variação</div><div class="stat-val">${varTxt}</div></div>
        </div>

        <div class="card">
          <h2>Evolução de preço</h2>
          ${buildSvgChart(rel.historico)}
        </div>

        <div class="card">
          <h2>Datas mais baratas</h2>
          ${
            rel.datas.length
              ? rel.datas
                  .map(
                    (d) => `<div class="list-row">
                      <div><strong>${fmtDate(d.nome)}</strong><div class="sub">${esc(d.detalhe)}</div></div>
                      <div class="val">${money(d.preco)}</div>
                    </div>`
                  )
                  .join("")
              : `<p class="muted">Ainda sem dados de voos.</p>`
          }
        </div>

        <div class="card">
          <h2>Melhor dia da semana para comprar</h2>
          ${
            rel.compra.length
              ? rel.compra
                  .map(
                    (d) => `<div class="list-row">
                      <div><strong>${esc(d.nome)}</strong><div class="sub">${esc(d.detalhe)}</div></div>
                      <div class="val">${money(d.preco)}</div>
                    </div>`
                  )
                  .join("")
              : `<p class="muted">Aguardando mais coletas para calcular a média.</p>`
          }
        </div>

        <div class="card">
          <h2>Hospedagem (diária média)</h2>
          ${
            rel.hotel.length
              ? rel.hotel
                  .map(
                    (h) => `<div class="list-row">
                      <div><strong>${fmtDate(h.nome)}</strong><div class="sub">${esc(h.detalhe)}</div></div>
                      <div class="val">${money(h.preco)}</div>
                    </div>`
                  )
                  .join("")
              : `<p class="muted">${rota.cidade ? "Sem dados de hotel ainda." : "Nenhuma cidade informada nesta rota."}</p>`
          }
        </div>

        ${
          rota.artista
            ? `<div class="card">
                <h2>Shows: ${esc(rota.artista)}</h2>
                ${
                  shows.length
                    ? shows
                        .map(
                          (s) => `<div class="list-row">
                            <div>
                              <strong>${esc(s.nome)}</strong>
                              <div class="sub">${fmtDate(s.data)} ${s.local ? "• " + esc(s.local) : ""}</div>
                            </div>
                            ${s.url ? `<a class="btn-link" style="margin:0" href="${esc(s.url)}" target="_blank" rel="noopener">${s.preco ? money(s.preco) : "Ver ↗"}</a>` : ""}
                          </div>`
                        )
                        .join("")
                    : `<p class="muted">Nenhum evento encontrado (verifique se TICKETMASTER_KEY está configurada).</p>`
                }
              </div>`
            : ""
        }
      `;
    } catch (e) {
      $("detalhe-conteudo").innerHTML = `<div class="card"><p class="feedback error">${esc(e.message)}</p></div>`;
    }
  }

  async function loadAlertas() {
    try {
      state.alertas = await api("/alertas");
      const list = $("alertas-list");
      const empty = $("alertas-empty");
      if (!state.alertas.length) {
        list.innerHTML = "";
        empty.classList.remove("hidden");
        return;
      }
      empty.classList.add("hidden");
      const labels = { alvo: "🎯 Preço-alvo atingido", recorde: "🏆 Novo menor preço", queda: "📉 Queda forte" };
      list.innerHTML = state.alertas
        .map(
          (a) => `<article class="card alert-card ${a.lido ? "read" : ""}" data-rota="${a.rota}">
            <div class="route-top">
              <div>
                <strong>${labels[a.tipo] || a.tipo} • ${esc(a.origem)} → ${esc(a.destino)}</strong>
                <div class="route-meta">${fmtDate(a.data)} • ${esc(a.detalhe)}</div>
              </div>
              <div>
                <div class="price-big">${money(a.preco)}</div>
                ${a.preco_anterior ? `<div class="price-sub">ref. ${money(a.preco_anterior)}</div>` : ""}
              </div>
            </div>
          </article>`
        )
        .join("");
      list.querySelectorAll(".alert-card").forEach((el) => {
        el.addEventListener("click", () => openDetalhe(Number(el.dataset.rota)));
      });
    } catch (e) {
      showError(e.message);
    }
  }

  function renderChips() {
    $("datas-chips").innerHTML = state.datasForm
      .map(
        (d) => `<span class="chip">${fmtDate(d)} <button type="button" data-date="${d}" aria-label="Remover ${d}">×</button></span>`
      )
      .join("");
    $("datas-chips").querySelectorAll("button").forEach((b) => {
      b.addEventListener("click", () => {
        state.datasForm = state.datasForm.filter((x) => x !== b.dataset.date);
        renderChips();
      });
    });
  }

  function openModal(rota = null) {
    state.editingId = rota ? rota.id : null;
    $("modal-titulo").textContent = rota ? "Editar rota" : "Nova rota";
    $("form-erro").textContent = "";
    $("inp-origem").value = rota ? rota.origem : "CGR";
    $("inp-destino").value = rota ? rota.destino : "";
    $("inp-cidade").value = rota ? rota.cidade || "" : "";
    $("inp-noites").value = rota ? rota.noites_hotel || 1 : 1;
    $("inp-artista").value = rota ? rota.artista || "" : "";
    $("inp-pais").value = rota ? rota.pais || "BR" : "BR";
    $("inp-alvo").value = rota && rota.preco_alvo ? rota.preco_alvo : "";
    $("inp-notas").value = rota ? rota.notas || "" : "";
    $("inp-ida-volta").checked = Boolean(rota && rota.data_volta);
    $("wrap-volta").classList.toggle("hidden", !rota || !rota.data_volta);
    $("inp-volta").value = rota && rota.data_volta ? rota.data_volta : "";
    state.datasForm = rota ? [...rota.datas] : [];
    renderChips();
    $("modal-rota").classList.remove("hidden");
  }

  function closeModal() {
    $("modal-rota").classList.add("hidden");
  }

  // Event bindings
  document.querySelectorAll(".tab").forEach((btn) =>
    btn.addEventListener("click", () => switchTab(btn.dataset.tab))
  );
  $("btn-nova-rota").addEventListener("click", () => openModal(null));
  $("btn-empty-nova").addEventListener("click", () => openModal(null));
  $("btn-fechar-modal").addEventListener("click", closeModal);
  $("btn-cancelar-rota").addEventListener("click", closeModal);
  $("btn-voltar").addEventListener("click", () => switchTab("rotas"));

  $("btn-swap").addEventListener("click", () => {
    const o = $("inp-origem").value;
    $("inp-origem").value = $("inp-destino").value;
    $("inp-destino").value = o;
  });

  $("inp-ida-volta").addEventListener("change", (e) => {
    $("wrap-volta").classList.toggle("hidden", !e.target.checked);
  });

  $("btn-add-data").addEventListener("click", () => {
    const d = $("inp-data").value;
    if (!d) return;
    if (!state.datasForm.includes(d)) {
      state.datasForm.push(d);
      state.datasForm.sort();
      renderChips();
    }
    $("inp-data").value = "";
  });

  const sugTimers = {};
  function wireAirportAutocomplete(inputId, listId, isDestino) {
    const inp = $(inputId);
    const box = $(listId);
    inp.addEventListener("input", () => {
      clearTimeout(sugTimers[inputId]);
      const q = inp.value.trim();
      sugTimers[inputId] = setTimeout(async () => {
        try {
          const items = await api(`/aeroportos?q=${encodeURIComponent(q)}&limite=10`);
          if (!items.length) {
            box.classList.add("hidden");
            return;
          }
          box.innerHTML = items
            .map(
              (a) => `<button type="button" class="suggestion-item" data-code="${esc(a.code)}" data-city="${esc(a.city)}">
                <span>
                  ${esc(a.all_airports ? `${a.city} — Todos os aeroportos` : `${a.city} — ${a.name}`)}
                  <small>${esc(a.all_airports && a.included.length ? a.included.join(", ") : [a.region, a.country].filter(Boolean).join(", "))}</small>
                </span>
                <span class="suggestion-code">${esc(a.code)}</span>
              </button>`
            )
            .join("");
          box.classList.remove("hidden");
          box.querySelectorAll(".suggestion-item").forEach((btn) => {
            btn.addEventListener("mousedown", (ev) => {
              ev.preventDefault();
              inp.value = btn.dataset.code;
              if (isDestino && !$("inp-cidade").value.trim()) {
                $("inp-cidade").value = btn.dataset.city.split(" / ")[0];
              }
              box.classList.add("hidden");
            });
          });
        } catch (_) {
          box.classList.add("hidden");
        }
      }, 150);
    });
    inp.addEventListener("focus", () => inp.dispatchEvent(new Event("input")));
    inp.addEventListener("blur", () => setTimeout(() => box.classList.add("hidden"), 150));
  }
  wireAirportAutocomplete("inp-origem", "sug-origem", false);
  wireAirportAutocomplete("inp-destino", "sug-destino", true);

  $("form-rota").addEventListener("submit", async (e) => {
    e.preventDefault();
    $("form-erro").textContent = "";
    const pendingDate = $("inp-data").value;
    if (pendingDate && !state.datasForm.includes(pendingDate)) {
      state.datasForm.push(pendingDate);
      state.datasForm.sort();
      renderChips();
    }
    if (!state.datasForm.length) {
      $("form-erro").textContent = "Adicione ao menos uma data de ida.";
      return;
    }
    const payload = {
      origem: $("inp-origem").value.trim().toUpperCase(),
      destino: $("inp-destino").value.trim().toUpperCase(),
      datas: state.datasForm,
      data_volta: $("inp-ida-volta").checked && $("inp-volta").value ? $("inp-volta").value : null,
      cidade: $("inp-cidade").value.trim(),
      noites_hotel: Number($("inp-noites").value || 1),
      artista: $("inp-artista").value.trim(),
      pais: ($("inp-pais").value || "BR").trim().toUpperCase(),
      preco_alvo: $("inp-alvo").value ? Number($("inp-alvo").value) : null,
      notas: $("inp-notas").value.trim(),
    };
    try {
      if (state.editingId) {
        await api(`/rotas/${state.editingId}`, "PUT", payload);
      } else {
        await api("/rotas", "POST", payload);
      }
      closeModal();
      await loadRotas();
    } catch (err) {
      $("form-erro").textContent = err.message;
    }
  });

  $("btn-atualizar-rota").addEventListener("click", async () => {
    if (!state.rotaAtual) return;
    const btn = $("btn-atualizar-rota");
    btn.disabled = true;
    btn.textContent = "Coletando...";
    try {
      await api(`/rotas/${state.rotaAtual.id}/coletar?sincrono=true`, "POST");
      await openDetalhe(state.rotaAtual.id);
    } catch (err) {
      showError(err.message);
    } finally {
      btn.disabled = false;
      btn.textContent = "Atualizar";
    }
  });

  $("btn-editar-rota").addEventListener("click", () => {
    if (state.rotaAtual) openModal(state.rotaAtual);
  });

  $("btn-apagar-rota").addEventListener("click", async () => {
    if (!state.rotaAtual) return;
    if (!confirm(`Apagar a rota ${state.rotaAtual.origem} → ${state.rotaAtual.destino}?`)) return;
    await api(`/rotas/${state.rotaAtual.id}`, "DELETE");
    state.rotaAtual = null;
    switchTab("rotas");
  });

  $("btn-marcar-lidos").addEventListener("click", async () => {
    await api("/alertas/marcar-lidos", "POST");
    await loadAlertas();
    await loadRotas();
  });

  $("btn-salvar-cfg").addEventListener("click", async () => {
    state.url = $("cfg-url").value.trim() || window.location.origin;
    state.token = $("cfg-token").value.trim();
    localStorage.setItem(LS_URL, state.url);
    localStorage.setItem(LS_TOKEN, state.token);
    const fb = $("cfg-feedback");
    fb.classList.remove("error");
    fb.textContent = "Testando conexão...";
    try {
      const h = await api("/health");
      await api("/rotas");
      fb.textContent = `Conectado com sucesso (${h.app} v${h.versao}${h.demo ? " • modo demo" : ""})!`;
      await checkHealth();
    } catch (err) {
      fb.classList.add("error");
      fb.textContent = `Falha na conexão: ${err.message}`;
    }
  });

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }

  checkHealth().then(loadRotas);
})();
