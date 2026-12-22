import { ref } from 'vue'

export const error = ref('')

/** Ejecuta una acción y muestra el mensaje si falla. */
export async function intentar(accion) {
  error.value = ''
  try {
    await accion()
    return true
  } catch (e) {
    error.value = e.message
    return false
  }
}
