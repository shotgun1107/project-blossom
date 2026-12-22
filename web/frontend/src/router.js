import { createRouter, createWebHistory } from 'vue-router'
import HomeView from './views/HomeView.vue'
import PlayView from './views/PlayView.vue'
import NovelListView from './views/NovelListView.vue'
import NovelDetailView from './views/NovelDetailView.vue'
import RecommendView from './views/RecommendView.vue'
import CommunityView from './views/CommunityView.vue'
import ArticleDetailView from './views/ArticleDetailView.vue'
import ArticleFormView from './views/ArticleFormView.vue'
import ProfileView from './views/ProfileView.vue'
import EndingsView from './views/EndingsView.vue'
import AuthView from './views/AuthView.vue'
import NotFoundView from './views/NotFoundView.vue'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    { path: '/', name: '홈', component: HomeView },
    { path: '/play', name: '게임', component: PlayView },
    { path: '/vns', name: '작품 탐색', component: NovelListView },
    { path: '/vns/:id([0-9]+)', name: '작품 상세', component: NovelDetailView },
    { path: '/recommend', name: '추천', component: RecommendView },
    { path: '/community', name: '커뮤니티', component: CommunityView },
    { path: '/community/write', name: '글쓰기', component: ArticleFormView, meta: { login: true } },
    { path: '/community/:id([0-9]+)', name: '게시글 상세', component: ArticleDetailView },
    { path: '/profile/:username', name: '프로필', component: ProfileView },
    { path: '/profile/:username/endings', name: '엔딩 기록', component: EndingsView, meta: { login: true } },
    { path: '/login', name: '로그인', component: AuthView },
    { path: '/signup', name: '회원가입', component: AuthView, props: { signup: true } },
    { path: '/:pathMatch(.*)*', name: '페이지를 찾을 수 없습니다', component: NotFoundView },
  ],
  scrollBehavior: (to, from, saved) => saved || { top: 0 },
})

router.afterEach(to => { document.title = to.name + ' · Project Blossom' })

export default router
