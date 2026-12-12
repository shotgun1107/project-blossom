<script setup>
import { reactive } from 'vue'
import { useRoute } from 'vue-router'
import { Search } from '@lucide/vue'
import ApiPanel from '../components/ApiPanel.vue'
import NovelGrid from '../components/NovelGrid.vue'
import Pagination from '../components/Pagination.vue'

const { query } = useRoute()
const filters = reactive({ q: query.q, tag: query.tag, ordering: query.ordering || '-rating' })
</script>

<template>
  <h1>작품 탐색</h1>
  <form class="row search" @submit.prevent="$router.push({ query: filters })">
    <input type="search" v-model.trim="filters.q" aria-label="작품 제목" placeholder="작품 제목 검색" />
    <input type="search" v-model.trim="filters.tag" aria-label="태그" placeholder="태그 이름 또는 ID" />
    <select v-model="filters.ordering" aria-label="정렬">
      <option value="-rating">평점 높은 순</option>
      <option value="-votecount">투표 많은 순</option>
      <option value="-released">최신 출시순</option>
      <option value="title">제목순</option>
    </select>
    <button><Search />검색</button>
  </form>
  <ApiPanel path="novels/" :params="query" empty="검색 조건에 맞는 작품이 없어요." v-slot="{ data, items }">
    <NovelGrid :items="items" />
    <Pagination :data="data" />
  </ApiPanel>
</template>
