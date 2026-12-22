<script setup>
import { Heart, MessageCircle } from '@lucide/vue'
import { categories } from '../categories'
import SpoilerBox from './SpoilerBox.vue'

defineProps({ items: Array })
</script>

<template>
  <ul class="articles">
    <li v-for="article in items" :key="article.id">
      <span class="tag">{{ categories[article.category] }}</span>
      <div class="grow">
        <SpoilerBox :hidden="article.has_spoiler">
          <RouterLink :to="'/community/' + article.id"><strong>{{ article.title }}</strong></RouterLink>
        </SpoilerBox>
        <small>
          <RouterLink :to="{ name: '프로필', params: { username: article.user } }">{{ article.user }}</RouterLink>
          {{ article.created_at?.slice(0, 10) }}
        </small>
      </div>
      <small><Heart />{{ article.like_count }} <MessageCircle />{{ article.comment_count }}</small>
    </li>
  </ul>
</template>
