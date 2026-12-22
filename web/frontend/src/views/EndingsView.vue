<script setup>
import { ref } from 'vue'
import { useAuth } from '../stores/auth'
import { api, useAction } from '../api'
import ApiPanel from '../components/ApiPanel.vue'

const auth = useAuth()
const code = ref('')
const register = useAction()
const version = ref(0)

function addEnding() {
  register.run(async () => {
    await api.post('endings/', { ending_code: code.value })
    code.value = ''
    version.value++
  })
}
</script>

<template>
  <h1>엔딩 기록</h1>
  <p v-if="$route.params.username !== auth.username">본인의 엔딩 기록만 조회할 수 있어요.</p>
  <template v-else>
    <form class="row search" @submit.prevent="addEnding">
      <input v-model.trim="code" placeholder="게임에서 받은 엔딩 코드" aria-label="엔딩 코드" required maxlength="100" />
      <button :disabled="register.pending">등록</button>
    </form>
    <p v-if="register.error" role="alert">{{ register.error }}</p>
    <ApiPanel :key="version" path="endings/" empty="등록한 엔딩이 없어요." v-slot="{ items }">
      <ul>
        <li v-for="ending in items" :key="ending.id">
          <strong class="grow">{{ ending.ending_name || ending.ending_code }}</strong>
          <small>{{ ending.reached_at.slice(0, 10) }}</small>
          <RouterLink :to="{ path: '/community/write', query: { ending: ending.id } }">공유 글쓰기 →</RouterLink>
        </li>
      </ul>
    </ApiPanel>
  </template>
</template>
