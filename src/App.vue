<script setup>
import { ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { supabase } from './lib/cobranza'
import { error } from './lib/error'

const sesion = ref(null)
const listo = ref(false)
const email = ref('')
const password = ref('')
const route = useRoute()

supabase.auth.onAuthStateChange((_evento, s) => {
  sesion.value = s
  listo.value = true
})
watch(() => route.fullPath, () => (error.value = ''))

async function entrar() {
  const r = await supabase.auth.signInWithPassword({ email: email.value, password: password.value })
  error.value = r.error ? 'Correo o contraseña incorrectos' : ''
}
</script>

<template>
  <main v-if="listo">
    <p v-if="error" class="error">{{ error }}</p>
    <form v-if="!sesion" @submit.prevent="entrar">
      <h1>Control de Deudas</h1>
      <label>Correo <input v-model="email" type="email" required autocomplete="username" /></label>
      <label>Contraseña <input v-model="password" type="password" required autocomplete="current-password" /></label>
      <button>Entrar</button>
    </form>
    <template v-else>
      <RouterView :key="route.fullPath" />
      <nav>
        <RouterLink to="/">Deudores</RouterLink>
        <RouterLink to="/nuevo">+ Consumo</RouterLink>
        <RouterLink to="/precios">Precios</RouterLink>
        <RouterLink to="/reportes">Reportes</RouterLink>
      </nav>
    </template>
  </main>
</template>
