<script setup>
import { BookOpen, Star } from '@lucide/vue'
import { computed } from 'vue'

const props = defineProps({ items: Array })
const novels = computed(() => props.items.map(item =>
  item.novel ? { ...item.novel, reasons: item.reasons } : item
))
</script>

<template>
  <div class="novels">
    <RouterLink v-for="entry in novels" :key="entry.id"
      :to="'/vns/' + entry.id" class="novel">
      <div class="cover">
        <BookOpen aria-hidden="true" />
        <img v-if="entry.image_url" :src="entry.image_url"
          alt="" loading="lazy" referrerpolicy="no-referrer" @error="$event.target.hidden = true" />
        <small v-if="entry.rating != null"><Star />{{ entry.rating.toFixed(2) }}</small>
      </div>
      <strong>{{ entry.title }}</strong>
      <small v-if="entry.reasons?.length">{{ entry.reasons.join(' · ') }}</small>
    </RouterLink>
  </div>
</template>
