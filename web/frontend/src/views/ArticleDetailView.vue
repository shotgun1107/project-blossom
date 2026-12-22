<script setup>
import { ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { Heart, Sparkles } from '@lucide/vue'
import { categories } from '../categories'
import { api, useAction } from '../api'
import { useAuth } from '../stores/auth'
import ApiPanel from '../components/ApiPanel.vue'
import SpoilerBox from '../components/SpoilerBox.vue'
import CommentList from '../components/CommentList.vue'

const { id } = useRoute().params
const path = 'articles/' + id + '/'
const router = useRouter()
const auth = useAuth()
const action = useAction()
const summary = ref()
const like = ref()

function remove() {
  if (window.confirm('게시글을 삭제할까요?')) action.run(async () => {
    await api.delete(path)
    router.replace('/community')
  })
}

function toggleLike() {
  action.run(async () => { like.value = (await api.post(path + 'like/')).data })
}

function summarize() {
  action.run(async () => { summary.value = (await api.post('ai/' + path + 'summary/')).data })
}
</script>

<template>
  <RouterLink to="/community">← 커뮤니티</RouterLink>
  <ApiPanel :path="path" v-slot="{ data: article }">
    <article class="panel">
      <div class="row">
        <span class="tag">{{ categories[article.category] }}</span>
        <RouterLink :to="{ name: '프로필', params: { username: article.user } }">@{{ article.user }}</RouterLink>
        <small>{{ article.created_at.slice(0, 10) }}</small>
      </div>
      <SpoilerBox :hidden="article.has_spoiler">
        <h1>{{ article.title }}</h1>
        <div class="row">
          <RouterLink v-if="article.visual_novel" :to="'/vns/' + article.visual_novel">관련 작품 →</RouterLink>
          <span v-if="article.ending_record" class="tag">엔딩 기록 첨부</span>
        </div>
        <p class="prose">{{ article.content }}</p>
        <div v-if="auth.token" class="row">
          <button :disabled="action.pending" @click="toggleLike">
            <Heart />{{ (like ?? article).is_liked ? '좋아요 취소' : '좋아요' }} {{ (like ?? article).like_count }}
          </button>
          <button class="subtle" :disabled="action.pending" @click="summarize"><Sparkles /> AI 요약</button>
          <template v-if="article.user === auth.username">
            <RouterLink :to="{ path: '/community/write', query: { edit: id } }">수정</RouterLink>
            <button class="subtle" :disabled="action.pending" @click="remove">삭제</button>
          </template>
        </div>
        <RouterLink v-else :to="{ path: '/login', query: { next: $route.path } }">로그인하고 참여하기 →</RouterLink>
        <p v-if="action.error" role="alert">{{ action.error }}</p>
        <div v-if="summary" class="panel">
          <strong>AI 요약 · {{ summary.has_spoiler ? '스포일러 감지' : '스포일러 미감지' }}</strong>
          <SpoilerBox :hidden="summary.has_spoiler"><p class="prose">{{ summary.summary }}</p></SpoilerBox>
        </div>
        <CommentList :path="path + 'comments/'" />
      </SpoilerBox>
    </article>
  </ApiPanel>
</template>
