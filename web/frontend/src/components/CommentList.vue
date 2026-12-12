<script setup>
import { ref } from 'vue'
import { api, useAction } from '../api'
import { useAuth } from '../stores/auth'
import ApiPanel from './ApiPanel.vue'

const props = defineProps({ path: String })
const auth = useAuth()
const comment = ref('')
const action = useAction()
const version = ref(0)

function post() {
  action.run(async () => {
    await api.post(props.path, { content: comment.value })
    comment.value = ''
    version.value++
  })
}

function remove(id) {
  if (window.confirm('댓글을 삭제할까요?')) action.run(async () => {
    await api.delete('comments/' + id + '/')
    version.value++
  })
}
</script>

<template>
  <h2>댓글</h2>
  <ApiPanel :key="version" :path="path" empty="첫 댓글을 남겨 보세요." v-slot="{ items }">
    <ul>
      <li v-for="item in items" :key="item.id">
        <div class="grow">
          <RouterLink :to="{ name: '프로필', params: { username: item.user } }">@{{ item.user }}</RouterLink>
          <div class="prose">{{ item.content }}</div>
        </div>
        <button v-if="item.user === auth.username" class="subtle" :disabled="action.pending" @click="remove(item.id)">삭제</button>
      </li>
    </ul>
  </ApiPanel>
  <form v-if="auth.token" class="row search" @submit.prevent="post">
    <input required v-model.trim="comment" aria-label="댓글 내용" placeholder="댓글을 입력하세요" />
    <button :disabled="action.pending">댓글 등록</button>
  </form>
  <p v-if="action.error" role="alert">{{ action.error }}</p>
</template>
