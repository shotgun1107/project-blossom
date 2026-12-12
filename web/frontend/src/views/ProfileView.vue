<script setup>
import { useRoute } from 'vue-router'
import { useAuth } from '../stores/auth'
import { api, useAction } from '../api'
import ApiPanel from '../components/ApiPanel.vue'
import ArticleList from '../components/ArticleList.vue'
import NovelGrid from '../components/NovelGrid.vue'

const auth = useAuth()
const { username } = useRoute().params
const path = 'accounts/' + encodeURIComponent(username) + '/'
const follow = useAction()
</script>

<template>
  <ApiPanel :path="path" v-slot="{ data: profile, reload }">
    <div class="heading">
      <h1>{{ profile.nickname }} <small>@{{ profile.username }}</small></h1>
      <RouterLink v-if="username === auth.username" class="button" :to="{ name: '엔딩 기록', params: { username } }">
        엔딩 기록
      </RouterLink>
      <button v-else-if="auth.token" :disabled="follow.pending" @click="follow.run(() => api.post(path + 'follow/').then(reload))">
        {{ profile.is_following ? '팔로우 취소' : '팔로우' }}
      </button>
    </div>
    <p v-if="follow.error" role="alert">{{ follow.error }}</p>
    <div class="row">
      <details v-for="(label, key) in { followers: '팔로워', followings: '팔로잉' }" :key="key">
        <summary>{{ label }} {{ profile[key].length }}</summary>
        <RouterLink v-for="user in profile[key]" :key="user" :to="{ name: '프로필', params: { username: user } }">
          @{{ user }}
        </RouterLink>
      </details>
    </div>
    <h2>찜한 작품</h2>
    <NovelGrid v-if="profile.wishlist.length" :items="profile.wishlist" />
    <p v-else>아직 찜한 작품이 없어요.</p>
    <h2>작성한 글</h2>
    <ArticleList v-if="profile.articles.length" :items="profile.articles" />
    <p v-else>아직 작성한 글이 없어요.</p>
  </ApiPanel>
</template>
