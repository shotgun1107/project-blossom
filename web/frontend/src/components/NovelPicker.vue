<script setup>
import { ref } from 'vue'
import ApiPanel from './ApiPanel.vue'

const novel = defineModel()
const query = ref('')
const search = ref('')
</script>

<template>
  <div>작품 첨부 (선택)
    <div v-if="novel" class="row">
      <ApiPanel :path="'novels/' + novel + '/'" v-slot="{ data }">{{ data.title }}</ApiPanel>
      <button type="button" class="subtle" @click="novel = null">첨부 취소</button>
    </div>
    <template v-else>
      <div class="row">
        <input type="search" v-model.trim="query" aria-label="첨부할 작품 제목"
          placeholder="작품 제목 검색" @keydown.enter.prevent="search = query" />
        <button type="button" class="subtle" @click="search = query">검색</button>
      </div>
      <ApiPanel v-if="search" :key="search" path="novels/" :params="{ q: search }" empty="검색 결과가 없어요." v-slot="{ items }">
        <select v-model="novel" aria-label="작품 선택">
          <option :value="null">작품을 선택하세요</option>
          <option v-for="item in items" :key="item.id" :value="item.id">{{ item.title }}</option>
        </select>
      </ApiPanel>
    </template>
  </div>
</template>
