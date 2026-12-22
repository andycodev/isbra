import { createApp } from 'vue'
import { createRouter, createWebHashHistory } from 'vue-router'
import App from './App.vue'
import Deudores from './views/Deudores.vue'
import Persona from './views/Persona.vue'
import Consumo from './views/Consumo.vue'
import Precios from './views/Precios.vue'
import Reportes from './views/Reportes.vue'
import './style.css'

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: '/', component: Deudores },
    { path: '/persona/:id', component: Persona, props: true },
    { path: '/nuevo', component: Consumo },
    { path: '/precios', component: Precios },
    { path: '/reportes', component: Reportes },
  ],
})

createApp(App).use(router).mount('#app')
