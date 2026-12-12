<script setup>
import { Download, Play, ArrowUpRight } from '@lucide/vue'

defineProps({ play: Boolean })
</script>

<template>
  <section class="banner">
    <div class="eyebrow">오리지널 비주얼 노벨</div>
    <h1 lang="en">Project Blossom</h1>
    <p>끝없이 회귀하며 여러 세계를 건너는 당신.<br />반복되는 사건 속에서 괴이의 규칙을 밝혀내세요.</p>
    <div class="row" v-if="play">
      <button disabled><Play />웹 플레이</button>
      <button disabled><Download />다운로드</button>
    </div>
    <div v-else class="row">
      <RouterLink class="button" to="/play"><Play fill="currentColor" />게임 소개</RouterLink>
      <RouterLink to="/community">커뮤니티<ArrowUpRight /></RouterLink>
    </div>
  </section>
</template>
