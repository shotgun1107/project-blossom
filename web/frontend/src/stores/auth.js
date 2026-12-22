import { defineStore } from 'pinia'
import { api } from '../api'

export const useAuth = defineStore('auth', {
  state: () => ({
    token: sessionStorage.getItem('blossom.token'),
    username: sessionStorage.getItem('blossom.username'),
  }),
  actions: {
    connect() {
      api.interceptors.request.use(config => {
        if (this.token) config.headers.Authorization = 'Token ' + this.token
        return config
      })
      api.interceptors.response.use(null, error => {
        if (error.response?.status === 401 &&
            error.config.headers.Authorization === 'Token ' + this.token) this.clear()
        return Promise.reject(error)
      })
    },
    async authenticate(credentials, signup) {
      const path = signup ? 'accounts/signup/' : 'accounts/login/'
      const { data } = await api.post(path, credentials)
      const { username } = credentials
      if (!data.key) throw new Error('토큰 누락')
      this.token = data.key
      this.username = username
      sessionStorage.setItem('blossom.token', this.token)
      sessionStorage.setItem('blossom.username', username)
    },
    clear() {
      this.token = this.username = null
      sessionStorage.removeItem('blossom.token')
      sessionStorage.removeItem('blossom.username')
    },
    async logout() {
      try {
        await api.post('accounts/logout/')
      } finally {
        this.clear()
      }
    },
  },
})
