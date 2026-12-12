<script setup>
import { ref } from 'vue'
import { useRoute } from 'vue-router'
import { Heart, PenLine } from '@lucide/vue'
import { useAuth } from '../stores/auth'
import { api, useAction } from '../api'
import ApiPanel from '../components/ApiPanel.vue'
import ArticleList from '../components/ArticleList.vue'
import NovelGrid from '../components/NovelGrid.vue'

const auth = useAuth()
const { id } = useRoute().params
const path = 'novels/' + id + '/'
const wish = useAction()
const wished = ref()
const showAllTags = ref(false)

function toggleWish() {
  wish.run(async () => {
    const { data } = await api.post(path + 'wish/')
    wished.value = data.is_wished
  })
}
</script>

<template>
  <ApiPanel :path="path" v-slot="{ data: novel }">
    <article class="panel detail">
      <img v-if="novel.image_url" :src="novel.image_url" alt="" referrerpolicy="no-referrer" @error="$event.target.hidden = true" />
      <div class="grow">
        <h1>{{ novel.title }}</h1>
        <p v-if="novel.original_title && novel.original_title !== novel.title">{{ novel.original_title }}</p>
        <div class="row">
          <span v-if="novel.released">출시 {{ novel.released }}</span>
          <span v-if="novel.rating != null">평점 {{ novel.rating.toFixed(2) }}</span>
          <span v-if="novel.length_minutes">플레이 시간 {{ novel.length_minutes }}분</span>
        </div>
        <div class="row tags">
          <RouterLink v-for="tag in showAllTags ? novel.tags : novel.tags.slice(0, 5)"
            :key="tag" :to="{ path: '/vns', query: { tag } }" class="tag">{{ tag }}</RouterLink>
          <button v-if="novel.tags.length > 5" class="subtle tag" :aria-expanded="showAllTags" @click="showAllTags = !showAllTags">
            {{ showAllTags ? '태그 접기' : '태그 더 보기' }}
          </button>
        </div>
        <p class="prose" v-if="novel.description">{{ novel.description }}</p>
        <div class="row">
          <button v-if="auth.token" :disabled="wish.pending" @click="toggleWish">
            <Heart />{{ (wished ?? novel.is_wished) ? '찜 취소' : '찜하기' }}
          </button>
          <RouterLink v-else class="button" :to="{ path: '/login', query: { next: $route.path } }">로그인하고 찜하기</RouterLink>
          <RouterLink :to="{ path: '/community/write', query: { novel: id } }"><PenLine />글쓰기</RouterLink>
        </div>
        <p v-if="wish.error" role="alert">{{ wish.error }}</p>
      </div>
    </article>
    <h2>관련 게시글</h2>
    <ArticleList v-if="novel.articles.length" :items="novel.articles" />
    <p v-else>아직 관련 게시글이 없어요.</p>
    <h2>비슷한 작품</h2>
    <NovelGrid v-if="novel.similar.length" :items="novel.similar" />
    <p v-else>아직 비슷한 작품이 없어요.</p>
  </ApiPanel>
</template>
