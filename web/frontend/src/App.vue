<script setup>
import { useRoute, useRouter } from 'vue-router'
import { UserRound } from '@lucide/vue'
import { useAuth } from './stores/auth'
import { useAction } from './api'

const auth = useAuth()
const route = useRoute()
const router = useRouter()
const logout = useAction()

async function signOut() {
  await logout.run(auth.logout)
  router.replace('/')
}
</script>

<template>
  <header class="site-header">
    <div class="wrap row">
      <RouterLink class="brand" to="/"><img src="/blossom.svg" alt="" />Blossom</RouterLink>
      <nav class="row" aria-label="주요 메뉴">
        <RouterLink to="/">홈</RouterLink>
        <RouterLink to="/play">게임</RouterLink>
        <RouterLink to="/vns" :class="{ current: route.name === '작품 상세' }">작품 탐색</RouterLink>
        <RouterLink to="/recommend">추천</RouterLink>
        <RouterLink to="/community" :class="{ current: route.path.startsWith('/community/') }">커뮤니티</RouterLink>
      </nav>
      <div class="row account">
        <template v-if="auth.token">
          <RouterLink :to="{ name: '프로필', params: { username: auth.username } }"><UserRound /> 마이페이지</RouterLink>
          <button class="subtle" :disabled="logout.pending" @click="signOut">로그아웃</button>
        </template>
        <template v-else>
          <RouterLink to="/login">로그인</RouterLink>
          <RouterLink class="button" to="/signup">회원가입</RouterLink>
        </template>
      </div>
    </div>
  </header>
  <main class="wrap">
    <p v-if="logout.error && !auth.token" role="alert">이 탭에서 로그아웃했어요. 서버 로그아웃은 실패했어요.</p>
    <section v-if="route.meta.login && !auth.token" class="panel narrow">
      <h1>{{ route.name }}</h1>
      <p>로그인이 필요해요.</p>
      <RouterLink class="button" :to="{ path: '/login', query: { next: route.fullPath } }">로그인</RouterLink>
    </section>
    <RouterView v-else :key="route.fullPath + ':' + auth.username" />
  </main>
  <footer class="wrap row">
    <span>Project Blossom</span>
    <div class="row">
      <a href="https://vndb.org/">작품 정보 · VNDB</a>
      <a href="https://opendatacommons.org/licenses/odbl/1-0/">ODbL 1.0</a>
    </div>
  </footer>
</template>
