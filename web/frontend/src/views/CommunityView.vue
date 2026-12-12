<script setup>
import { ref } from 'vue'
import { useRoute } from 'vue-router'
import { PenLine, Search } from '@lucide/vue'
import { categories } from '../categories'
import ApiPanel from '../components/ApiPanel.vue'
import ArticleList from '../components/ArticleList.vue'
import Pagination from '../components/Pagination.vue'

const { query } = useRoute()
const q = ref(query.q)
</script>

<template>
  <div class="heading">
    <h1>커뮤니티</h1>
    <RouterLink to="/community/write" class="button"><PenLine />글쓰기</RouterLink>
  </div>
  <div class="row filters">
    <nav class="row" aria-label="게시글 분류">
      <RouterLink v-for="(label, category) in { '': '전체', ...categories }" :key="category"
        :class="{ selected: (query.category || '') === category }"
        :to="{ query: { category: category || undefined, q: query.q } }">{{ label }}</RouterLink>
    </nav>
    <form class="row" @submit.prevent="$router.push({ query: { category: query.category, q } })">
      <input v-model.trim="q" type="search" aria-label="게시글 검색" placeholder="게시글 검색" />
      <button aria-label="검색"><Search /></button>
    </form>
  </div>
  <ApiPanel path="articles/" :params="query" empty="아직 게시글이 없어요." v-slot="{ data, items }">
    <ArticleList :items="items" />
    <Pagination :data="data" />
  </ApiPanel>
</template>
