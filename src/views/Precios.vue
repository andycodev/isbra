<script setup>
import { ref, reactive, onMounted } from 'vue'
import { supabase, q, soles } from '../lib/cobranza'
import { intentar } from '../lib/error'
import { leerYape } from '../lib/cobrar'

const cervezas = ref([])
const vacio = { id: null, nombre: '', botellas_por_caja: 12, precio_botella: '', precio_caja: '' }
const f = reactive({ ...vacio })
const yape = ref(leerYape())
const ocupado = ref(false)

const cargar = async () => (cervezas.value = await q(supabase.from('cervezas').select('*').order('nombre')))
const editar = (c) => Object.assign(f, c)
const guardarYape = () => { try { localStorage.setItem('yape', yape.value) } catch { /* sin almacenamiento */ } }

async function guardar() {
  ocupado.value = true
  await intentar(async () => {
    const { id, nombre, botellas_por_caja, precio_botella, precio_caja } = f
    const fila = { nombre, botellas_por_caja, precio_botella, precio_caja }
    await q(id ? supabase.from('cervezas').update(fila).eq('id', id) : supabase.from('cervezas').insert(fila))
    Object.assign(f, vacio)
    await cargar()
  })
  ocupado.value = false
}

onMounted(() => intentar(cargar))
</script>

<template>
  <h1>Precios</h1>
  <div v-for="c in cervezas" :key="c.id" class="card fila">
    <span><b>{{ c.nombre }}</b><br /><small>Botella {{ soles(c.precio_botella) }} · Caja de {{ c.botellas_por_caja }}: {{ soles(c.precio_caja) }}</small></span>
    <button class="sec" @click="editar(c)">Editar</button>
  </div>
  <h2>{{ f.id ? 'Editar cerveza' : 'Nueva cerveza' }}</h2>
  <form class="card" @submit.prevent="guardar">
    <label>Nombre <input v-model="f.nombre" required /></label>
    <label>Botellas por caja <input v-model.number="f.botellas_por_caja" type="number" min="1" required /></label>
    <label>Precio por botella <input v-model.number="f.precio_botella" type="number" min="0" step="0.01" required /></label>
    <label>Precio por caja <input v-model.number="f.precio_caja" type="number" min="0" step="0.01" required /></label>
    <button :disabled="ocupado">Guardar</button>
  </form>
  <h2>Cobros</h2>
  <label>Tu número de Yape (va en el mensaje)
    <input v-model="yape" inputmode="numeric" @change="guardarYape" />
  </label>
  <p><button class="sec" @click="supabase.auth.signOut()">Cerrar sesión</button></p>
</template>
