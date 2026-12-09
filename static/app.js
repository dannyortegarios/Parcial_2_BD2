"use strict";
/* Front-end sencillo: consume la API REST (/api/...). Todo texto se inserta con textContent (sin XSS). */

const $ = (id) => document.getElementById(id);
const MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
const DIAS_SEM = ["D", "L", "M", "M", "J", "V", "S"];

const estado = { rol: null, token: null, fecha: null, mes: null, diasConAud: new Set() };

/* ---------- utilidades ---------- */
const pad = (n) => String(n).padStart(2, "0");
const iso = (y, m, d) => `${y}-${pad(m)}-${pad(d)}`;

async function api(ruta, opciones = {}) {
  const cab = { "Content-Type": "application/json" };
  if (estado.token) cab["Authorization"] = "Bearer " + estado.token;
  const resp = await fetch("/api" + ruta, { ...opciones, headers: cab });
  const datos = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    if (resp.status === 401 && estado.token) { cerrarSesionLocal(); }
    const e = datos.error || { mensaje: "Error de red" };
    const err = new Error(e.mensaje);
    err.detalles = e.detalles;
    err.status = resp.status;
    throw err;
  }
  return datos;
}

function mostrar(vista) {
  $("vista-login").hidden = vista !== "login";
  $("vista-app").hidden = vista !== "app";
}

function cerrarSesionLocal() {
  estado.token = null;
  sessionStorage.removeItem("token");
  mostrar("login");
}

/* ---------- login / logout ---------- */
$("form-login").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  $("login-error").textContent = "";
  try {
    const r = await api("/login", { method: "POST", body: JSON.stringify({
      usuario: $("login-usuario").value, password: $("login-password").value }) });
    estado.token = r.token;
    sessionStorage.setItem("token", r.token);
    $("login-password").value = "";
    await iniciarApp(r.usuario);
  } catch (e) {
    $("login-error").textContent = e.message;
  }
});

$("btn-salir").addEventListener("click", async () => {
  try { await api("/logout", { method: "POST" }); } catch (_) { /* da igual */ }
  cerrarSesionLocal();
});

/* ---------- arranque ---------- */
async function iniciarApp(usuario) {
  estado.rol = usuario.rol;
  $("nombre-usuario").textContent = usuario.nombre_completo;
  mostrar("app");
  const cfg = await api("/config");
  const [y, m, d] = cfg.fecha_inicial.split("-").map(Number);
  estado.fecha = iso(y, m, d);
  estado.mes = { y, m };
  await Promise.all([cargarAgenda(), cargarCalendario(), cargarResumen()]);
}

async function restaurarSesion() {
  const t = sessionStorage.getItem("token");
  if (!t) return mostrar("login");
  estado.token = t;
  try { const r = await api("/me"); await iniciarApp(r.usuario); }
  catch (_) { cerrarSesionLocal(); }
}

/* ---------- agenda / resumen ---------- */
async function cargarAgenda() {
  const r = await api("/agenda?fecha=" + estado.fecha);
  $("fecha-texto").textContent = r.fecha_texto;
  const tbody = $("tabla-agenda");
  tbody.replaceChildren();
  for (const a of r.audiencias) {
    const tr = document.createElement("tr");
    for (const v of [a.aseguradora, a.cliente, a.juzgado]) {
      const td = document.createElement("td");
      td.textContent = v;
      tr.appendChild(td);
    }
    tbody.appendChild(tr);
  }
  $("agenda-vacia").hidden = r.total > 0;
}

async function cargarResumen() {
  const r = await api("/resumen");
  $("n-pendientes").textContent = r.pendientes;
  $("n-curso").textContent = r.en_curso;
  $("n-cerrados").textContent = r.cerrados;
}

/* ---------- calendario ---------- */
async function cargarCalendario() {
  const { y, m } = estado.mes;
  const r = await api(`/calendario?mes=${y}-${pad(m)}`);
  estado.diasConAud = new Set(r.dias_con_audiencias);
  dibujarCalendario();
}

function dibujarCalendario() {
  const { y, m } = estado.mes;
  $("cal-titulo").textContent = `${MESES[m - 1]} ${y}`;
  const sem = $("cal-dias-semana");
  if (!sem.childElementCount) {
    for (const l of DIAS_SEM) { const s = document.createElement("span"); s.textContent = l; sem.appendChild(s); }
  }
  const cont = $("cal-dias");
  cont.replaceChildren();
  const primero = new Date(y, m - 1, 1).getDay();           // 0 = domingo
  const diasMes = new Date(y, m, 0).getDate();
  const diasPrev = new Date(y, m - 1, 0).getDate();
  const celdas = Math.ceil((primero + diasMes) / 7) * 7;
  for (let i = 0; i < celdas; i++) {
    const b = document.createElement("button");
    b.type = "button";
    b.className = "cal-dia";
    let dia, fy = y, fm = m, fuera = false;
    if (i < primero) { dia = diasPrev - primero + i + 1; fm = m - 1; fuera = true; }
    else if (i >= primero + diasMes) { dia = i - primero - diasMes + 1; fm = m + 1; fuera = true; }
    else { dia = i - primero + 1; }
    if (fm === 0) { fm = 12; fy = y - 1; }
    if (fm === 13) { fm = 1; fy = y + 1; }
    b.textContent = dia;
    if (fuera) b.classList.add("fuera");
    else if (estado.diasConAud.has(dia)) b.classList.add("tiene");
    if (i % 7 === 0 || i % 7 === 6) b.classList.add("finde");
    const f = iso(fy, fm, dia);
    if (f === estado.fecha) b.classList.add("sel");
    b.addEventListener("click", () => seleccionarDia(fy, fm, dia));
    cont.appendChild(b);
  }
}

