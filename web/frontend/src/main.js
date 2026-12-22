import { createApp } from 'vue'
import { createPinia } from 'pinia'
import App from './App.vue'
import router from './router'
import { useAuth } from './stores/auth'
import '@fontsource/cormorant-garamond/latin-600.css'
import './style.css'

const app = createApp(App)
app.use(createPinia())
useAuth().connect()
app.use(router)
app.mount('#app')
