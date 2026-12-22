<script setup>
import { ref } from 'vue'
import { ArrowRight, MessagesSquare, Sparkles } from '@lucide/vue'
import IntroBanner from '../components/IntroBanner.vue'
import ApiPanel from '../components/ApiPanel.vue'
import NovelGrid from '../components/NovelGrid.vue'
import ArticleList from '../components/ArticleList.vue'

const popular = ref(false)
</script>

<template>
  <IntroBanner />
  <div class="home">
    <section>
      <div class="heading">
        <h2><Sparkles />작품 둘러보기</h2>
        <div class="switch">
          <button :aria-pressed="!popular" @click="popular = false">추천</button>
          <button :aria-pressed="popular" @click="popular = true">인기</button>
        </div>
        <RouterLink :to="popular ? '/vns?ordering=-rating' : '/recommend'">더 보기<ArrowRight /></RouterLink>
      </div>
      <ApiPanel :key="popular" :path="popular ? 'novels/' : 'recommendations/'"
        :params="popular ? { ordering: '-rating' } : { limit: 4 }"
        empty="아직 작품이 없어요." v-slot="{ items }">
        <NovelGrid :items="items.slice(0, 4)" />
      </ApiPanel>
    </section>
    <section>
      <div class="heading">
        <h2><MessagesSquare />최신 게시글</h2>
        <RouterLink to="/community">더 보기<ArrowRight /></RouterLink>
      </div>
      <ApiPanel path="articles/" empty="아직 게시글이 없어요." v-slot="{ items }">
        <ArticleList :items="items.slice(0, 4)" />
      </ApiPanel>
    </section>
  </div>
</template>
