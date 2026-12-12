<script setup>
import { useAuth } from '../stores/auth'
import ApiPanel from '../components/ApiPanel.vue'
import NovelGrid from '../components/NovelGrid.vue'

const auth = useAuth()
</script>

<template>
  <h1>당신을 위한 작품</h1>
  <ApiPanel path="recommendations/" empty="아직 추천할 작품이 없어요." v-slot="{ items }">
    <p v-if="!auth.token">지금은 인기 작품을 보여드려요. <RouterLink to="/login">로그인하고 취향 추천 받기 →</RouterLink></p>
    <p v-else-if="items[0].score === null">작품을 찜하거나 게시글에 좋아요를 눌러 보세요. 지금은 인기 작품을 보여드려요.</p>
    <p v-else>관심을 보인 작품과 어떤 태그가 겹치는지 확인해 보세요.</p>
    <NovelGrid :items="items" />
  </ApiPanel>
</template>
