<script setup>
import { Play, ArrowUpRight } from '@lucide/vue'

defineProps({ play: Boolean })
</script>

<template>
  <section class="banner" :class="{ compact: play }">
    <div class="eyebrow">오리지널 비주얼 노벨</div>
    <h1 lang="en">Project Blossom</h1>
    <template v-if="!play">
      <p>끝없이 회귀하며 여러 세계를 건너는 당신.<br />반복되는 사건 속에서 괴이의 규칙을 밝혀내세요.</p>
      <div class="row">
        <RouterLink class="button" to="/play"><Play fill="currentColor" />게임 소개</RouterLink>
        <RouterLink to="/community">커뮤니티<ArrowUpRight /></RouterLink>
      </div>
    </template>
  </section>
</template>

<style scoped>
.banner.compact {
  min-height: 0;
  padding: clamp(22px, 3vw, 32px) 4%;
  background: #281c39 url('../assets/dusk.svg') center 56% / cover;
}
.compact h1 { font-size: clamp(2.15rem, 4vw, 3.4rem); margin-top: 4px; }
</style>
