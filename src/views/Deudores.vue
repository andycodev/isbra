<script setup>
import { ref, computed, onMounted } from 'vue'
import { supabase, q, listarDeudores, totalPorCobrar, soles } from '../lib/cobranza'
import { intentar } from '../lib/error'
import { cobrar } from '../lib/cobrar'

const personas = ref([])
const deudores = ref([])
const buscar = ref('')
const cargando = ref(true)

// Sin búsqueda se ven los que deben; al buscar, todas las personas
const lista = computed(() => {
  const t = buscar.value.trim().toLowerCase()
  return t ? personas.value.filter((p) => p.nombre.toLowerCase().includes(t)) : deudores.value
})

onMounted(async () => {
  await intentar(async () => {
    deudores.value = await listarDeudores()
    personas.value = await q(supabase.from('v_saldos').select('*').order('nombre'))
  })
  cargando.value = false
})
</script>

<template>
  <small>Total por cobrar</small>
  <div class="total">{{ soles(totalPorCobrar(deudores)) }}</div>
  <p><input v-model="buscar" placeholder="Buscar persona" /></p>
  <p v-if="cargando" class="gris">Cargando…</p>
  <p v-else-if="!lista.length" class="gris">{{ buscar ? 'Sin resultados.' : 'Nadie debe nada.' }}</p>
  <div v-for="d in lista" :key="d.persona_id" class="card fila">
    <RouterLink :to="`/persona/${d.persona_id}`">
      <b>{{ d.nombre }}</b><br />
      <span>{{ soles(d.deuda) }}</span>
      <small v-if="d.botellas_pendientes > 0"> · botellas: {{ d.botellas_pendientes }}</small>
      <small v-if="d.cajas_pendientes > 0"> · cajas: {{ d.cajas_pendientes }}</small>
    </RouterLink>
    <button class="wa" :disabled="!d.celular || (d.deuda <= 0 && d.botellas_pendientes <= 0 && d.cajas_pendientes <= 0)" @click="cobrar(d)">Cobrar</button>
  </div>
</template>
