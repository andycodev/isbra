<script setup>
import { ref, computed, onMounted } from 'vue'
import { supabase, q, soles, hoy } from '../lib/cobranza'
import { intentar } from '../lib/error'

const mes = ref(hoy().slice(0, 7))
const consumos = ref([])
const pagos = ref([])

function cargar() {
  const [a, m] = mes.value.split('-').map(Number)
  const desde = `${mes.value}-01`
  const hasta = m === 12 ? `${a + 1}-01-01` : `${a}-${String(m + 1).padStart(2, '0')}-01`
  return intentar(async () => {
    consumos.value = await q(supabase.from('consumos').select('unidad,cantidad,total')
      .eq('anulado', false).gte('fecha', desde).lt('fecha', hasta))
    pagos.value = await q(supabase.from('pagos').select('monto')
      .eq('anulado', false).gte('fecha', desde).lt('fecha', hasta))
  })
}

const suma = (lista, campo) => lista.reduce((s, x) => s + Number(x[campo]), 0)
const vendidas = (unidad) => suma(consumos.value.filter((c) => c.unidad === unidad), 'cantidad')
const fiado = computed(() => suma(consumos.value, 'total'))
const cobrado = computed(() => suma(pagos.value, 'monto'))

onMounted(cargar)
</script>

<template>
  <h1>Reportes</h1>
  <label>Mes <input v-model="mes" type="month" required @change="cargar" /></label>
  <h2>Del mes</h2>
  <div class="card fila"><span>Fiado</span><b>{{ soles(fiado) }}</b></div>
  <div class="card fila"><span>Cobrado</span><b>{{ soles(cobrado) }}</b></div>
  <div class="card fila"><span>Botellas sueltas</span><b>{{ vendidas('botella') }}</b></div>
  <div class="card fila"><span>Cajas</span><b>{{ vendidas('caja') }}</b></div>
</template>
