import axios from 'axios'
import { reactive } from 'vue'

export const api = axios.create({
  baseURL: import.meta.env.VITE_API_BASE_URL || '/api/v1/',
  timeout: 12000,
})

export function errorMessage(error) {
  const { status, data } = error.response ?? {}
  if (error.code === 'ECONNABORTED') return '응답 시간이 길어지고 있어요. 다시 시도해 주세요.'
  if (status >= 500 && typeof data?.detail === 'string') return data.detail
  if (error.request && (!status || status >= 500)) return '서버에 연결할 수 없어요.'
  if (status === 404) return '요청한 정보를 찾을 수 없어요.'
  if (status === 401) return '로그인 정보를 확인해 주세요.'
  if (status === 403) return '권한이 없어요.'
  if (data && typeof data === 'object') {
    const message = Object.values(data).flat().filter(item => typeof item === 'string').join(' ')
    if (message) return message
  }
  return '요청을 처리할 수 없어요.'
}

export function useAction() {
  const action = reactive({
    pending: false,
    error: '',
    async run(task) {
      if (action.pending) return
      action.pending = true
      action.error = ''
      try {
        await task()
      } catch (error) {
        action.error = errorMessage(error)
      } finally {
        action.pending = false
      }
    },
  })
  return action
}
