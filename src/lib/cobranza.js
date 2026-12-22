// src/lib/cobranza.js
import { createClient } from '@supabase/supabase-js'

export const supabase = createClient(
  import.meta.env.VITE_SUPABASE_URL,
  import.meta.env.VITE_SUPABASE_KEY,
)

const soles = (n) => `S/ ${Number(n).toFixed(2)}`
const fechaCorta = (f) => f.split('-').reverse().join('/')

/** Todos los que deben dinero o envases, el que más debe primero. */
export async function listarDeudores() {
  const { data, error } = await supabase
    .from('v_saldos')
    .select('*')
    .or('deuda.gt.0,botellas_pendientes.gt.0,cajas_pendientes.gt.0')
    .order('deuda', { ascending: false })
  if (error) throw error
  return data
}

export const totalPorCobrar = (deudores) =>
  deudores.reduce((suma, d) => suma + Math.max(Number(d.deuda), 0), 0)

export async function detallePendiente(personaId) {
  const { data, error } = await supabase
    .from('v_pendientes')
    .select('*')
    .eq('persona_id', personaId)
    .order('fecha')
  if (error) throw error
  return data
}

export function armarMensaje(saldo, detalle, numeroYape = '') {
  const lineas = [`Hola ${saldo.nombre}, te paso el detalle de tu cuenta:`, '']

  for (const d of detalle) {
    const unidad = d.cantidad === 1 ? d.unidad : `${d.unidad}s`
    const parcial = Number(d.pendiente) < Number(d.total) ? ` (resta ${soles(d.pendiente)})` : ''
    lineas.push(`• ${fechaCorta(d.fecha)}: ${d.cantidad} ${unidad} ${d.cerveza} = ${soles(d.total)}${parcial}`)
  }

  if (Number(saldo.deuda) > 0) lineas.push('', `*Total pendiente: ${soles(saldo.deuda)}*`)

  const envases = []
  if (saldo.botellas_pendientes > 0) envases.push(`botellas: ${saldo.botellas_pendientes}`)
  if (saldo.cajas_pendientes > 0) envases.push(`cajas: ${saldo.cajas_pendientes}`)
  if (envases.length) lineas.push('', `Envases por devolver (${envases.join(', ')})`)

  if (numeroYape && Number(saldo.deuda) > 0) lineas.push('', `Puedes yapear al ${numeroYape}. ¡Gracias!`)

  return lineas.join('\n')
}

/** Abre WhatsApp con el mensaje escrito; tú solo presionas enviar. */
export function enlaceWhatsApp(celular, mensaje) {
  return `https://wa.me/51${celular}?text=${encodeURIComponent(mensaje)}`
}

export { soles, fechaCorta }
export const hoy = () =>
  new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Lima' }).format(new Date())

/** Devuelve los datos o lanza el error de Supabase. */
export async function q(consulta) {
  const { data, error } = await consulta
  if (error) throw error
  return data
}
