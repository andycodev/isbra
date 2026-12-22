<script setup>
import { ref, reactive, onMounted } from 'vue'
import { supabase, q, detallePendiente, soles, fechaCorta, hoy } from '../lib/cobranza'
import { intentar } from '../lib/error'
import { cobrar } from '../lib/cobrar'

const props = defineProps({ id: String })
const saldo = ref(null)
const pendientes = ref([])
const pagos = ref([])
const pago = reactive({ monto: '', metodo: 'efectivo' })
const envase = reactive({ tipo: 'botella', cantidad: '' })
const datos = reactive({ nombre: '', celular: '' })
const ocupado = ref(false)

async function cargar() {
  saldo.value = await q(supabase.from('v_saldos').select('*').eq('persona_id', props.id).single())
  pendientes.value = await detallePendiente(props.id)
  pagos.value = await q(supabase.from('pagos').select('*').eq('persona_id', props.id)
    .eq('anulado', false).order('creado_en', { ascending: false }).limit(10))
  Object.assign(datos, { nombre: saldo.value.nombre, celular: saldo.value.celular || '' })
}

async function guardar(accion) {
  ocupado.value = true
  await intentar(async () => { await accion(); await cargar() })
  ocupado.value = false
}

const abonar = () => guardar(async () => {
  await q(supabase.from('pagos').insert({ persona_id: props.id, fecha: hoy(), monto: pago.monto, metodo: pago.metodo }))
  pago.monto = ''
})

const devolver = () => guardar(async () => {
  await q(supabase.from('envases').insert({ persona_id: props.id, fecha: hoy(), tipo: envase.tipo, cantidad: -envase.cantidad }))
  envase.cantidad = ''
})

const anular = (tabla, id) => {
  if (!confirm('¿Anular este registro?')) return
  guardar(() => q(supabase.from(tabla).update({ anulado: true }).eq('id', id)))
}

const editar = () => guardar(() =>
  q(supabase.from('personas').update({ nombre: datos.nombre.trim(), celular: datos.celular || null }).eq('id', props.id)))

onMounted(() => intentar(cargar))
</script>

<template>
  <template v-if="saldo">
    <h1>{{ saldo.nombre }}</h1>
    <div class="total">{{ soles(saldo.deuda) }}</div>
    <small v-if="saldo.deuda < 0">Tiene saldo a favor. </small>
    <small>Envases: {{ saldo.botellas_pendientes }} botellas, {{ saldo.cajas_pendientes }} cajas</small>
    <p><button class="wa" :disabled="!saldo.celular" @click="cobrar(saldo)">Enviar detalle por WhatsApp</button></p>

    <h2>Pendiente de pago</h2>
    <p v-if="!pendientes.length" class="gris">No debe consumos.</p>
    <div v-for="c in pendientes" :key="c.consumo_id" class="card fila">
      <span>{{ fechaCorta(c.fecha) }} · {{ c.cantidad }} {{ c.unidad }}(s) {{ c.cerveza }}<br /><b>{{ soles(c.pendiente) }}</b></span>
      <button class="sec" :disabled="ocupado" @click="anular('consumos', c.consumo_id)">Anular</button>
    </div>

    <h2>Registrar abono</h2>
    <form class="card" @submit.prevent="abonar">
      <input v-model.number="pago.monto" type="number" step="0.01" min="0.01" placeholder="Monto S/" required />
      <select v-model="pago.metodo"><option>efectivo</option><option>yape</option><option>plin</option><option>otro</option></select>
      <button :disabled="ocupado">Guardar abono</button>
    </form>

    <h2>Devolución de envases</h2>
    <form class="card" @submit.prevent="devolver">
      <select v-model="envase.tipo"><option value="botella">Botellas</option><option value="caja">Cajas</option></select>
      <input v-model.number="envase.cantidad" type="number" min="1" step="1" placeholder="Cantidad devuelta" required />
      <button :disabled="ocupado">Guardar devolución</button>
    </form>

    <template v-if="pagos.length">
      <h2>Últimos abonos</h2>
      <div v-for="p in pagos" :key="p.id" class="card fila">
        <span>{{ fechaCorta(p.fecha) }} · {{ p.metodo }} · <b>{{ soles(p.monto) }}</b></span>
        <button class="sec" :disabled="ocupado" @click="anular('pagos', p.id)">Anular</button>
      </div>
    </template>

    <h2>Datos</h2>
    <form class="card" @submit.prevent="editar">
      <input v-model="datos.nombre" required />
      <input v-model="datos.celular" inputmode="numeric" pattern="9[0-9]{8}" placeholder="Celular (9 dígitos)" />
      <button class="sec" :disabled="ocupado">Actualizar datos</button>
    </form>
  </template>
</template>
