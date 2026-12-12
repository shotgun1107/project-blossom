<script setup>
import { ref } from 'vue'
import { LoaderCircle, RefreshCw, CloudOff } from '@lucide/vue'
import { api, useAction } from '../api'

const props = defineProps({ path: String, params: Object, empty: String })
const data = ref()
const items = ref()
const request = useAction()

function load() {
  return request.run(async () => {
    const response = await api.get(props.path, { params: props.params })
    const result = response.data
    if (!result || typeof result !== 'object') throw new Error('잘못된 응답')
    if (props.empty) {
      const list = Array.isArray(result) ? result : result.results
      if (!Array.isArray(list)) throw new Error('목록 누락')
      items.value = list
    }
    data.value = result
  })
}

load()
</script>

<template>
  <div v-if="request.pending" class="state" role="status">
    <LoaderCircle class="spin" /> 불러오는 중…
  </div>
  <div v-else-if="request.error" class="state" role="alert">
    <CloudOff /> {{ request.error }}
    <button class="subtle" @click="load"><RefreshCw /> 다시 시도</button>
  </div>
  <div v-else-if="empty && !items.length" class="state">{{ empty }}</div>
  <slot v-else :data="data" :items="items" :reload="load" />
</template>
