<script setup>
import { useRoute } from 'vue-router'
import { ChevronLeft, ChevronRight } from '@lucide/vue'

defineProps({ data: Object })
const { query } = useRoute()
const page = Number(query.page || 1)
</script>

<template>
  <nav v-if="page > 1 || data.next" class="row pagination" aria-label="페이지 이동">
    <RouterLink v-if="page > 1" :to="{ query: { ...query, page: page - 1 } }" class="subtle">
      <ChevronLeft />이전
    </RouterLink>
    <span aria-current="page">{{ page }}</span>
    <RouterLink v-if="data.next" :to="{ query: { ...query, page: page + 1 } }" class="subtle">
      다음<ChevronRight />
    </RouterLink>
  </nav>
</template>
