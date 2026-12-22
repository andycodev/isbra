<script setup>
import { ref, reactive, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { supabase, q, soles, hoy } from '../lib/cobranza'
import { intentar } from '../lib/error'

const router = useRouter()
const personas = ref([])
const cervezas = ref([])
const nueva = reactive({ nombre: '', celular: '' })
const f = reactive({ persona_id: '', cerveza_id: '', fecha: hoy(), unidad: 'botella', cantidad: 1, envases: false })
const ocupado = ref(false)

const cerveza = computed(() => cervezas.value.find((c) => c.id === f.cerveza_id))
const total = computed(() =>
  cerveza.value ? f.cantidad * (f.unidad === 'caja' ? cerveza.value.precio_caja : cerveza.value.precio_botella) : 0)

onMounted(() => intentar(async () => {
  personas.value = await q(supabase.from('personas').select('id,nombre').order('nombre'))
  cervezas.value = await q(supabase.from('cervezas').select('*').eq('activa', true).order('nombre'))
  if (cervezas.value.length) f.cerveza_id = cervezas.value[0].id
}))

async function guardar() {
  ocupado.value = true
  await intentar(async () => {
    let persona_id = f.persona_id
    if (persona_id === 'nueva') {
      const p = await q(supabase.from('personas')
        .insert({ nombre: nueva.nombre.trim(), celular: nueva.celular || null }).select().single())
      persona_id = p.id
      // si algo falla después, no se crea dos veces
      personas.value.push(p)
      f.persona_id = p.id
    }
    await q(supabase.from('consumos').insert({
      persona_id, cerveza_id: f.cerveza_id, fecha: f.fecha, unidad: f.unidad, cantidad: f.cantidad,
    }))
    if (f.envases) {
      const tipo = f.unidad === 'caja' ? 'caja' : 'botella'
      await q(supabase.from('envases').insert({ persona_id, fecha: f.fecha, tipo, cantidad: f.cantidad }))
    }
    router.push(`/persona/${persona_id}`)
  })
  ocupado.value = false
}
</script>

<template>
  <h1>Nuevo consumo</h1>
  <p v-if="!cervezas.length">Primero registra una cerveza en <RouterLink to="/precios"><b>Precios</b></RouterLink>.</p>
  <form v-else @submit.prevent="guardar">
    <label>Persona
      <select v-model="f.persona_id" required>
        <option value="" disabled>Elige…</option>
        <option value="nueva">+ Persona nueva</option>
        <option v-for="p in personas" :key="p.id" :value="p.id">{{ p.nombre }}</option>
      </select>
    </label>
    <template v-if="f.persona_id === 'nueva'">
      <input v-model="nueva.nombre" placeholder="Nombre" required />
      <input v-model="nueva.celular" inputmode="numeric" pattern="9[0-9]{8}" placeholder="Celular (9 dígitos)" />
    </template>
    <label>Cerveza
      <select v-model="f.cerveza_id" required>
        <option v-for="c in cervezas" :key="c.id" :value="c.id">{{ c.nombre }}</option>
      </select>
    </label>
    <label>Por
      <select v-model="f.unidad"><option value="botella">Botella</option><option value="caja">Caja</option></select>
    </label>
    <label>Cantidad <input v-model.number="f.cantidad" type="number" min="1" step="1" required /></label>
    <label>Fecha <input v-model="f.fecha" type="date" required /></label>
    <label class="check"><input v-model="f.envases" type="checkbox" /> Se lleva los envases</label>
    <div class="total">{{ soles(total) }}</div>
    <button :disabled="ocupado">Guardar</button>
  </form>
</template>