async function seleccionarDia(y, m, d) {
  estado.fecha = iso(y, m, d);
  const cambioMes = y !== estado.mes.y || m !== estado.mes.m;
  estado.mes = { y, m };
  if (cambioMes) await cargarCalendario(); else dibujarCalendario();
  await cargarAgenda();
}

async function cambiarMes(delta) {
  let { y, m } = estado.mes;
  m += delta;
  if (m === 0) { m = 12; y--; }
  if (m === 13) { m = 1; y++; }
  estado.mes = { y, m };
  await cargarCalendario();
}
$("mes-ant").addEventListener("click", () => cambiarMes(-1));
$("mes-sig").addEventListener("click", () => cambiarMes(1));

/* ---------- botón "+" : nuevo expediente ---------- */
async function llenarSelect(sel, items, etiqueta) {
  sel.replaceChildren();
  for (const it of items) {
    const o = document.createElement("option");
    o.value = it.id;
    o.textContent = etiqueta(it);
    sel.appendChild(o);
  }
}

$("btn-nuevo").addEventListener("click", async () => {
  $("nuevo-error").textContent = "";
  try {
    const [a, j, t] = await Promise.all([api("/aseguradoras"), api("/juzgados"), api("/tipos-caso")]);
    await llenarSelect($("sel-aseg"), a.aseguradoras, (x) => x.nombre);
    await llenarSelect($("sel-juz"), j.juzgados, (x) => x.etiqueta);
    await llenarSelect($("sel-tipo"), t.tipos_caso, (x) => x.nombre);
    $("lbl-lic").hidden = estado.rol !== "ADMIN";   // el ADMIN elige el licenciado
    if (estado.rol === "ADMIN") {
      const l = await api("/licenciados");
      await llenarSelect($("sel-lic"), l.licenciados, (x) => x.nombre_completo);
    }
  } catch (e) { $("nuevo-error").textContent = e.message; }
  $("form-nuevo").elements["fecha"].value = estado.fecha;
  $("dlg-nuevo").showModal();
});
$("nuevo-cancelar").addEventListener("click", () => $("dlg-nuevo").close());

$("form-nuevo").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  const f = ev.target.elements;
  $("nuevo-error").textContent = "";
  const cuerpo = {
    numero: f["numero"].value, aseguradora_id: Number(f["aseguradora_id"].value),
    juzgado_id: Number(f["juzgado_id"].value), tipo_caso_id: Number(f["tipo_caso_id"].value),
    cliente_nombre: f["cliente_nombre"].value,
    cliente_cedula: f["cliente_cedula"].value, estado: f["estado"].value,
    descripcion: f["descripcion"].value || null,
    ...(estado.rol === "ADMIN" ? { licenciado_id: Number(f["licenciado_id"].value) } : {}),
    fecha_hora: `${f["fecha"].value} ${f["hora"].value}`,
  };
  try {
    await api("/expedientes", { method: "POST", body: JSON.stringify(cuerpo) });
    $("dlg-nuevo").close();
    ev.target.reset();
    const [y, m, d] = cuerpo.fecha_hora.slice(0, 10).split("-").map(Number);
    await seleccionarDia(y, m, d);
    await cargarResumen();
  } catch (e) {
    const det = e.detalles ? " " + Object.entries(e.detalles).map(([k, v]) => `${k}: ${v}`).join("; ") : "";
    $("nuevo-error").textContent = e.message + det;
  }
});

/* ---------- olvidaste tu contraseña ---------- */
let pasoOlvido = 1;
$("link-olvido").addEventListener("click", (ev) => {
  ev.preventDefault();
  pasoOlvido = 1;
  $("olvido-paso1").hidden = false; $("olvido-paso2").hidden = true;
  $("olvido-msg").textContent = ""; $("olvido-enviar").textContent = "Solicitar";
  $("form-olvido").elements["identificador"].required = true;
  $("dlg-olvido").showModal();
});
$("olvido-cancelar").addEventListener("click", () => $("dlg-olvido").close());

$("form-olvido").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  const f = ev.target.elements;
  const msg = $("olvido-msg");
  try {
    if (pasoOlvido === 1) {
      const r = await api("/password/olvido", { method: "POST", body: JSON.stringify({ identificador: f["identificador"].value }) });
      msg.textContent = r.mensaje;
      if (r.token_dev) {   // solo en modo desarrollo (sin servidor de correo)
        f["token"].value = r.token_dev;
        msg.textContent += " (Modo desarrollo: el token se rellenó solo.)";
      }
      $("olvido-paso1").hidden = true; $("olvido-paso2").hidden = false;
      f["identificador"].required = false;
      $("olvido-enviar").textContent = "Cambiar contraseña";
      pasoOlvido = 2;
    } else {
      const r = await api("/password/restablecer", { method: "POST", body: JSON.stringify({ token: f["token"].value, nueva_password: f["nueva_password"].value }) });
      msg.textContent = r.mensaje;
      f["nueva_password"].value = "";
      setTimeout(() => $("dlg-olvido").close(), 1500);
    }
  } catch (e) { msg.textContent = e.message; }
});

restaurarSesion();
