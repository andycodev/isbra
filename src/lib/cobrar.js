import { armarMensaje, detallePendiente, enlaceWhatsApp } from './cobranza'
import { intentar } from './error'

export const leerYape = () => {
  try { return localStorage.getItem('yape') || '' } catch { return '' }
}

export const cobrar = (saldo) =>
  intentar(async () => {
    const detalle = await detallePendiente(saldo.persona_id)
    window.location.href = enlaceWhatsApp(saldo.celular, armarMensaje(saldo, detalle, leerYape()))
  })
