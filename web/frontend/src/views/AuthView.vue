<script setup>
import { ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuth } from '../stores/auth'
import { useAction } from '../api'

const props = defineProps({ signup: Boolean })
const auth = useAuth()
const router = useRouter()
const { query } = useRoute()
const submit = useAction()
const username = ref('')
const nickname = ref('')
const password = ref('')
const confirm = ref('')

function authenticate() {
  const fields = props.signup
    ? { nickname: nickname.value, password1: password.value, password2: confirm.value }
    : { password: password.value }
  submit.run(async () => {
    await auth.authenticate({ username: username.value, ...fields }, props.signup)
    const next = query.next
    router.replace(typeof next === 'string' && /^\/[^/]/.test(next) ? next : '/')
  })
}
</script>

<template>
  <section class="panel narrow">
    <img src="/blossom.svg" alt="" width="36" />
    <h1>{{ signup ? '회원가입' : '로그인' }}</h1>
    <p v-if="auth.token">이미 로그인했어요. <RouterLink to="/">홈으로</RouterLink></p>
    <form v-else @submit.prevent="authenticate">
      <label>아이디<input required v-model.trim="username" autocomplete="username" /></label>
      <label v-if="signup">닉네임<input required v-model.trim="nickname" maxlength="30" autocomplete="nickname" /></label>
      <label>비밀번호<input required v-model="password" type="password" :autocomplete="signup ? 'new-password' : 'current-password'" /></label>
      <label v-if="signup">비밀번호 확인<input required v-model="confirm" type="password" autocomplete="new-password" /></label>
      <p v-if="submit.error" role="alert">{{ submit.error }}</p>
      <button :disabled="submit.pending">{{ signup ? '회원가입' : '로그인' }}</button>
      <RouterLink :to="{ path: signup ? '/login' : '/signup', query }">
        {{ signup ? '이미 계정이 있으신가요? 로그인' : '처음이신가요? 회원가입' }}
      </RouterLink>
    </form>
  </section>
</template>
